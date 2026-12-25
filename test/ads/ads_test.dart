import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_reader/ads/ads_backend.dart';
import 'package:money_reader/ads/ads_controller.dart';
import 'package:money_reader/app/app_controller.dart';
import 'package:money_reader/data/app_database.dart';
import 'package:money_reader/data/app_settings.dart';
import 'package:money_reader/main.dart';
import 'package:money_reader/parsing/parsing_config.dart';
import 'package:money_reader/parsing/transaction_parser.dart';
import 'package:money_reader/platform/native_status.dart';

import '../widgets/app_smoke_test.dart' show FakeBridge;

class FakeAdsBackend implements AdsBackend {
  FakeAdsBackend({this.consent = true});

  final bool consent;
  int interstitials = 0;
  int rewardedShown = 0;
  bool earnReward = true;
  final ValueNotifier<bool> ready = ValueNotifier(true);

  @override
  Future<bool> initialize() async => consent;
  @override
  ValueListenable<bool> get rewardedReady => ready;
  @override
  Future<bool> showInterstitial() async {
    interstitials++;
    return true;
  }

  int appOpens = 0;
  bool appOpenReady = true;
  @override
  Future<bool> prepareAppOpen() async => appOpenReady;
  @override
  Future<bool> showAppOpen() async {
    appOpens++;
    return true;
  }

  @override
  Future<bool> showRewarded() async {
    rewardedShown++;
    return earnReward;
  }

  @override
  Future<bool> privacyOptionsRequired() async => true;
  @override
  Future<void> showPrivacyOptions() async {}
  @override
  Widget buildBanner() => const SizedBox(height: 50, child: Text('BANNER'));
}

class SpeakingBridge extends FakeBridge {
  SpeakingBridge() : super(NativeStatus.unknown);
  bool speaking = false;
  @override
  Future<bool> isSpeaking() async => speaking;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('AdsController', () {
    late ValueNotifier<AppSettings> settings;
    late Map<String, String> values;
    late FakeAdsBackend backend;
    late DateTime now;
    var speaking = false;

    AdsController make({bool consent = true, Map<String, String>? stored}) {
      values = {...?stored};
      settings = ValueNotifier(AppSettings(Map.of(values)));
      backend = FakeAdsBackend(consent: consent);
      speaking = false;
      return AdsController(
        backend: backend,
        settings: settings,
        save: (k, v) async {
          values[k] = '$v';
          settings.value = AppSettings(Map.of(values));
        },
        isSpeaking: () async => speaking,
        clock: () => now,
      );
    }

    test('banners on; full-screen only after 24 h and never while speaking', () async {
      now = DateTime(2026, 12, 1, 10);
      final ads = make();
      await ads.start();
      expect(ads.bannersVisible.value, isTrue);
      expect(await ads.maybeShowInterstitial(), isFalse, reason: 'install grace');

      now = now.add(const Duration(days: 1, minutes: 1));
      speaking = true;
      expect(await ads.maybeShowInterstitial(), isFalse, reason: 'announcement playing');
      speaking = false;
      expect(await ads.maybeShowInterstitial(), isTrue);
      expect(await ads.maybeShowInterstitial(), isFalse, reason: '3 minute gap');
      expect(backend.interstitials, 1);
      ads.dispose();
    });

    test('rewarded video hides banners and full-screen ads', () async {
      now = DateTime(2026, 12, 1, 10);
      final ads = make();
      await ads.start();
      now = now.add(const Duration(days: 2));
      expect(await ads.watchRewarded(), isTrue);
      expect(ads.bannersVisible.value, isFalse);
      expect(ads.adFreeUntil, now.add(const Duration(hours: 24)));
      expect(await ads.maybeShowInterstitial(), isFalse);
      ads.dispose();
    });

    test('app open ad: not on the first launch, then on every open', () async {
      now = DateTime(2026, 12, 1, 10);
      var ads = make();
      await ads.start();
      expect(backend.appOpens, 0, reason: 'first launch (onboarding)');
      ads.onBackground();
      now = now.add(const Duration(minutes: 5));
      expect(await ads.onForeground(), isFalse, reason: 'still the first session');
      ads.dispose();

      // A later start of the app.
      final first = values[SettingKeys.adsFirstLaunchMs]!;
      ads = make(stored: {SettingKeys.adsFirstLaunchMs: first});
      await ads.start();
      expect(backend.appOpens, 1, reason: 'shown when the app opens');
      now = now.add(const Duration(days: 2));

      // Back after a short switch: no ad.
      ads.onBackground();
      now = now.add(const Duration(seconds: 10));
      expect(await ads.onForeground(), isFalse);
      // Back after a while: ad.
      ads.onBackground();
      now = now.add(const Duration(minutes: 2));
      expect(await ads.onForeground(), isTrue);
      expect(backend.appOpens, 2);
      expect(await ads.maybeShowInterstitial(), isFalse, reason: 'gap after app open ad');

      // Back from a system screen the app opened: no ad.
      ads.skipNextReturn();
      ads.onBackground();
      now = now.add(const Duration(minutes: 2));
      expect(await ads.onForeground(), isFalse);

      // Not while an announcement is playing, nor when no ad loaded.
      speaking = true;
      ads.onBackground();
      now = now.add(const Duration(minutes: 2));
      expect(await ads.onForeground(), isFalse);
      speaking = false;
      backend.appOpenReady = false;
      ads.onBackground();
      now = now.add(const Duration(minutes: 2));
      expect(await ads.onForeground(), isFalse);
      backend.appOpenReady = true;

      // Not while ad-free after a rewarded video.
      expect(await ads.watchRewarded(), isTrue);
      ads.onBackground();
      now = now.add(const Duration(minutes: 2));
      expect(await ads.onForeground(), isFalse);
      expect(backend.appOpens, 2);
      ads.dispose();
    });

    test('without consent no ads at all', () async {
      now = DateTime(2026, 12, 1, 10);
      final ads = make(consent: false);
      await ads.start();
      expect(ads.available.value, isFalse);
      expect(ads.bannersVisible.value, isFalse);
      now = now.add(const Duration(days: 2));
      expect(await ads.maybeShowInterstitial(), isFalse);
      expect(await ads.watchRewarded(), isFalse);
      ads.dispose();
    });
  });

  testWidgets('banner on Home and History, not Settings; rewarded tile works',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final backend = FakeAdsBackend();
    final controller = await tester.runAsync(() async {
      final c = await AppController.forTesting(
        db: AppDatabase(NativeDatabase.memory()),
        bridge: SpeakingBridge(),
        parser: TransactionParser(ParsingConfig.fromJsonString(
            File('assets/config/parsing_rules.json').readAsStringSync())),
        isAndroid: true,
        adsBackend: backend,
      );
      await c.setSetting(SettingKeys.onboardingDone, true);
      return c;
    });

    await tester.pumpWidget(MoneyReaderApp(controller: controller!));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(find.text('BANNER'), findsOneWidget);

    Future<void> tab(String name) async {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(name)));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
    }

    await tab('History');
    expect(find.text('BANNER'), findsOneWidget);
    await tab('Settings');
    expect(find.text('BANNER'), findsNothing);

    final tile = find.text('Watch a video, remove ads for 24 hours');
    await tester.scrollUntilVisible(tile, 300, scrollable: find.byType(Scrollable).last);
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.ensureVisible(tile);
    await tester.pumpAndSettle();
    expect(find.text('Ad privacy choices'), findsOneWidget);
    await tester.tap(tile);
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(backend.rewardedShown, 1);
    expect(find.textContaining('Thank you! No ads until'), findsOneWidget);

    await tab('Home');
    expect(find.text('BANNER'), findsNothing, reason: 'ad-free after reward');
    await tester.runAsync(controller.dispose);
  });
}
