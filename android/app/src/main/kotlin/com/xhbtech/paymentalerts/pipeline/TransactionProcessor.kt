package com.xhbtech.paymentalerts.pipeline

import android.content.Context
import android.content.pm.PackageManager
import android.util.Log
import com.xhbtech.paymentalerts.bridge.EventStream
import com.xhbtech.paymentalerts.data.MonitoredApp
import com.xhbtech.paymentalerts.data.NativeSettings
import com.xhbtech.paymentalerts.data.NewTransaction
import com.xhbtech.paymentalerts.data.TransactionRepository
import com.xhbtech.paymentalerts.parser.ParseOutcome
import com.xhbtech.paymentalerts.parser.ParsingConfig
import com.xhbtech.paymentalerts.parser.TransactionParser
import com.xhbtech.paymentalerts.parser.TransactionType
import com.xhbtech.paymentalerts.speech.AnnouncementFormatter
import com.xhbtech.paymentalerts.speech.AnnouncementLanguage
import com.xhbtech.paymentalerts.speech.SpeechRequest
import com.xhbtech.paymentalerts.speech.SpeechService
import com.xhbtech.paymentalerts.speech.UrduTransliterator
import org.json.JSONObject
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Future

enum class Channel(val wireName: String) { SMS("sms"), NOTIFICATION("notification"), MANUAL("manual") }

data class IncomingMessage(
    val channel: Channel,
    /** Package name for notifications, "sms" or "manual". */
    val source: String,
    val text: String,
    val timestampMs: Long,
    /** SMS originating address, if any. */
    val sender: String? = null,
)

sealed class ProcessResult(val wireStatus: String) {
    data class Stored(val id: Long, val announced: Boolean, val speechDone: CountDownLatch?) : ProcessResult("stored")
    data class Rejected(val reason: String) : ProcessResult("rejected")
    data object Duplicate : ProcessResult("duplicate")
    data object Disabled : ProcessResult("disabled")
    data class Failed(val error: String) : ProcessResult("error")
}

/**
 * The background pipeline:
 * listener -> parser -> validation -> duplicate detection -> database -> speech.
 *
 * Independent of the Flutter engine: it runs whether or not the UI exists.
 * All work is serialised on one thread so that an SMS and an app
 * notification for the same transfer cannot both pass the duplicate check.
 */
class TransactionProcessor private constructor(context: Context) {
    private val appContext = context.applicationContext
    private val repository = TransactionRepository(appContext)

    val parser: TransactionParser by lazy {
        val json = appContext.assets.open(RULES_ASSET).bufferedReader().use { it.readText() }
        TransactionParser(ParsingConfig.fromJson(json))
    }

    private val urduNames: UrduTransliterator? by lazy {
        try {
            UrduTransliterator.fromJson(appContext.assets.open(URDU_NAMES_ASSET).bufferedReader().use { it.readText() })
        } catch (e: Exception) {
            Log.e(TAG, "Could not load Urdu names", e)
            null
        }
    }

    @Volatile
    private var monitoredCache: Map<String, String>? = null

    @Volatile
    private var monitoredCacheTime = 0L

    fun submit(message: IncomingMessage): Future<ProcessResult> =
        AppExecutors.pipeline.submit<ProcessResult> {
            try {
                process(message)
            } catch (e: Exception) {
                Log.e(TAG, "Processing failed", e)
                ProcessResult.Failed(e.javaClass.simpleName)
            }
        }

    /** Cheap check run for every posted notification before reading its text. */
    fun isMonitored(packageName: String): Boolean = monitoredApps().containsKey(packageName)

    fun invalidateCaches() {
        monitoredCache = null
    }

    private fun monitoredApps(): Map<String, String> {
        val now = System.currentTimeMillis()
        monitoredCache?.takeIf { now - monitoredCacheTime < CACHE_TTL_MS }?.let { return it }
        val loaded = try {
            (repository.loadMonitoredApps() ?: defaultApps()).associate { it.packageName to it.label }
        } catch (e: Exception) {
            Log.e(TAG, "Could not load monitored apps", e)
            emptyMap()
        }
        monitoredCache = loaded
        monitoredCacheTime = now
        return loaded
    }

    /** Before the user configured anything: wallet and bank apps from known_apps.json. */
    private fun defaultApps(): List<MonitoredApp> {
        val json = JSONObject(appContext.assets.open(KNOWN_APPS_ASSET).bufferedReader().use { it.readText() })
        val apps = json.getJSONArray("apps")
        return (0 until apps.length()).map { apps.getJSONObject(it) }
            .map { MonitoredApp(it.getString("package"), it.getString("label")) }
    }

    private fun process(message: IncomingMessage): ProcessResult {
        val settings = repository.loadSettings()
        if (!settings.monitoringEnabled) return ProcessResult.Disabled
        if (message.channel == Channel.SMS) {
            if (!settings.smsEnabled) return ProcessResult.Disabled
            if (parser.isIgnoredSmsSender(message.sender)) return ProcessResult.Rejected("personalSender")
        }

        val outcome = parser.parse(message.text, message.source, message.channel.wireName)
        if (outcome is ParseOutcome.Rejected) return ProcessResult.Rejected(outcome.reason.wireName)
        val tx = (outcome as ParseOutcome.Success).transaction

        val hash = TextHash.of(message.text)
        val recent = repository.recentCandidates(message.timestampMs - DuplicateDetector.EXACT_WINDOW_MS)
        val candidate = DuplicateCandidate(tx.type, tx.amountMinor, tx.counterparty, message.source, message.timestampMs, hash)
        if (DuplicateDetector.isDuplicate(candidate, recent, settings.duplicateDetection, settings.duplicateWindowMinutes * 60_000L)) {
            return ProcessResult.Duplicate
        }

        val announce = shouldAnnounce(settings, tx.type) && withinHours(settings, message.channel)
        val id = repository.insert(
            NewTransaction(
                counterparty = tx.counterparty,
                amountMinor = tx.amountMinor,
                currency = tx.currency,
                type = tx.type,
                sourcePackage = message.source,
                sourceLabel = sourceLabel(message),
                channel = message.channel.wireName,
                timestampMs = message.timestampMs,
                rawText = if (settings.storeRawText) message.text else null,
                rawHash = hash,
                ruleId = tx.ruleId,
                announced = announce,
            ),
        )
        repository.applyRetention(settings.retentionDays)
        EventStream.emitTransactionAdded(id)

        val done = if (announce) {
            val latch = CountDownLatch(1)
            SpeechService.speak(
                appContext,
                SpeechRequest(
                    text = AnnouncementFormatter.format(settings.language, tx.type, tx.amountMinor, tx.counterparty, urduNames),
                    language = settings.language,
                    fallbackText = AnnouncementFormatter.format(AnnouncementLanguage.ENGLISH, tx.type, tx.amountMinor, tx.counterparty),
                    rate = settings.speechRate,
                    volume = settings.volume,
                    gender = settings.voiceGender,
                    voiceName = settings.voiceName,
                    onFinished = { latch.countDown() },
                ),
            )
            latch
        } else {
            null
        }
        return ProcessResult.Stored(id, announce, done)
    }

    private fun shouldAnnounce(s: NativeSettings, type: TransactionType) =
        s.announcementsEnabled && if (type == TransactionType.RECEIVED) s.announceReceived else s.announceSent

    /**
     * Outside the user's announcement hours, SMS and notification transactions
     * are saved silently. A message the user reads in by hand is always spoken.
     */
    private fun withinHours(s: NativeSettings, channel: Channel): Boolean =
        channel == Channel.MANUAL ||
            !s.announceHoursEnabled ||
            AnnouncementHours.isWithin(
                AnnouncementHours.minuteOfDay(System.currentTimeMillis()),
                s.announceHoursStart,
                s.announceHoursEnd,
            )

    private fun sourceLabel(message: IncomingMessage): String = when (message.channel) {
        Channel.SMS -> if (message.sender.isNullOrBlank()) "SMS" else "SMS · ${message.sender}"
        Channel.MANUAL -> "Manual entry"
        Channel.NOTIFICATION -> monitoredApps()[message.source] ?: appLabel(message.source)
    }

    private fun appLabel(packageName: String): String = try {
        val pm = appContext.packageManager
        pm.getApplicationLabel(pm.getApplicationInfo(packageName, 0)).toString()
    } catch (e: PackageManager.NameNotFoundException) {
        packageName
    }

    companion object {
        private const val TAG = "TransactionProcessor"
        private const val CACHE_TTL_MS = 30_000L
        private const val RULES_ASSET = "flutter_assets/assets/config/parsing_rules.json"
        private const val URDU_NAMES_ASSET = "flutter_assets/assets/config/urdu_names.json"
        private const val KNOWN_APPS_ASSET = "flutter_assets/assets/config/known_apps.json"

        @Volatile
        private var instance: TransactionProcessor? = null

        fun get(context: Context): TransactionProcessor =
            instance ?: synchronized(this) {
                instance ?: TransactionProcessor(context).also { instance = it }
            }
    }
}
