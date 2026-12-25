import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_reader/app/app_controller.dart';
import 'package:money_reader/data/app_database.dart';
import 'package:money_reader/data/app_settings.dart';
import 'package:money_reader/main.dart';
import 'package:money_reader/parsing/parsing_config.dart';
import 'package:money_reader/parsing/transaction_parser.dart';
import 'package:money_reader/platform/native_bridge.dart';
import 'package:money_reader/platform/native_status.dart';

class FakeBridge extends NativeBridge {
  FakeBridge(this.status);

  final NativeStatus status;
  final spoken = <String>[];
  final genders = <String>[];

  @override
  Future<List<TtsVoice>> getVoices(String language) async => [
        TtsVoice('$language-pk-x-aaa-local', '$language-PK', 'female', false),
        TtsVoice('$language-pk-x-bbb-network', '$language-PK', 'male', true),
      ];

  @override
  Stream<NativeEvent> get events => const Stream.empty();

  @override
  Future<NativeStatus> getStatus() async => status;

  @override
  Future<List<InstalledApp>> getInstalledApps({bool includeIcons = true}) async =>
      const [InstalledApp('com.techlogix.mobilinkcustomer', 'JazzCash', null)];

  @override
  Future<bool> rebindListener() async => true;

  @override
  Future<void> invalidateCaches() async {}

  @override
  Future<bool> speak({
    required String text,
    required String localeTag,
    required double rate,
    required double volume,
    String? fallbackText,
    String gender = 'female',
    String? voiceName,
  }) async {
    spoken.add(text);
    genders.add(gender);
    return true;
  }

  @override
  Future<ProcessTextResult?> processText(String text) async => null;
}

Future<AppController> makeController({required bool android}) async {
  final parser = TransactionParser(ParsingConfig.fromJsonString(
      File('assets/config/parsing_rules.json').readAsStringSync()));
  return AppController.forTesting(
    db: AppDatabase(NativeDatabase.memory()),
    bridge: FakeBridge(NativeStatus(
      platform: android ? 'android' : 'ios',
      notificationAccess: true,
      listenerConnected: true,
      ttsAvailable: true,
      lastForceStopMs: android ? 1000 : 0,
    )),
    parser: parser,
    isAndroid: android,
  );
}

void main() {
  // Each test opens its own in-memory database.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  for (final android in [true, false]) {
    testWidgets('all tabs render (${android ? 'Android' : 'iOS'})',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);

      final controller =
          await tester.runAsync(() => makeController(android: android));
      await tester.runAsync(
          () => controller!.setSetting(SettingKeys.onboardingDone, true));
      await tester.runAsync(() => controller!.processText(
          'You have received Rs. 5,000 from Ahmed Khan.'));

      await tester.pumpWidget(MoneyReaderApp(controller: controller!));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();

      expect(find.text('Voice Payment Alert is ON'), findsOneWidget);
      // "Read a message" only on iOS, which can't read notifications.
      expect(find.text('Read a message'), android ? findsNothing : findsOneWidget);
      // Home: last transaction with its details, and today's totals.
      await tester.scrollUntilVisible(find.text("Today's total"), 300,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Ahmed Khan'), findsOneWidget);
      expect(find.text('+ PKR 5,000'), findsOneWidget);
      expect(find.text('1 transaction'), findsOneWidget);
      await tester.scrollUntilVisible(
          find.text('Voice Payment Alert is ON'), -300,
          scrollable: find.byType(Scrollable).first);
      if (android) {
        expect(find.textContaining('force-stopped'), findsOneWidget);
        await tester.scrollUntilVisible(find.text('Background service'), 300,
            scrollable: find.byType(Scrollable).first);
        expect(find.text('Background service'), findsOneWidget);
        expect(find.text('Notification access'), findsOneWidget);
      }

      final tabs = android
          ? ['History', 'Applications', 'Settings', 'Home']
          : ['History', 'Settings', 'Home'];
      for (final tab in tabs) {
        await tester.tap(find.descendant(
            of: find.byType(NavigationBar), matching: find.text(tab)));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pumpAndSettle();
      }

      // History shows the stored transaction; open its details.
      await tester.tap(find.descendant(
          of: find.byType(NavigationBar), matching: find.text('History')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(find.text('From Ahmed Khan'), findsOneWidget);
      // Summary of all dates by default.
      expect(find.text('All dates'), findsOneWidget);
      expect(find.text('1 transaction'), findsOneWidget);

      // Calendar in the top bar: choose "This month" -> totals and list on
      // the same screen.
      await tester.tap(find.byTooltip('Select dates'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('This month'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(find.text('This month'), findsOneWidget);
      expect(find.text('From Ahmed Khan'), findsOneWidget);
      expect(find.text('1 transaction'), findsOneWidget);

      // Yesterday has nothing.
      await tester.tap(find.byTooltip('Select dates'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yesterday'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(find.text('No transactions in these dates'), findsOneWidget);
      expect(find.text('0 transactions'), findsNWidgets(2));

      // Back to all dates.
      await tester.tap(find.byTooltip('Show all dates'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(find.text('All dates'), findsOneWidget);

      // One day from the calendar: today.
      await tester.tap(find.byTooltip('Select dates'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('One day…'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(find.text('Today'), findsWidgets);
      expect(find.text('From Ahmed Khan'), findsOneWidget);
      expect(find.byTooltip('Show all dates'), findsOneWidget);


      await tester.tap(find.text('From Ahmed Khan'));
      await tester.pumpAndSettle();
      expect(find.text('PKR 5,000'), findsOneWidget);

      await tester.runAsync(controller.dispose);
    });
  }

  testWidgets('choosing Male previews a male voice; voice picker works',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final controller =
        await tester.runAsync(() => makeController(android: true));
    await tester.runAsync(
        () => controller!.setSetting(SettingKeys.onboardingDone, true));
    await tester.pumpWidget(MoneyReaderApp(controller: controller!));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Settings')));
    await tester.pumpAndSettle();

    final bridge = controller.bridge as FakeBridge;
    await tester.tap(find.text('Male · مرد'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(bridge.genders.last, 'male');
    expect(controller.settings.value.voiceGender.name, 'male');

    await tester.ensureVisible(find.text('Urdu male voice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Urdu male voice'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(find.text('Automatic (recommended)'), findsOneWidget);
    await tester.tap(find.text('Voice 2 · Male'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(controller.settings.value.voiceName, 'ur-pk-x-bbb-network');
    await tester.runAsync(controller.dispose);
  });

  testWidgets('onboarding renders on first Android launch', (tester) async {
    final controller = await tester.runAsync(() => makeController(android: true));
    await tester.pumpWidget(MoneyReaderApp(controller: controller!));
    await tester.pump();

    // First screen: choose the app language.
    expect(find.text('Choose your language'), findsOneWidget);
    expect(find.text('اپنی زبان منتخب کریں'), findsOneWidget);
    await tester.tap(find.text('English'));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(controller.settings.value.appLanguage, 'en');
    expect(controller.settings.value.language.code, 'en');
    expect(find.text('Welcome to Voice Payment Alert'), findsOneWidget);

    // Step 4: announcement hours.
    final setHours = find.text('Set hours');
    await tester.scrollUntilVisible(setHours, 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('When should payments be spoken?'), findsOneWidget);
    expect(find.textContaining('From '), findsNothing);
    await tester.ensureVisible(setHours);
    await tester.pumpAndSettle();
    await tester.tap(setHours);
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(controller.settings.value.announceHoursEnabled, isTrue);
    expect(find.text('From 9:00 AM'), findsOneWidget);
    expect(find.text('Until 10:00 PM'), findsOneWidget);

    // Step 5: voice. Urdu + female preselected; tapping Male saves and previews it.
    final male = find.text('Male · مرد');
    await tester.scrollUntilVisible(male, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(male);
    await tester.pumpAndSettle();
    expect(find.text('Choose the voice'), findsOneWidget);
    expect(controller.settings.value.voiceChosen, isFalse);
    await tester.tap(male);
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(controller.settings.value.voiceGender.name, 'male');
    expect(controller.settings.value.voiceChosen, isTrue);
    expect((controller.bridge as FakeBridge).genders.last, 'male');
    expect(find.text('English male voice'), findsOneWidget);
    expect(find.text('Play test'), findsOneWidget);
    await tester.runAsync(controller.dispose);
  });

  testWidgets('choosing Urdu on first launch shows the app in Urdu, right to left',
      (tester) async {
    final controller = await tester.runAsync(() => makeController(android: true));
    await tester.pumpWidget(MoneyReaderApp(controller: controller!));
    await tester.pump();
    await tester.tap(find.text('اردو'));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(controller.settings.value.appLanguage, 'ur');
    expect(controller.settings.value.language.code, 'ur');
    final welcome = find.text('وائس پیمنٹ الرٹ میں خوش آمدید');
    expect(welcome, findsOneWidget);
    expect(Directionality.of(tester.element(welcome)), TextDirection.rtl);
    expect(find.text('Welcome to Voice Payment Alert'), findsNothing);
    expect(find.text('نوٹیفکیشن تک رسائی (ضروری)'), findsOneWidget);

    // Finish onboarding: the home screen and tabs are in Urdu too.
    await tester.runAsync(
        () => controller.setSetting(SettingKeys.onboardingDone, true));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(find.text('وائس پیمنٹ الرٹ آن ہے'), findsOneWidget);
    expect(find.text('سیٹنگز'), findsOneWidget);

    // Settings → App language → English switches back straight away.
    await tester.tap(find.text('سیٹنگز'));
    await tester.pumpAndSettle();
    expect(find.text('ایپ کی زبان'), findsOneWidget);
    await tester.tap(find.text('English').first);
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(controller.settings.value.appLanguage, 'en');
    expect(find.text('App language'), findsOneWidget);
    // Announcements stay in Urdu: the two languages are separate settings.
    expect(controller.settings.value.language.code, 'ur');
    // Let queries started by the last rebuilds finish before closing.
    await tester.pumpWidget(const SizedBox());
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    }
    await tester.runAsync(controller.dispose);
  });

  testWidgets('users who finished onboarding before are not asked for the language',
      (tester) async {
    final controller = await tester.runAsync(() => makeController(android: true));
    await tester.runAsync(
        () => controller!.setSetting(SettingKeys.onboardingDone, true));
    await tester.pumpWidget(MoneyReaderApp(controller: controller!));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(find.text('Choose your language'), findsNothing);
    expect(find.text('Voice Payment Alert is ON'), findsOneWidget);
    // Let the home screen's queries finish before closing the database.
    await tester.pumpWidget(const SizedBox());
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    }
    await tester.runAsync(controller.dispose);
  });

  testWidgets('a tapped daily summary opens History on that day', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final controller = await tester.runAsync(() => makeController(android: true));
    await tester.runAsync(() async {
      await controller!.setSetting(SettingKeys.onboardingDone, true);
      await controller.processText('You have received Rs. 5,000 from Ahmed Khan.');
    });
    await tester.pumpWidget(MoneyReaderApp(controller: controller!));
    Future<void> settle() async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
    }

    await settle();
    // Settings has the switch, on by default.
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Settings')));
    await settle();
    await tester.scrollUntilVisible(
        find.textContaining("yesterday's received"), 300,
        scrollable: find.byType(Scrollable).first);
    expect(controller.settings.value.dailySummaryEnabled, isTrue);
    // The fake reports notifications as blocked: the Allow button shows.
    expect(find.text('Notifications are turned off for this app'), findsOneWidget);
    // Debug builds (tests run as one) have a test-notification button.
    expect(find.text('Send test notification (debug)', skipOffstage: false), findsOneWidget);

    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    controller.openHistory.value = OpenHistoryRequest(yesterday);
    await settle();
    expect(find.text('History'), findsWidgets);
    expect(find.text('Yesterday'), findsWidgets);
    expect(find.text('No transactions in these dates'), findsOneWidget);
    expect(find.byTooltip('Show all dates'), findsOneWidget);

    // The same day tapped again after "show all" is shown again.
    await tester.tap(find.byTooltip('Show all dates'));
    await settle();
    expect(find.text('All dates'), findsOneWidget);
    controller.openHistory.value = OpenHistoryRequest(yesterday);
    await settle();
    expect(find.text('No transactions in these dates'), findsOneWidget);

    await tester.runAsync(controller.dispose);
  });

  testWidgets('the language screen moves on even when saving fails', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final failing = _FailingSettingsWrites();
    final controller = await tester.runAsync(() => AppController.forTesting(
          db: AppDatabase(NativeDatabase.memory().interceptWith(failing)),
          bridge: FakeBridge(const NativeStatus(platform: 'android')),
          parser: TransactionParser(ParsingConfig.fromJsonString(
              File('assets/config/parsing_rules.json').readAsStringSync())),
          isAndroid: true,
        ));
    failing.enabled = true;
    await tester.pumpWidget(MoneyReaderApp(controller: controller!));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    expect(find.text('Choose your language'), findsOneWidget);

    await tester.tap(find.text('English'));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    expect(find.text('Choose your language'), findsNothing);
    expect(find.text('Welcome to Voice Payment Alert'), findsOneWidget);
    expect(find.textContaining("Couldn't save the setting"), findsOneWidget);
    expect(find.textContaining('disk I/O'), findsOneWidget);

    failing.enabled = false;
    await tester.runAsync(controller.dispose);
  });

  testWidgets('the language screen moves on even when saving hangs', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    final failing = _FailingSettingsWrites()..hang = true;
    final controller = await tester.runAsync(() => AppController.forTesting(
          db: AppDatabase(NativeDatabase.memory().interceptWith(failing)),
          bridge: FakeBridge(const NativeStatus(platform: 'android')),
          parser: TransactionParser(ParsingConfig.fromJsonString(
              File('assets/config/parsing_rules.json').readAsStringSync())),
          isAndroid: true,
        ));
    failing.enabled = true;
    await tester.pumpWidget(MoneyReaderApp(controller: controller!));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();

    await tester.tap(find.text('English'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Choose your language'), findsNothing);
    expect(find.text('Welcome to Voice Payment Alert'), findsOneWidget);

    // After the time limit the stuck write is reported.
    await tester.pump(AppController.settingWriteTimeout + const Duration(seconds: 1));
    await tester.pump();
    expect(find.textContaining("Couldn't save the setting"), findsOneWidget);
    expect(find.textContaining('TimeoutException'), findsOneWidget);

    failing.enabled = false;
    failing.release();
    await tester.pump(const Duration(seconds: 11));
    await tester.runAsync(controller.dispose);
  });
}

/// Makes every write to app_settings fail, like a phone whose database
/// rejects the statement.
class _FailingSettingsWrites extends QueryInterceptor {
  bool enabled = false;

  /// Writes never finish (until [release]) instead of failing.
  bool hang = false;
  final _stuck = <Completer<int>>[];

  void release() {
    for (final c in _stuck) {
      c.completeError(StateError('released'));
    }
    _stuck.clear();
  }

  @override
  Future<int> runInsert(QueryExecutor executor, String statement, List<Object?> args) {
    if (enabled && statement.contains('app_settings')) {
      if (hang) {
        final c = Completer<int>();
        _stuck.add(c);
        return c.future;
      }
      throw StateError('disk I/O error (simulated)');
    }
    return super.runInsert(executor, statement, args);
  }
}
