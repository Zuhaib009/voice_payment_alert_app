package com.xhbtech.paymentalerts.bridge

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import com.xhbtech.paymentalerts.MainActivity
import com.xhbtech.paymentalerts.pipeline.AppExecutors
import com.xhbtech.paymentalerts.pipeline.Channel
import com.xhbtech.paymentalerts.pipeline.IncomingMessage
import com.xhbtech.paymentalerts.pipeline.ProcessResult
import com.xhbtech.paymentalerts.pipeline.TransactionProcessor
import com.xhbtech.paymentalerts.service.ListenerState
import com.xhbtech.paymentalerts.speech.AnnouncementLanguage
import com.xhbtech.paymentalerts.speech.SpeechRequest
import com.xhbtech.paymentalerts.speech.SpeechService
import com.xhbtech.paymentalerts.speech.VoiceGender
import com.xhbtech.paymentalerts.summary.DailySummary
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.TimeUnit

/**
 * Flutter <-> Kotlin bridge for the UI. The background pipeline never depends
 * on it; it only exposes status, settings shortcuts and test actions.
 */
class NativeBridge(private val activity: Activity, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {

    private val context: Context = activity.applicationContext
    private val main = Handler(Looper.getMainLooper())

    private val methods = MethodChannel(messenger, METHOD_CHANNEL)

    init {
        methods.setMethodCallHandler(this)
        EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(EventStream)
    }

    /** The activity is closing but the engine lives on: stop handling calls for it. */
    fun detach() {
        methods.setMethodCallHandler(null)
        // Replies already on their way (e.g. the app list) are still delivered.
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getStatus" -> result.success(status())
            "openNotificationAccessSettings" -> result.success(openNotificationAccess())
            "openBatteryOptimizationSettings" -> result.success(openBatterySettings())
            "openAppDetails" -> result.success(openAppDetails())
            "openTtsSettings" -> result.success(
                startActivitySafely(
                    Intent("com.android.settings.TTS_SETTINGS"),
                    Intent(Settings.ACTION_SETTINGS),
                ),
            )
            "rebindListener" -> rebind(result)
            "requestNotificationPermission" -> result.success(requestNotifications())
            "showTestSummary" -> AppExecutors.background.execute {
                val posted = try {
                    DailySummary.postTest(context)
                } catch (e: Exception) {
                    false
                }
                main.post { result.success(posted) }
            }
            "scheduleDailySummary" -> {
                DailySummary.schedule(context)
                result.success(null)
            }
            "takeOpenHistoryDay" -> {
                val day = MainActivity.pendingHistoryDayMs
                MainActivity.pendingHistoryDayMs = 0L
                result.success(if (day > 0) day else null)
            }
            "getInstalledApps" -> installedApps(call.argument<Boolean>("includeIcons") ?: true, result)
            "speak" -> speak(call, result)
            "isSpeaking" -> result.success(SpeechService.isSpeaking)
            "stopSpeaking" -> {
                SpeechService.stop()
                result.success(null)
            }
            "processText" -> processText(call, result)
            "getVoices" -> SpeechService.listVoices(context, call.argument<String>("language") ?: "en") { voices ->
                result.success(
                    voices.map { (voice, gender) ->
                        mapOf(
                            "name" to voice.name,
                            "locale" to voice.languageTag,
                            "gender" to gender.wireName,
                            "networkRequired" to voice.networkRequired,
                        )
                    },
                )
            }
            "invalidateCaches" -> {
                TransactionProcessor.get(context).invalidateCaches()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun status(): Map<String, Any> {
        SpeechService.warmUp(context)
        val power = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        return mapOf(
            "platform" to "android",
            "sdkInt" to Build.VERSION.SDK_INT,
            "notificationAccess" to ListenerState.hasAccess(context),
            "listenerConnected" to ListenerState.connected,
            "listenerLastConnectedMs" to ListenerState.lastConnectedMs(context),
            "batteryOptimizationIgnored" to power.isIgnoringBatteryOptimizations(context.packageName),
            "ttsAvailable" to SpeechService.isEngineInstalled(context),
            "urduVoiceAvailable" to (SpeechService.urduVoiceAvailable ?: false),
            "mediaVolumeMuted" to (audio.getStreamVolume(AudioManager.STREAM_MUSIC) == 0),
            "lastForceStopMs" to lastForceStopMs(),
            "notificationsEnabled" to notificationsEnabled(),
        )
    }

    /** API 30+: when the user last force-stopped the app (0 if unknown). */
    private fun lastForceStopMs(): Long {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return 0L
        return try {
            val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            am.getHistoricalProcessExitReasons(context.packageName, 0, 10)
                .firstOrNull { it.reason == ApplicationExitInfo.REASON_USER_REQUESTED }
                ?.timestamp ?: 0L
        } catch (e: Exception) {
            0L
        }
    }

    private fun startActivitySafely(vararg intents: Intent): Boolean {
        for (intent in intents) {
            try {
                activity.startActivity(intent)
                return true
            } catch (_: ActivityNotFoundException) {
            } catch (_: SecurityException) {
            }
        }
        return false
    }

    private fun appDetailsIntent() =
        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null))

    private fun openNotificationAccess(): Boolean {
        val intents = mutableListOf<Intent>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            intents += Intent(Settings.ACTION_NOTIFICATION_LISTENER_DETAIL_SETTINGS).putExtra(
                Settings.EXTRA_NOTIFICATION_LISTENER_COMPONENT_NAME,
                ListenerState.component(context).flattenToString(),
            )
        }
        intents += Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS)
        intents += appDetailsIntent()
        return startActivitySafely(*intents.toTypedArray())
    }

    /**
     * Helps the user exclude this app from battery optimisation, without the
     * Play-restricted REQUEST_IGNORE_BATTERY_OPTIMIZATIONS permission:
     *
     * 1. App info, where Battery → Unrestricted / No restrictions is one tap away.
     * 2. The general battery optimisation list as a fallback. It opens filtered
     *    to "Not optimised", so the app is shown after choosing "All apps".
     */
    private fun openBatterySettings(): Boolean =
        startActivitySafely(appDetailsIntent(), Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))

    private fun openAppDetails(): Boolean = startActivitySafely(appDetailsIntent())

    /** The app may post notifications (runtime permission and the user's switch). */
    private fun notificationsEnabled(): Boolean {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return manager.areNotificationsEnabled()
    }

    /**
     * Android 13+: shows the system's "Allow notifications?" dialog. Android
     * stops showing it after the user declines twice, and older versions
     * have no dialog: then the app's notification settings open instead.
     * Returns "dialog", "settings" or "granted".
     */
    private fun requestNotifications(): String {
        if (notificationsEnabled()) return "granted"
        val prefs = context.getSharedPreferences("notification_permission", Context.MODE_PRIVATE)
        val asked = prefs.getInt("asked", 0)
        if (Build.VERSION.SDK_INT >= 33 &&
            asked < 2 &&
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            prefs.edit().putInt("asked", asked + 1).apply()
            activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7002)
            return "dialog"
        }
        val settings = if (Build.VERSION.SDK_INT >= 26) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        } else {
            appDetailsIntent()
        }
        startActivitySafely(settings, appDetailsIntent())
        return "settings"
    }

    private fun rebind(result: MethodChannel.Result) {
        val requested = ListenerState.requestRebind(context)
        // If the plain request does not reconnect within a few seconds, toggle the component.
        main.postDelayed({
            if (ListenerState.hasAccess(context) && !ListenerState.connected) {
                ListenerState.requestRebind(context, forceToggle = true)
            }
        }, 3_000)
        result.success(requested)
    }

    private fun installedApps(includeIcons: Boolean, result: MethodChannel.Result) {
        AppExecutors.background.execute {
            val apps = try {
                val pm = context.packageManager
                val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                pm.queryIntentActivities(launcher, 0)
                    .map { it.activityInfo.applicationInfo }
                    .distinctBy { it.packageName }
                    .filter { it.packageName != context.packageName }
                    .map { info ->
                        mapOf(
                            "packageName" to info.packageName,
                            "label" to pm.getApplicationLabel(info).toString(),
                            "icon" to if (includeIcons) iconPng(pm, info.packageName) else null,
                        )
                    }
            } catch (e: Exception) {
                emptyList()
            }
            main.post { result.success(apps) }
        }
    }

    private fun iconPng(pm: PackageManager, packageName: String): ByteArray? = try {
        val drawable = pm.getApplicationIcon(packageName)
        val bitmap = Bitmap.createBitmap(ICON_SIZE, ICON_SIZE, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        drawable.setBounds(0, 0, ICON_SIZE, ICON_SIZE)
        drawable.draw(canvas)
        ByteArrayOutputStream().use { out ->
            bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            bitmap.recycle()
            out.toByteArray()
        }
    } catch (e: Exception) {
        null
    }

    private fun speak(call: MethodCall, result: MethodChannel.Result) {
        val text = call.argument<String>("text")
        if (text.isNullOrBlank()) {
            result.error("bad_args", "text is required", null)
            return
        }
        if (!SpeechService.isEngineInstalled(context)) {
            result.success(false)
            return
        }
        SpeechService.speak(
            context,
            SpeechRequest(
                text = text,
                language = AnnouncementLanguage.fromTag(call.argument<String>("language")),
                fallbackText = call.argument<String>("fallbackText"),
                rate = (call.argument<Double>("rate") ?: 1.0).toFloat(),
                volume = (call.argument<Double>("volume") ?: 1.0).toFloat(),
                gender = VoiceGender.fromWire(call.argument<String>("gender")),
                voiceName = call.argument<String>("voiceName")?.takeIf { it.isNotEmpty() },
                onStarted = { started -> result.success(started) },
            ),
        )
    }

    private fun processText(call: MethodCall, result: MethodChannel.Result) {
        val text = call.argument<String>("text").orEmpty()
        AppExecutors.background.execute {
            val reply: Map<String, Any?> = try {
                val outcome = TransactionProcessor.get(context)
                    .submit(IncomingMessage(Channel.MANUAL, "manual", text, System.currentTimeMillis()))
                    .get(10, TimeUnit.SECONDS)
                when (outcome) {
                    is ProcessResult.Stored -> mapOf("status" to outcome.wireStatus, "transactionId" to outcome.id)
                    is ProcessResult.Rejected -> mapOf("status" to outcome.wireStatus, "reason" to outcome.reason)
                    is ProcessResult.Failed -> mapOf("status" to outcome.wireStatus, "reason" to outcome.error)
                    else -> mapOf("status" to outcome.wireStatus)
                }
            } catch (e: Exception) {
                mapOf("status" to "error", "reason" to e.javaClass.simpleName)
            }
            main.post { result.success(reply) }
        }
    }

    companion object {
        const val METHOD_CHANNEL = "money_reader/native"
        const val EVENT_CHANNEL = "money_reader/events"
        private const val ICON_SIZE = 96
    }
}
