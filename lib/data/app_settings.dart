import '../ads/ad_policy.dart';
import '../speech/announcement_formatter.dart';
import '../speech/voice_gender.dart';

/// Setting keys. Mirrored in android/.../data/SettingsKeys.kt, which reads the
/// same `app_settings` table from the background pipeline.
abstract final class SettingKeys {
  static const monitoringEnabled = 'monitoring_enabled';
  static const announcementsEnabled = 'announcements_enabled';
  static const language = 'language';
  static const announceReceived = 'announce_received';
  static const announceSent = 'announce_sent';
  static const speechRate = 'speech_rate';
  static const volume = 'volume';
  static const duplicateDetection = 'duplicate_detection';
  static const duplicateWindowMinutes = 'duplicate_window_minutes';
  static const smsEnabled = 'sms_enabled';
  static const storeRawText = 'store_raw_text';
  static const retentionDays = 'retention_days';
  static const themeMode = 'theme_mode';
  static const onboardingDone = 'onboarding_done';
  static const forceStopAcknowledgedMs = 'force_stop_ack_ms';
  static const voiceGender = 'voice_gender';

  /// Language of the app's screens ('en' or 'ur'); asked on first launch.
  /// Separate from [language], the language announcements are spoken in.
  static const appLanguage = 'app_language';

  /// Set once the user interacted with onboarding's voice step.
  static const voiceStepDone = 'onboarding_voice_done';

  /// Announce only during set hours (minutes after midnight). Mirrored in
  /// NativeSettings.kt, which applies them in the background pipeline.
  static const announceHoursEnabled = 'announce_hours_enabled';
  static const announceHoursStart = 'announce_hours_start';
  static const announceHoursEnd = 'announce_hours_end';

  /// Notification with yesterday's totals after midnight (Android).
  static const dailySummary = 'daily_summary_enabled';

  /// True once the app asked for notification permission on its own.
  static const notificationPromptDone = 'notification_prompt_done';

  // Ad counters (Flutter only; the native pipeline ignores them).
  static const adsFirstLaunchMs = 'ads_first_launch_ms';
  static const adsLastInterstitialMs = 'ads_last_interstitial_ms';
  static const adsDay = 'ads_day';
  static const adsDayCount = 'ads_day_count';
  static const adsFreeUntilMs = 'ads_free_until_ms';

  /// Voice picked by the user for a language and gender, e.g. `voice_ur_male`.
  static String voiceName(AnnouncementLanguage language, VoiceGender gender) =>
      'voice_${language.code}_${gender.name}';
}

/// Immutable snapshot of all settings, with defaults for missing keys.
class AppSettings {
  const AppSettings(this._values);

  static const AppSettings defaults = AppSettings({});

  final Map<String, String> _values;

  /// A copy with [extra] values on top (settings not yet saved).
  AppSettings withValues(Map<String, String> extra) =>
      extra.isEmpty ? this : AppSettings({..._values, ...extra});

  bool _bool(String key, bool fallback) {
    final v = _values[key];
    return v == null ? fallback : v == 'true';
  }

  double _double(String key, double fallback) =>
      double.tryParse(_values[key] ?? '') ?? fallback;

  int _int(String key, int fallback) =>
      int.tryParse(_values[key] ?? '') ?? fallback;

  bool get monitoringEnabled => _bool(SettingKeys.monitoringEnabled, true);
  bool get announcementsEnabled =>
      _bool(SettingKeys.announcementsEnabled, true);
  /// Urdu unless the user chose English. Mirrors NativeSettings.language.
  AnnouncementLanguage get language =>
      AnnouncementLanguage.fromCode(_values[SettingKeys.language] ?? 'ur');
  bool get announceReceived => _bool(SettingKeys.announceReceived, true);
  bool get announceSent => _bool(SettingKeys.announceSent, true);

  /// 0.5 – 2.0, 1.0 = normal.
  double get speechRate => _double(SettingKeys.speechRate, 1.0).clamp(0.5, 2.0);

  /// 0.0 – 1.0, relative to the media volume.
  double get volume => _double(SettingKeys.volume, 1.0).clamp(0.0, 1.0);
  bool get duplicateDetection => _bool(SettingKeys.duplicateDetection, true);
  int get duplicateWindowMinutes =>
      _int(SettingKeys.duplicateWindowMinutes, 5).clamp(1, 60);
  bool get smsEnabled => _bool(SettingKeys.smsEnabled, true);
  bool get storeRawText => _bool(SettingKeys.storeRawText, true);

  /// 0 = keep forever.
  int get retentionDays => _int(SettingKeys.retentionDays, 0);

  /// `system`, `light` or `dark`.
  String get themeMode => _values[SettingKeys.themeMode] ?? 'system';
  /// Whether the user has made a choice about announcement hours (onboarding).
  /// True once the user picked a language or voice (onboarding step 5).
  bool get voiceChosen =>
      _values[SettingKeys.voiceStepDone] == 'true' ||
      _values.containsKey(SettingKeys.voiceGender);

  /// Language of the app's screens: 'ur' or 'en' (default until chosen).
  String get appLanguage => _values[SettingKeys.appLanguage] == 'ur' ? 'ur' : 'en';

  /// False until the user picked the app language on first launch.
  bool get appLanguageChosen => _values.containsKey(SettingKeys.appLanguage);

  bool get announceHoursChosen =>
      _values.containsKey(SettingKeys.announceHoursEnabled);

  bool get dailySummaryEnabled => _bool(SettingKeys.dailySummary, true);
  bool get notificationPromptDone => _bool(SettingKeys.notificationPromptDone, false);

  bool get announceHoursEnabled => _bool(SettingKeys.announceHoursEnabled, false);
  int get announceHoursStart =>
      _int(SettingKeys.announceHoursStart, 9 * 60).clamp(0, 1439);
  int get announceHoursEnd =>
      _int(SettingKeys.announceHoursEnd, 22 * 60).clamp(0, 1439);

  AdState get adState => AdState(
        firstLaunchMs: _int(SettingKeys.adsFirstLaunchMs, 0),
        lastInterstitialMs: _int(SettingKeys.adsLastInterstitialMs, 0),
        day: _int(SettingKeys.adsDay, 0),
        dayCount: _int(SettingKeys.adsDayCount, 0),
        adFreeUntilMs: _int(SettingKeys.adsFreeUntilMs, 0),
      );

  VoiceGender get voiceGender =>
      VoiceGender.fromWire(_values[SettingKeys.voiceGender]);

  /// The user's chosen voice for [language] and [gender]; null = automatic.
  String? voiceNameFor(AnnouncementLanguage language, VoiceGender gender) {
    final v = _values[SettingKeys.voiceName(language, gender)];
    return (v == null || v.isEmpty) ? null : v;
  }

  /// Chosen voice for the current language and gender.
  String? get voiceName => voiceNameFor(language, voiceGender);

  bool get onboardingDone => _bool(SettingKeys.onboardingDone, false);
  int get forceStopAcknowledgedMs =>
      _int(SettingKeys.forceStopAcknowledgedMs, 0);
}
