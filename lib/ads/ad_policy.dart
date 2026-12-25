import 'package:flutter/foundation.dart' show kReleaseMode;

/// Saved ad counters (in the app_settings table).
class AdState {
  const AdState({
    this.firstLaunchMs = 0,
    this.lastInterstitialMs = 0,
    this.day = 0,
    this.dayCount = 0,
    this.adFreeUntilMs = 0,
  });

  /// When ads were first set up on this install (0 = not yet).
  final int firstLaunchMs;
  final int lastInterstitialMs;

  /// Local date of [dayCount] as yyyymmdd.
  final int day;

  /// Full-screen ads shown on [day].
  final int dayCount;

  /// Rewarded-video reward: no ads before this time.
  final int adFreeUntilMs;
}

/// When ads may be shown. Pure, so the rules are unit-tested.
///
/// * Banners: always, except while ad-free (rewarded video).
/// * Full-screen video: only at a natural break, at least [minInterval]
///   apart, at most [maxPerDay] per day, never in the first [installGrace]
///   after install, never while ad-free.
/// * App open ad: each time the app is started or brought back after at
///   least [appOpenAfterBackground] away, except on the very first launch
///   (onboarding) and while ad-free.
/// * Rewarded video: whenever the user asks; removes all ads for
///   [adFreeReward].
class AdPolicy {
  const AdPolicy({
    this.minInterval = const Duration(minutes: 3),
    this.maxPerDay = 6,
    this.installGrace = const Duration(hours: 24),
    this.adFreeReward = const Duration(hours: 24),
    this.appOpenAfterBackground = const Duration(seconds: 30),
  });

  /// Rules for test builds (debug/profile, Google test ads): no 24-hour
  /// wait after install and 30 seconds between full-screen ads, so they can
  /// be seen while testing. Release builds use the normal rules.
  static const testing = AdPolicy(
    minInterval: Duration(seconds: 30),
    maxPerDay: 100,
    installGrace: Duration.zero,
    appOpenAfterBackground: Duration(seconds: 5),
  );

  /// The rules the app uses: [testing] in debug/profile, normal in release.
  static const current = kReleaseMode ? AdPolicy() : testing;

  final Duration minInterval;
  final int maxPerDay;
  final Duration installGrace;
  final Duration adFreeReward;
  final Duration appOpenAfterBackground;

  static int dayKey(DateTime t) => t.year * 10000 + t.month * 100 + t.day;

  bool isAdFree(AdState s, DateTime now) =>
      now.millisecondsSinceEpoch < s.adFreeUntilMs;

  bool showBanners(AdState s, DateTime now) => !isAdFree(s, now);

  int shownToday(AdState s, DateTime now) =>
      s.day == dayKey(now) ? s.dayCount : 0;

  bool canShowInterstitial(AdState s, DateTime now) {
    final ms = now.millisecondsSinceEpoch;
    if (isAdFree(s, now)) return false;
    if (s.firstLaunchMs == 0 ||
        ms - s.firstLaunchMs < installGrace.inMilliseconds) {
      return false;
    }
    if (s.lastInterstitialMs != 0 &&
        ms - s.lastInterstitialMs < minInterval.inMilliseconds) {
      return false;
    }
    return shownToday(s, now) < maxPerDay;
  }

  /// App open ad allowed: not ad-free and not the install's first session
  /// ([firstSession]: ads were first set up during this run of the app).
  bool canShowAppOpen(AdState s, DateTime now, {required bool firstSession}) =>
      !firstSession && s.firstLaunchMs != 0 && !isAdFree(s, now);

  /// Counters after a full-screen ad was shown at [now].
  AdState afterInterstitial(AdState s, DateTime now) => AdState(
        firstLaunchMs: s.firstLaunchMs,
        lastInterstitialMs: now.millisecondsSinceEpoch,
        day: dayKey(now),
        dayCount: shownToday(s, now) + 1,
        adFreeUntilMs: s.adFreeUntilMs,
      );

  /// New ad-free end time after a rewarded video; extends an active period.
  int adFreeUntilAfterReward(AdState s, DateTime now) {
    final from = s.adFreeUntilMs > now.millisecondsSinceEpoch
        ? s.adFreeUntilMs
        : now.millisecondsSinceEpoch;
    return from + adFreeReward.inMilliseconds;
  }
}
