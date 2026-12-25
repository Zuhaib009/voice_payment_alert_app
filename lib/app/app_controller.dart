import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';

import '../ads/ad_config.dart';
import '../ads/ads_backend.dart';
import '../ads/ad_policy.dart';
import '../ads/ads_controller.dart';
import '../ads/google_ads_backend.dart';
import '../data/app_database.dart';
import '../data/app_settings.dart';
import '../data/repositories.dart';
import '../parsing/parsing_config.dart';
import '../parsing/transaction_parser.dart';
import '../platform/native_bridge.dart';
import '../platform/native_status.dart';
import '../processing/local_transaction_processor.dart';
import '../parsing/transaction_type.dart';
import '../speech/announcement_formatter.dart';
import '../speech/urdu_transliterator.dart';
import '../speech/voice_gender.dart';

/// Wires together the database, repositories and platform bridge, and keeps
/// the latest settings and native status for the UI.
///
/// Nothing here is needed for background detection on Android: the Kotlin
/// pipeline works without the Flutter engine running.
class AppController with WidgetsBindingObserver {
  AppController._({
    required this.db,
    required this.bridge,
    required this.parser,
    this.urduNames,
    bool? isAndroid,
    AdsBackend adsBackend = const NoAdsBackend(),
  })  : _isAndroid = isAndroid ?? Platform.isAndroid,
        settingsRepo = SettingsRepository(db),
        transactions = TransactionsRepository(db),
        monitoredApps = MonitoredAppsRepository(db) {
    ads = AdsController(
      backend: adsBackend,
      settings: settings,
      save: setSetting,
      isSpeaking: bridge.isSpeaking,
      policy: AdPolicy.current,
    );
    bridge.onOpensSystemScreen = ads.skipNextReturn;
  }

  /// Banner, full-screen and rewarded ads; started by the home screen.
  late final AdsController ads;

  final AppDatabase db;
  final NativeBridge bridge;
  final TransactionParser parser;

  /// Urdu spellings of names; null if the asset could not be loaded.
  final UrduTransliterator? urduNames;
  final SettingsRepository settingsRepo;
  final TransactionsRepository transactions;
  final MonitoredAppsRepository monitoredApps;

  final ValueNotifier<AppSettings> settings =
      ValueNotifier(AppSettings.defaults);
  final ValueNotifier<NativeStatus> status =
      ValueNotifier(NativeStatus.unknown);
  final ValueNotifier<bool> ready = ValueNotifier(false);

  /// Set when the daily summary notification was tapped: History shows that day.
  final ValueNotifier<OpenHistoryRequest?> openHistory = ValueNotifier(null);

  /// Reads a pending summary tap from the native side.
  Future<void> checkOpenHistory() async {
    if (!isAndroid) return;
    try {
      final day = await bridge.takeOpenHistoryDay();
      if (day != null) openHistory.value = OpenHistoryRequest(day);
    } catch (e) {
      debugPrint('takeOpenHistoryDay failed: $e');
    }
  }

  /// Turns the daily summary on or off and re-arms the native alarm.
  Future<void> setDailySummary(bool enabled) async {
    await setSetting(SettingKeys.dailySummary, enabled);
    if (isAndroid) {
      await bridge.scheduleDailySummary().catchError((Object _) {});
      if (enabled && !status.value.notificationsEnabled) {
        await requestNotifications();
      }
    }
  }

  /// Shows Android's notification permission dialog (or its settings).
  Future<void> requestNotifications() async {
    try {
      await bridge.requestNotificationPermission();
    } catch (e) {
      debugPrint('requestNotificationPermission failed: $e');
    }
  }

  StreamSubscription<AppSettings>? _settingsSub;
  StreamSubscription<NativeEvent>? _eventsSub;
  StreamSubscription<Object?>? _appsSub;

  late final LocalTransactionProcessor _localProcessor =
      LocalTransactionProcessor(
    parser: parser,
    transactions: transactions,
    settings: settingsRepo,
    bridge: bridge,
    urduNames: urduNames,
  );

  final bool _isAndroid;

  bool get isAndroid => _isAndroid;

  static Future<AppController> create() async {
    final config = ParsingConfig.fromJsonString(
        await rootBundle.loadString('assets/config/parsing_rules.json'));
    UrduTransliterator? urduNames;
    try {
      urduNames = UrduTransliterator.fromJsonString(
          await rootBundle.loadString('assets/config/urdu_names.json'));
    } catch (_) {
      // Names are then announced as written; not worth failing startup for.
    }
    final controller = AppController._(
      db: AppDatabase(),
      bridge: NativeBridge(),
      parser: TransactionParser(config),
      urduNames: urduNames,
      adsBackend: AdConfig.enabled ? GoogleAdsBackend() : const NoAdsBackend(),
    );
    try {
      await controller._init();
    } catch (_) {
      // Release the database so a retry can open it again.
      await controller.dispose().catchError((Object _) {});
      rethrow;
    }
    return controller;
  }

  /// For widget tests: an initialised controller over the given parts.
  @visibleForTesting
  static Future<AppController> forTesting({
    required AppDatabase db,
    required NativeBridge bridge,
    required TransactionParser parser,
    required bool isAndroid,
    UrduTransliterator? urduNames,
    AdsBackend adsBackend = const NoAdsBackend(),
  }) async {
    final controller = AppController._(
        db: db,
        bridge: bridge,
        parser: parser,
        urduNames: urduNames,
        isAndroid: isAndroid,
        adsBackend: adsBackend);
    await controller._init();
    return controller;
  }

  Future<void> _init() async {
    settings.value = await settingsRepo.load();
    _settingsSub = settingsRepo.watch().listen((s) {
      settings.value = s.withValues(_unsaved);
      bridge.invalidateCaches();
    });
    _appsSub = monitoredApps.watch().listen((_) => bridge.invalidateCaches());
    _eventsSub = bridge.events.listen((event) {
      switch (event) {
        case TransactionAddedEvent():
          db.notifyExternalChange();
        case ListenerStatusEvent():
          refreshStatus();
      }
    });
    WidgetsBinding.instance.addObserver(this);
    // The native calls below only improve what the first screen shows. A
    // slow or failing one must never keep the app from opening.
    await _optional(refreshStatus);
    if (isAndroid) {
      await _optional(_seedMonitoredApps);
      // Recover the listener binding after a force-stop or update.
      final s = status.value;
      if (s.notificationAccess && !s.listenerConnected) {
        await _optional(bridge.rebindListener);
      }
    }
    ready.value = true;
  }

  static Future<void> _optional(Future<Object?> Function() step) async {
    try {
      await step().timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('Startup step skipped: $e');
    }
  }

  Future<void> _seedMonitoredApps() async {
    final installed =
        (await bridge.getInstalledApps(includeIcons: false)).map((a) => a.packageName).toSet();
    await monitoredApps.seedDefaults(await KnownApp.loadFromAssets(), installed);
  }

  Future<void> refreshStatus() async {
    status.value = await bridge.getStatus();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) ads.onBackground();
    if (state == AppLifecycleState.resumed) {
      ads.onForeground();
      // The native side may have written while the UI was paused, and the
      // user may have changed permissions in system settings.
      db.notifyExternalChange();
      refreshStatus();
      checkOpenHistory();
    }
  }

  /// Saves a setting. The new value applies at once, before the database
  /// write finishes; if the write fails the value still applies for this
  /// run of the app (so a screen never gets stuck) and [storageError]
  /// reports the failure.
  Future<void> setSetting(String key, Object value) async {
    final text = value.toString();
    _unsaved[key] = text;
    settings.value = settings.value.withValues({key: text});
    try {
      await settingsRepo.set(key, value).timeout(settingWriteTimeout);
      _unsaved.remove(key);
    } catch (e, st) {
      debugPrint('Saving setting $key failed: $e\n$st');
      storageError.value = '$e';
    }
  }

  /// A write that takes longer counts as failed (reported, app goes on).
  static const settingWriteTimeout = Duration(seconds: 8);

  /// Settings whose database write failed, kept on top of stored values.
  final Map<String, String> _unsaved = {};

  /// Last database write failure, shown to the user; null when none.
  final ValueNotifier<String?> storageError = ValueNotifier(null);

  /// Runs pasted or typed text through the pipeline (native on Android).
  Future<ProcessTextResult> processText(String text) async {
    if (isAndroid) {
      final result = await bridge.processText(text);
      if (result != null) {
        db.notifyExternalChange();
        return result;
      }
    }
    return _localProcessor.process(text);
  }

  Future<bool> testVoice({String? voiceName, VoiceGender? gender}) => announce(
        type: TransactionType.received,
        amountMinor: 250000,
        counterparty: 'Ahmed Khan',
        voiceName: voiceName,
        gender: gender,
      );

  /// Speaks a transaction with the current voice settings.
  /// [voiceName] previews a specific voice instead of the configured one.
  Future<bool> announce({
    required TransactionType type,
    required int amountMinor,
    String? counterparty,
    String? voiceName,
    VoiceGender? gender,
  }) {
    final s = settings.value;
    final effectiveGender = gender ?? s.voiceGender;
    return bridge.speak(
      text: AnnouncementFormatter.format(
        language: s.language,
        type: type,
        amountMinor: amountMinor,
        counterparty: counterparty,
        urduNames: urduNames,
      ),
      gender: effectiveGender.name,
      voiceName: voiceName ?? s.voiceNameFor(s.language, effectiveGender),
      fallbackText: AnnouncementFormatter.fallbackFor(s.language,
          type: type, amountMinor: amountMinor, counterparty: counterparty),
      localeTag: s.language.localeTag,
      rate: s.speechRate,
      volume: s.volume,
    );
  }

  Future<void> dispose() async {
    ads.dispose();
    WidgetsBinding.instance.removeObserver(this);
    await _settingsSub?.cancel();
    await _eventsSub?.cancel();
    await _appsSub?.cancel();
    await db.close();
  }
}

/// A request to show one day in History. Each tap is a new object, so the
/// same day can be requested twice.
class OpenHistoryRequest {
  OpenHistoryRequest(this.day);
  final DateTime day;
}
