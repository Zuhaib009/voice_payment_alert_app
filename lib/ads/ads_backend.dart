import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The ad network behind [AdsController]. [GoogleAdsBackend] in the app;
/// [NoAdsBackend] when ads are switched off and in tests.
abstract class AdsBackend {
  /// Asks for consent where the law requires it (EEA, UK, ...), then starts
  /// the SDK. Returns whether ads may be requested.
  Future<bool> initialize();

  /// True while a rewarded video is loaded and ready to show.
  ValueListenable<bool> get rewardedReady;

  /// Shows a preloaded full-screen ad; completes when it is closed. False
  /// if none was ready.
  Future<bool> showInterstitial();

  /// Loads an app open ad unless a fresh one is ready. True once one is ready.
  Future<bool> prepareAppOpen();

  /// Shows the ready app open ad; completes when it is closed. False if none.
  Future<bool> showAppOpen();

  /// Shows a rewarded video; true if the user watched enough to earn it.
  Future<bool> showRewarded();

  /// Whether the user must be offered a way to change their ad consent.
  Future<bool> privacyOptionsRequired();

  Future<void> showPrivacyOptions();

  /// A banner sized for the available width. Takes no space until loaded.
  Widget buildBanner();
}

class NoAdsBackend implements AdsBackend {
  const NoAdsBackend();

  static final ValueNotifier<bool> _never = ValueNotifier(false);

  @override
  Future<bool> initialize() async => false;

  @override
  ValueListenable<bool> get rewardedReady => _never;

  @override
  Future<bool> showInterstitial() async => false;

  @override
  Future<bool> prepareAppOpen() async => false;

  @override
  Future<bool> showAppOpen() async => false;

  @override
  Future<bool> showRewarded() async => false;

  @override
  Future<bool> privacyOptionsRequired() async => false;

  @override
  Future<void> showPrivacyOptions() async {}

  @override
  Widget buildBanner() => const SizedBox.shrink();
}
