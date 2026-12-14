import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_reader/app/app_controller.dart';
import 'package:money_reader/data/app_settings.dart';
import 'package:money_reader/main.dart';

import 'app_smoke_test.dart' show makeController;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  testWidgets('first frame is the splash picture, not the blank launch screen',
      (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final pending = Completer<AppController>();
    await tester.pumpWidget(StartupApp(create: () => pending.future));
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as AssetImage).assetName, 'assets/branding/splash.jpg');
    expect(image.fit, BoxFit.cover);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    // Let the startup timeout fire so no timer outlives the test.
    await tester.pump(StartupApp.timeout + const Duration(seconds: 1));
  });

  testWidgets('a startup failure shows an error and Retry opens the app',
      (tester) async {
    var calls = 0;
    AppController? controller;
    Future<AppController> create() async {
      calls++;
      if (calls == 1) throw StateError('database is locked');
      controller = await makeController(android: true);
      await controller!.setSetting(SettingKeys.onboardingDone, true);
      return controller!;
    }

    await tester.pumpWidget(StartupApp(create: create, minSplash: Duration.zero));
    await tester.pump();
    expect(find.text("Voice Payment Alert couldn't start"), findsOneWidget);
    expect(find.textContaining('database is locked'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    await tester.pump();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(calls, 2);
    await tester.runAsync(controller!.dispose);
  });

  testWidgets('the splash stays at least minSplash even if loading is instant',
      (tester) async {
    final controller = await tester.runAsync(() async {
      final c = await makeController(android: true);
      await c.setSetting(SettingKeys.onboardingDone, true);
      return c;
    });
    await tester.pumpWidget(StartupApp(
        create: () async => controller!, minSplash: const Duration(seconds: 1)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(MoneyReaderApp), findsNothing, reason: 'splash still up');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.byType(MoneyReaderApp), findsOneWidget);
    await tester.runAsync(controller!.dispose);
  });

  testWidgets('a startup that never finishes times out with Retry',
      (tester) async {
    await tester.pumpWidget(StartupApp(
        create: () => Completer<AppController>().future, minSplash: Duration.zero));
    await tester.pump(StartupApp.timeout + const Duration(seconds: 1));
    expect(find.text("Voice Payment Alert couldn't start"), findsOneWidget);
    expect(find.textContaining('took too long'), findsOneWidget);
  });
}
