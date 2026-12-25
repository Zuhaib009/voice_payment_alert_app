import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// AdMob ad unit IDs and switches.
///
/// Debug and profile builds always use Google's test ads, so you can never
/// click your own real ads by accident (AdMob bans accounts for that).
/// Release builds use the IDs below; while an ID is empty, the matching test
/// ad is used instead, which earns nothing.
///
/// Where to change things:
/// * Ad unit IDs: below (AdMob console → Apps → Ad units).
/// * App IDs: android/gradle.properties (`admobAppId`) and
///   ios/Runner/Info.plist (`GADApplicationIdentifier`).
/// * Turn ads off completely: `flutter build apk --dart-define=ADS_ENABLED=false`.
abstract final class AdConfig {
  static const bool enabled =
      bool.fromEnvironment('ADS_ENABLED', defaultValue: true);

  // ---- Your production ad unit IDs (ca-app-pub-XXXXXXXX/NNNNNNNNNN) ----
  static const String _androidBanner = 'ca-app-pub-6078052279576921/8801798529';
  static const String _androidInterstitial = 'ca-app-pub-6078052279576921/2787567862';
  static const String _androidRewarded = 'ca-app-pub-6078052279576921/2655705925';
  static const String _androidAppOpen = 'ca-app-pub-6078052279576921/4285995130';
  static const String _iosBanner = '';
  static const String _iosInterstitial = '';
  static const String _iosRewarded = '';
  static const String _iosAppOpen = '';

  // ---- Google's official test ad unit IDs ----
  static const String _testAndroidBanner = 'ca-app-pub-3940256099942544/9214589741';
  static const String _testAndroidInterstitial = 'ca-app-pub-3940256099942544/8691691433'; // video
  static const String _testAndroidRewarded = 'ca-app-pub-3940256099942544/5224354917';
  static const String _testIosBanner = 'ca-app-pub-3940256099942544/2435281174';
  static const String _testIosInterstitial = 'ca-app-pub-3940256099942544/5135589807'; // video
  static const String _testIosRewarded = 'ca-app-pub-3940256099942544/1712485313';
  static const String _testAndroidAppOpen = 'ca-app-pub-3940256099942544/9257395921';
  static const String _testIosAppOpen = 'ca-app-pub-3940256099942544/5575463023';

  static bool get _android => Platform.isAndroid;

  static String _pick(String production, String test) =>
      kReleaseMode && production.isNotEmpty ? production : test;

  static String get bannerId => _android
      ? _pick(_androidBanner, _testAndroidBanner)
      : _pick(_iosBanner, _testIosBanner);
  static String get interstitialId => _android
      ? _pick(_androidInterstitial, _testAndroidInterstitial)
      : _pick(_iosInterstitial, _testIosInterstitial);
  /// Full-screen ad shown when the app is opened or brought back.
  static String get appOpenId => _android
      ? _pick(_androidAppOpen, _testAndroidAppOpen)
      : _pick(_iosAppOpen, _testIosAppOpen);
  static String get rewardedId => _android
      ? _pick(_androidRewarded, _testAndroidRewarded)
      : _pick(_iosRewarded, _testIosRewarded);
}
