package com.xhbtech.paymentalerts.data

import com.xhbtech.paymentalerts.speech.AnnouncementLanguage
import com.xhbtech.paymentalerts.speech.VoiceGender

/** Keys of the shared `app_settings` table. Mirrors lib/data/app_settings.dart. */
object SettingsKeys {
    const val MONITORING_ENABLED = "monitoring_enabled"
    const val ANNOUNCEMENTS_ENABLED = "announcements_enabled"
    const val LANGUAGE = "language"
    const val ANNOUNCE_RECEIVED = "announce_received"
    const val ANNOUNCE_SENT = "announce_sent"
    const val SPEECH_RATE = "speech_rate"
    const val VOLUME = "volume"
    const val DUPLICATE_DETECTION = "duplicate_detection"
    const val DUPLICATE_WINDOW_MINUTES = "duplicate_window_minutes"
    const val SMS_ENABLED = "sms_enabled"
    const val STORE_RAW_TEXT = "store_raw_text"
    const val RETENTION_DAYS = "retention_days"
    const val VOICE_GENDER = "voice_gender"
    const val ANNOUNCE_HOURS_ENABLED = "announce_hours_enabled"
    const val ANNOUNCE_HOURS_START = "announce_hours_start"
    const val ANNOUNCE_HOURS_END = "announce_hours_end"
    const val DAILY_SUMMARY = "daily_summary_enabled"
    const val APP_LANGUAGE = "app_language"

    /** Voice chosen by the user for a language and gender, e.g. "voice_ur_male". */
    fun voiceName(language: String, gender: String) = "voice_${language}_$gender"
}

/** Settings snapshot with the same defaults as the Dart AppSettings class. */
class NativeSettings(private val values: Map<String, String>) {
    private fun bool(key: String, fallback: Boolean) = values[key]?.let { it == "true" } ?: fallback
    private fun double(key: String, fallback: Double) = values[key]?.toDoubleOrNull() ?: fallback
    private fun int(key: String, fallback: Int) = values[key]?.toIntOrNull() ?: fallback

    val monitoringEnabled get() = bool(SettingsKeys.MONITORING_ENABLED, true)
    val announcementsEnabled get() = bool(SettingsKeys.ANNOUNCEMENTS_ENABLED, true)
    /** Urdu unless the user chose English. Mirrors AppSettings.language in Dart. */
    val language get() = AnnouncementLanguage.fromCode(values[SettingsKeys.LANGUAGE] ?: "ur")
    val announceReceived get() = bool(SettingsKeys.ANNOUNCE_RECEIVED, true)
    val announceSent get() = bool(SettingsKeys.ANNOUNCE_SENT, true)
    val speechRate get() = double(SettingsKeys.SPEECH_RATE, 1.0).coerceIn(0.5, 2.0).toFloat()
    val volume get() = double(SettingsKeys.VOLUME, 1.0).coerceIn(0.0, 1.0).toFloat()
    val duplicateDetection get() = bool(SettingsKeys.DUPLICATE_DETECTION, true)
    val duplicateWindowMinutes get() = int(SettingsKeys.DUPLICATE_WINDOW_MINUTES, 5).coerceIn(1, 60)
    val smsEnabled get() = bool(SettingsKeys.SMS_ENABLED, true)
    val storeRawText get() = bool(SettingsKeys.STORE_RAW_TEXT, true)
    val retentionDays get() = int(SettingsKeys.RETENTION_DAYS, 0)
    val voiceGender get() = VoiceGender.fromWire(values[SettingsKeys.VOICE_GENDER])

    /** Announce only between these times (minutes after midnight); off by default. */
    val announceHoursEnabled get() = bool(SettingsKeys.ANNOUNCE_HOURS_ENABLED, false)
    val announceHoursStart get() = int(SettingsKeys.ANNOUNCE_HOURS_START, 9 * 60).coerceIn(0, 1439)
    val announceHoursEnd get() = int(SettingsKeys.ANNOUNCE_HOURS_END, 22 * 60).coerceIn(0, 1439)

    /** Notification with yesterday's totals after midnight; on by default. */
    val dailySummaryEnabled get() = bool(SettingsKeys.DAILY_SUMMARY, true)

    /** Language of the app's screens (not of announcements). English unless Urdu was chosen. */
    val appLanguageUrdu get() = values[SettingsKeys.APP_LANGUAGE] == "ur"

    /** User-picked voice for the current language and gender, or null for automatic. */
    val voiceName: String?
        get() = values[SettingsKeys.voiceName(language.code, voiceGender.wireName)]?.takeIf { it.isNotEmpty() }
}
