package com.xhbtech.paymentalerts.speech

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice
import android.util.Log
import java.util.Locale
import java.util.concurrent.atomic.AtomicLong

/** One announcement. Callbacks run on the main thread. */
class SpeechRequest(
    val text: String,
    val language: AnnouncementLanguage,
    /** English version used when the requested language has no voice installed. */
    val fallbackText: String?,
    val rate: Float,
    val volume: Float,
    val gender: VoiceGender = VoiceGender.FEMALE,
    /** A voice the user picked in Settings for this language and gender. */
    val voiceName: String? = null,
    val onStarted: ((Boolean) -> Unit)? = null,
    val onFinished: ((Boolean) -> Unit)? = null,
)

/**
 * Process-wide text-to-speech queue built on android.speech.tts.TextToSpeech.
 *
 * - Lazily binds the TTS engine and queues requests until it is ready.
 * - Strictly one announcement at a time, in arrival order: the next one is
 *   handed to the engine only after the previous one has finished (or failed
 *   or timed out), followed by a short pause. Voice, pitch and rate are
 *   engine-wide settings, so queueing several utterances in the engine at
 *   once would let a later announcement change the voice of an earlier one.
 * - Holds transient audio focus (ducking music) and a short partial wake lock
 *   while speaking, so announcements finish with the screen locked.
 * - Releases the engine after a period of silence to save memory and battery.
 *
 * Runs inside the notification listener's process; it needs no foreground
 * service because the bound listener already keeps the process alive.
 */
object SpeechService {
    private const val TAG = "SpeechService"
    private const val IDLE_SHUTDOWN_MS = 60_000L
    /** Safety net if the engine never reports the end of an utterance. */
    private const val MIN_UTTERANCE_TIMEOUT_MS = 20_000L
    private const val TIMEOUT_MS_PER_CHAR = 150L
    /** Pause between two announcements so they are heard as separate. */
    private const val GAP_MS = 600L
    private const val INIT_TIMEOUT_MS = 10_000L

    private enum class State { IDLE, INITIALIZING, READY }

    private val main = Handler(Looper.getMainLooper())
    private val ids = AtomicLong()

    private lateinit var appContext: Context
    private var tts: TextToSpeech? = null
    private var state = State.IDLE
    private class Active(val id: String, val request: SpeechRequest) {
        var startReported = false
        var timeout: Runnable? = null

        fun reportStart(ok: Boolean) {
            if (startReported) return
            startReported = true
            request.onStarted?.invoke(ok)
        }
    }

    private val queue = AnnouncementQueue<Active>()

    /** Audio focus and wake lock are held from the first announcement until the queue is empty. */
    private var busy = false

    /** True from the first announcement until the queue is empty; readable from any thread. */
    @Volatile
    var isSpeaking: Boolean = false
        private set
    /** True during the pause after an announcement, before the next one starts. */
    private var gapPending = false
    private val startNextRunnable = Runnable { startNext() }

    /** Work waiting for the engine (e.g. listing voices); gets null if it failed. */
    private val engineActions = ArrayList<(TextToSpeech?) -> Unit>()
    private var wakeLock: PowerManager.WakeLock? = null
    private var focusRequest: AudioFocusRequest? = null

    @Volatile
    var urduVoiceAvailable: Boolean? = null
        private set

    private val shutdownRunnable = Runnable { shutdownIfIdle() }
    private val initTimeoutRunnable = Runnable {
        if (state == State.INITIALIZING) {
            Log.w(TAG, "TTS engine did not initialise in time")
            failAllWaiting()
            releaseEngine()
        }
    }

    /** True when at least one TTS engine is installed. */
    fun isEngineInstalled(context: Context): Boolean =
        context.packageManager
            .queryIntentServices(Intent(TextToSpeech.Engine.INTENT_ACTION_TTS_SERVICE), 0)
            .isNotEmpty()

    /** Binds the engine without speaking, e.g. to learn which voices exist. */
    fun warmUp(context: Context) = main.post {
        appContext = context.applicationContext
        if (state == State.IDLE) initEngine()
        scheduleShutdown()
    }

    fun speak(context: Context, request: SpeechRequest) {
        main.post {
            appContext = context.applicationContext
            main.removeCallbacks(shutdownRunnable)
            queue.add(Active("mr-${ids.incrementAndGet()}", request))
            isSpeaking = true
            when (state) {
                State.IDLE -> initEngine()
                State.INITIALIZING -> Unit
                // While one is speaking (or in the pause after it) this waits its turn.
                State.READY -> if (queue.active == null && !gapPending) startNext()
            }
        }
    }

    /** Installed voices for [language] ("ur"/"en") with their detected gender. Callback on the main thread. */
    fun listVoices(context: Context, language: String, callback: (List<Pair<VoiceInfo, VoiceGender>>) -> Unit) {
        withEngine(context) { engine ->
            val voices = engine?.let { installedVoices(it).keys }.orEmpty()
                .filter { it.language == language.lowercase() }
                .sortedWith(compareBy<VoiceInfo> { it.networkRequired }.thenBy { it.name })
            callback(voices.map { it to VoiceSelector.guessGender(it) })
        }
    }

    private fun withEngine(context: Context, action: (TextToSpeech?) -> Unit) = main.post {
        appContext = context.applicationContext
        main.removeCallbacks(shutdownRunnable)
        when (state) {
            State.READY -> {
                action(tts)
                if (queue.isIdle) scheduleShutdown()
            }
            State.INITIALIZING -> engineActions += action
            State.IDLE -> {
                engineActions += action
                initEngine()
            }
        }
    }

    private fun runEngineActions(engine: TextToSpeech?) {
        val actions = engineActions.toList()
        engineActions.clear()
        actions.forEach { runCatching { it(engine) } }
    }

    /** Installed voices keyed by their description; empty if the engine cannot list them. */
    private fun installedVoices(engine: TextToSpeech): Map<VoiceInfo, Voice> = try {
        engine.voices.orEmpty()
            .filter { TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features.orEmpty() }
            .associateBy { v ->
                VoiceInfo(
                    name = v.name,
                    languageTag = v.locale.toLanguageTag(),
                    quality = v.quality,
                    networkRequired = v.isNetworkConnectionRequired,
                    installed = true,
                    features = v.features.orEmpty(),
                )
            }
    } catch (e: Exception) {
        Log.w(TAG, "Engine cannot list voices", e)
        emptyMap()
    }

    fun stop() = main.post {
        main.removeCallbacks(startNextRunnable)
        gapPending = false
        val stopped = queue.clearPending() + listOfNotNull(queue.active)
        queue.active?.let { end(it) }
        tts?.stop()
        stopped.forEach {
            it.reportStart(false)
            it.request.onFinished?.invoke(false)
        }
        onQueueEmpty()
    }

    private fun initEngine() {
        state = State.INITIALIZING
        main.postDelayed(initTimeoutRunnable, INIT_TIMEOUT_MS)
        tts = TextToSpeech(appContext) { status -> main.post { onInit(status) } }
    }

    private fun onInit(status: Int) {
        main.removeCallbacks(initTimeoutRunnable)
        val engine = tts
        if (state != State.INITIALIZING || engine == null) return
        if (status != TextToSpeech.SUCCESS) {
            Log.w(TAG, "TTS init failed: $status")
            failAllWaiting()
            releaseEngine()
            return
        }
        engine.setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_MEDIA)
                .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                .build(),
        )
        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(utteranceId: String) {
                main.post { queue.active?.takeIf { it.id == utteranceId }?.reportStart(true) }
            }

            override fun onDone(utteranceId: String) = finish(utteranceId, true)

            @Deprecated("Replaced by onError(String, Int) on API 21+", ReplaceWith("onError(utteranceId, errorCode)"))
            @Suppress("OVERRIDE_DEPRECATION")
            override fun onError(utteranceId: String) = finish(utteranceId, false)

            override fun onError(utteranceId: String, errorCode: Int) = finish(utteranceId, false)

            override fun onStop(utteranceId: String, interrupted: Boolean) = finish(utteranceId, false)
        })
        urduVoiceAvailable = resolveLocale(engine, AnnouncementLanguage.URDU) != null
        state = State.READY
        runEngineActions(engine)
        startNext()
        if (queue.isIdle) scheduleShutdown()
    }

    /** Speaks the oldest waiting announcement, if nothing is speaking now. */
    private fun startNext() {
        main.removeCallbacks(startNextRunnable)
        gapPending = false
        val engine = tts ?: return
        if (state != State.READY) return
        val active = queue.startNext() ?: return
        val request = active.request
        if (!busy) onQueueBusy()
        refreshWakeLock()
        val text = try {
            applyVoice(engine, request)
        } catch (e: Exception) {
            Log.w(TAG, "Could not apply voice", e)
            request.text
        }
        engine.setSpeechRate(request.rate)
        val params = Bundle().apply { putFloat(TextToSpeech.Engine.KEY_PARAM_VOLUME, request.volume) }
        val result = try {
            // The engine's own queue is empty here, so QUEUE_ADD never overlaps
            // with another announcement; it just plays after anything stale.
            engine.speak(text, TextToSpeech.QUEUE_ADD, params, active.id)
        } catch (e: Exception) {
            TextToSpeech.ERROR
        }
        if (result != TextToSpeech.SUCCESS) {
            complete(active, false)
            return
        }
        val timeout = Runnable {
            Log.w(TAG, "No end reported for ${active.id}; moving on")
            complete(active, false)
        }
        active.timeout = timeout
        main.postDelayed(timeout, timeoutFor(text, request.rate))
    }

    private fun timeoutFor(text: String, rate: Float): Long =
        maxOf(MIN_UTTERANCE_TIMEOUT_MS, (text.length * TIMEOUT_MS_PER_CHAR / rate.coerceAtLeast(0.25f)).toLong())

    /**
     * Selects voice and pitch for [request] and returns the text to speak (the
     * English fallback when the requested language has no voice).
     */
    private fun applyVoice(engine: TextToSpeech, request: SpeechRequest): String {
        val voices = installedVoices(engine)
        if (voices.isNotEmpty()) {
            val byName = voices.entries.associate { it.key.name to it.value }
            fun pick(language: AnnouncementLanguage, overrideName: String?) =
                VoiceSelector.choose(voices.keys, language.language, language.country, request.gender, overrideName)
            var text = request.text
            var choice = pick(request.language, request.voiceName)
            if (choice == null && request.language != AnnouncementLanguage.ENGLISH && request.fallbackText != null) {
                choice = pick(AnnouncementLanguage.ENGLISH, null)
                text = request.fallbackText
            }
            val voice = choice?.voiceName?.let(byName::get)
            if (choice != null && voice != null) {
                engine.voice = voice
                engine.setPitch(choice.pitch)
                return text
            }
        }
        // Engines that cannot list voices: choose by locale, gender by pitch only.
        val locale = resolveLocale(engine, request.language)
        val (text, effectiveLocale) = when {
            locale != null -> request.text to locale
            request.fallbackText != null -> request.fallbackText to (resolveLocale(engine, AnnouncementLanguage.ENGLISH) ?: Locale.US)
            else -> request.text to (engine.defaultVoice?.locale ?: Locale.getDefault())
        }
        engine.language = effectiveLocale
        engine.setPitch(VoiceSelector.pitchFor(request.gender, VoiceGender.UNKNOWN))
        return text
    }

    private fun resolveLocale(engine: TextToSpeech, language: AnnouncementLanguage): Locale? {
        val candidates = listOf(
            Locale.forLanguageTag("${language.language}-${language.country}"),
            Locale.forLanguageTag(language.language),
        )
        return candidates.firstOrNull {
            try {
                engine.isLanguageAvailable(it) >= TextToSpeech.LANG_AVAILABLE
            } catch (e: Exception) {
                false
            }
        }
    }

    /** Engine callback (any thread). Ignored unless [id] is the announcement being spoken. */
    private fun finish(id: String, success: Boolean) {
        main.post {
            queue.active?.takeIf { it.id == id }?.let { complete(it, success) }
        }
    }

    /** Ends the active announcement and, after a short pause, starts the next. Main thread. */
    private fun complete(active: Active, success: Boolean) {
        if (!end(active)) return
        // An utterance that finished without onStart still counts as started when it succeeded.
        active.reportStart(success)
        active.request.onFinished?.invoke(success)
        if (queue.isIdle) {
            onQueueEmpty()
        } else {
            gapPending = true
            main.postDelayed(startNextRunnable, GAP_MS)
        }
    }

    private fun end(active: Active): Boolean {
        if (!queue.complete(active)) return false
        active.timeout?.let(main::removeCallbacks)
        active.timeout = null
        return true
    }

    private fun failAllWaiting() {
        runEngineActions(null)
        main.removeCallbacks(startNextRunnable)
        gapPending = false
        val failed = queue.clearPending() + listOfNotNull(queue.active?.takeIf { end(it) })
        failed.forEach {
            it.reportStart(false)
            it.request.onFinished?.invoke(false)
        }
        if (busy) onQueueEmpty() else isSpeaking = false
    }

    private fun onQueueBusy() {
        busy = true
        isSpeaking = true
        requestAudioFocus()
    }

    private fun onQueueEmpty() {
        busy = false
        isSpeaking = false
        abandonAudioFocus()
        releaseWakeLock()
        scheduleShutdown()
    }

    private fun scheduleShutdown() {
        main.removeCallbacks(shutdownRunnable)
        main.postDelayed(shutdownRunnable, IDLE_SHUTDOWN_MS)
    }

    private fun shutdownIfIdle() {
        if (queue.isIdle && state == State.READY) releaseEngine()
    }

    private fun releaseEngine() {
        main.removeCallbacks(initTimeoutRunnable)
        try {
            tts?.shutdown()
        } catch (e: Exception) {
            Log.w(TAG, "TTS shutdown failed", e)
        }
        tts = null
        state = State.IDLE
    }

    /** Keeps the CPU awake for the announcement starting now plus the pause after it. */
    private fun refreshWakeLock() {
        val pm = appContext.getSystemService(Context.POWER_SERVICE) as PowerManager
        val lock = wakeLock ?: pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "MoneyReader:speech")
            .also { it.setReferenceCounted(false); wakeLock = it }
        lock.acquire(MIN_UTTERANCE_TIMEOUT_MS * 3)
    }

    private fun releaseWakeLock() {
        wakeLock?.takeIf { it.isHeld }?.release()
    }

    private fun audioManager() = appContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    private fun requestAudioFocus() {
        val am = audioManager()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build(),
                )
                .build()
            focusRequest = request
            am.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(null, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
        }
    }

    private fun abandonAudioFocus() {
        if (!::appContext.isInitialized) return
        val am = audioManager()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { am.abandonAudioFocusRequest(it) }
            focusRequest = null
        } else {
            @Suppress("DEPRECATION")
            am.abandonAudioFocus(null)
        }
    }
}
