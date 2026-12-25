import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/app_settings.dart';
import 'ad_policy.dart';
import 'ads_backend.dart';

/// Decides when ads appear (see [AdPolicy]) and keeps the counters in the
/// settings table. Started from the home screen, never during onboarding
/// or startup, so ads can't delay the app opening.
class AdsController {
  AdsController({
    required this.backend,
    required this._settings,
    required this._save,
    required this._isSpeaking,
    this.policy = const AdPolicy(),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final AdsBackend backend;
  final AdPolicy policy;
  final ValueListenable<AppSettings> _settings;
  final Future<void> Function(String key, Object value) _save;
  final Future<bool> Function() _isSpeaking;
  final DateTime Function() _clock;

  /// Whether banners are shown right now.
  final ValueNotifier<bool> bannersVisible = ValueNotifier(false);

  /// Whether ads could be requested (SDK started, consent given if needed).
  final ValueNotifier<bool> available = ValueNotifier(false);

  bool _started = false;
  bool _showingFullScreen = false;

  /// Ads were first set up during this run (onboarding): no app open ad.
  bool _firstSession = false;
  DateTime? _backgroundSince;
  bool _skipNextReturn = false;
  Timer? _adFreeTimer;

  /// Values written here, until the settings stream catches up (it updates
  /// asynchronously after a database write).
  final Map<String, int> _written = {};

  AdState get state {
    final s = _settings.value.adState;
    int v(String key, int stored) => _written[key] ?? stored;
    return AdState(
      firstLaunchMs: v(SettingKeys.adsFirstLaunchMs, s.firstLaunchMs),
      lastInterstitialMs: v(SettingKeys.adsLastInterstitialMs, s.lastInterstitialMs),
      day: v(SettingKeys.adsDay, s.day),
      dayCount: v(SettingKeys.adsDayCount, s.dayCount),
      adFreeUntilMs: v(SettingKeys.adsFreeUntilMs, s.adFreeUntilMs),
    );
  }

  Future<void> _store(String key, int value) async {
    _written[key] = value;
    _refresh();
    await _save(key, value);
  }

  DateTime? get adFreeUntil {
    final s = state;
    return policy.isAdFree(s, _clock())
        ? DateTime.fromMillisecondsSinceEpoch(s.adFreeUntilMs)
        : null;
  }

  Future<void> start() async {
    if (_started || backend is NoAdsBackend) return;
    _started = true;
    if (state.firstLaunchMs == 0) {
      _firstSession = true;
      await _store(SettingKeys.adsFirstLaunchMs, _clock().millisecondsSinceEpoch);
    }
    bool ok;
    try {
      ok = await backend.initialize().timeout(const Duration(seconds: 30));
    } catch (e) {
      debugPrint('Ads not started: $e');
      ok = false;
    }
    available.value = ok;
    _settings.addListener(_refresh);
    _refresh();
    // The app was just opened.
    if (ok) await _showAppOpen(wait: const Duration(seconds: 6));
  }

  /// The app went to the background.
  void onBackground() {
    // A full-screen ad covering the app is not leaving it.
    if (_showingFullScreen) return;
    _backgroundSince ??= _clock();
  }

  /// The app came back to the foreground: shows an app open ad if it was
  /// away long enough (not after a system screen the app itself opened).
  Future<bool> onForeground() async {
    final since = _backgroundSince;
    _backgroundSince = null;
    final skip = _skipNextReturn;
    _skipNextReturn = false;
    if (since == null || skip || !_started) return false;
    if (_clock().difference(since) < policy.appOpenAfterBackground) return false;
    return _showAppOpen(wait: const Duration(seconds: 3));
  }

  /// The app is about to open a system screen (settings, permission dialog).
  void skipNextReturn() => _skipNextReturn = true;

  /// Shows an app open ad if allowed and one is ready within [wait] (an ad
  /// that loads later is kept for the next open instead of popping up
  /// while the user is already busy).
  Future<bool> _showAppOpen({required Duration wait}) async {
    if (!available.value || _showingFullScreen) return false;
    if (!policy.canShowAppOpen(state, _clock(), firstSession: _firstSession)) {
      return false;
    }
    bool ready;
    try {
      ready = await backend.prepareAppOpen().timeout(wait);
    } catch (_) {
      ready = false;
    }
    if (!ready || _showingFullScreen) return false;
    try {
      if (await _isSpeaking()) return false;
    } catch (_) {
      return false;
    }
    _showingFullScreen = true;
    try {
      final shown = await backend.showAppOpen();
      if (shown) {
        // Keeps the in-app full-screen ad from following right after.
        await _store(SettingKeys.adsLastInterstitialMs, _clock().millisecondsSinceEpoch);
      }
      return shown;
    } finally {
      _showingFullScreen = false;
    }
  }

  void _refresh() {
    final now = _clock();
    final s = state;
    bannersVisible.value = available.value && policy.showBanners(s, now);
    _adFreeTimer?.cancel();
    if (policy.isAdFree(s, now)) {
      // Bring banners back when the reward runs out.
      _adFreeTimer = Timer(
          Duration(milliseconds: s.adFreeUntilMs - now.millisecondsSinceEpoch + 500),
          _refresh);
    }
  }

  /// Call at a natural break (a screen or sheet just closed). Shows a
  /// full-screen video if the rules allow it and no announcement is being
  /// spoken. Returns whether one was shown.
  Future<bool> maybeShowInterstitial() async {
    if (!available.value || _showingFullScreen) return false;
    if (!policy.canShowInterstitial(state, _clock())) return false;
    try {
      if (await _isSpeaking()) return false;
    } catch (_) {
      return false;
    }
    _showingFullScreen = true;
    try {
      final shown = await backend.showInterstitial();
      if (shown) {
        final next = policy.afterInterstitial(state, _clock());
        await _store(SettingKeys.adsLastInterstitialMs, next.lastInterstitialMs);
        await _store(SettingKeys.adsDay, next.day);
        await _store(SettingKeys.adsDayCount, next.dayCount);
      }
      return shown;
    } finally {
      _showingFullScreen = false;
    }
  }

  /// Rewarded video chosen by the user. Returns whether the reward (no ads
  /// for [AdPolicy.adFreeReward]) was earned.
  Future<bool> watchRewarded() async {
    if (!available.value || _showingFullScreen) return false;
    _showingFullScreen = true;
    try {
      final earned = await backend.showRewarded();
      if (earned) {
        await _store(SettingKeys.adsFreeUntilMs,
            policy.adFreeUntilAfterReward(state, _clock()));
      }
      return earned;
    } finally {
      _showingFullScreen = false;
    }
  }

  Future<bool> privacyOptionsRequired() async {
    if (!_started) return false;
    try {
      return await backend.privacyOptionsRequired();
    } catch (_) {
      return false;
    }
  }

  Future<void> showPrivacyOptions() async {
    await backend.showPrivacyOptions();
    // Consent may have been withdrawn or given.
    available.value = await backend.initialize().catchError((Object _) => false);
    _refresh();
  }

  void dispose() {
    _adFreeTimer?.cancel();
    if (_started) _settings.removeListener(_refresh);
  }
}
