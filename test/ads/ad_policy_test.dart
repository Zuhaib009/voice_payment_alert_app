import 'package:flutter_test/flutter_test.dart';
import 'package:money_reader/ads/ad_policy.dart';

void main() {
  const policy = AdPolicy();
  final install = DateTime(2026, 12, 1, 9);
  int ms(DateTime t) => t.millisecondsSinceEpoch;

  test('no full-screen ads in the first 24 hours', () {
    final s = AdState(firstLaunchMs: ms(install));
    expect(policy.canShowInterstitial(s, install.add(const Duration(hours: 23))), isFalse);
    expect(policy.canShowInterstitial(s, install.add(const Duration(hours: 25))), isTrue);
    // Not set up yet: never.
    expect(policy.canShowInterstitial(const AdState(), install), isFalse);
  });

  test('at least 3 minutes apart and at most 6 a day', () {
    var now = install.add(const Duration(days: 2));
    var s = AdState(firstLaunchMs: ms(install));
    for (var i = 0; i < 6; i++) {
      expect(policy.canShowInterstitial(s, now), isTrue, reason: 'ad ${i + 1}');
      s = policy.afterInterstitial(s, now);
      expect(policy.canShowInterstitial(s, now.add(const Duration(minutes: 2))), isFalse);
      now = now.add(const Duration(minutes: 4));
    }
    expect(policy.shownToday(s, now), 6);
    expect(policy.canShowInterstitial(s, now), isFalse);
    // The count starts again the next day.
    final tomorrow = DateTime(now.year, now.month, now.day + 1, 8);
    expect(policy.canShowInterstitial(s, tomorrow), isTrue);
    expect(policy.afterInterstitial(s, tomorrow).dayCount, 1);
  });

  test('rewarded video removes all ads for 24 hours and stacks', () {
    final now = install.add(const Duration(days: 3));
    var s = AdState(firstLaunchMs: ms(install));
    final until = policy.adFreeUntilAfterReward(s, now);
    expect(until, ms(now.add(const Duration(hours: 24))));
    s = AdState(firstLaunchMs: s.firstLaunchMs, adFreeUntilMs: until);
    final later = now.add(const Duration(hours: 1));
    expect(policy.showBanners(s, later), isFalse);
    expect(policy.canShowInterstitial(s, later), isFalse);
    expect(policy.adFreeUntilAfterReward(s, later), until + const Duration(hours: 24).inMilliseconds);
    final after = now.add(const Duration(hours: 25));
    expect(policy.showBanners(s, after), isTrue);
    expect(policy.canShowInterstitial(s, after), isTrue);
  });

  test('test builds: no install wait, 30 s between full-screen ads', () {
    const p = AdPolicy.testing;
    final t0 = DateTime(2026, 1, 1, 12);
    final s = AdState(firstLaunchMs: t0.millisecondsSinceEpoch);
    expect(p.canShowInterstitial(s, t0), isTrue);
    final after = p.afterInterstitial(s, t0);
    expect(p.canShowInterstitial(after, t0.add(const Duration(seconds: 10))), isFalse);
    expect(p.canShowInterstitial(after, t0.add(const Duration(seconds: 31))), isTrue);
    // Tests run in debug mode, so the app uses the testing rules.
    expect(identical(AdPolicy.current, AdPolicy.testing), isTrue);
  });
}
