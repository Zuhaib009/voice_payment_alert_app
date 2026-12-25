/// Snapshot of platform capabilities and background-service health.
class NativeStatus {
  const NativeStatus({
    required this.platform,
    this.notificationAccess = false,
    this.listenerConnected = false,
    this.listenerLastConnectedMs = 0,
    this.batteryOptimizationIgnored = false,
    this.ttsAvailable = false,
    this.urduVoiceAvailable = false,
    this.mediaVolumeMuted = false,
    this.lastForceStopMs = 0,
    this.sdkInt = 0,
    this.notificationsEnabled = false,
  });

  /// `android`, `ios` or `unsupported`.
  final String platform;
  final bool notificationAccess;
  final bool listenerConnected;
  final int listenerLastConnectedMs;
  final bool batteryOptimizationIgnored;
  final bool ttsAvailable;
  final bool urduVoiceAvailable;
  final bool mediaVolumeMuted;

  /// Time of the most recent force-stop reported by Android (API 30+), or 0.
  final int lastForceStopMs;
  final int sdkInt;

  /// The app may post notifications (Android 13+ permission and the user's switch).
  final bool notificationsEnabled;

  bool get isAndroid => platform == 'android';
  bool get isIos => platform == 'ios';

  /// Background detection is possible: notification access granted and the
  /// listener bound.
  bool get backgroundActive => isAndroid && notificationAccess && listenerConnected;

  static const unknown = NativeStatus(platform: 'unsupported');

  factory NativeStatus.fromMap(Map<Object?, Object?> map) {
    bool b(String k) => map[k] == true;
    int i(String k) => (map[k] as num?)?.toInt() ?? 0;
    return NativeStatus(
      platform: map['platform'] as String? ?? 'unsupported',
      notificationAccess: b('notificationAccess'),
      listenerConnected: b('listenerConnected'),
      listenerLastConnectedMs: i('listenerLastConnectedMs'),
      batteryOptimizationIgnored: b('batteryOptimizationIgnored'),
      ttsAvailable: b('ttsAvailable'),
      urduVoiceAvailable: b('urduVoiceAvailable'),
      mediaVolumeMuted: b('mediaVolumeMuted'),
      lastForceStopMs: i('lastForceStopMs'),
      sdkInt: i('sdkInt'),
      notificationsEnabled: b('notificationsEnabled'),
    );
  }
}
