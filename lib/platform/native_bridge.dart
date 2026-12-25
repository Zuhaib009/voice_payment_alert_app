import 'dart:async';

import 'package:flutter/services.dart';

import 'native_status.dart';

/// An installed, launchable application (Android only).
class InstalledApp {
  const InstalledApp(this.packageName, this.label, this.icon);

  final String packageName;
  final String label;
  final Uint8List? icon;
}

/// A text-to-speech voice installed on the device.
class TtsVoice {
  const TtsVoice(this.name, this.locale, this.gender, this.networkRequired);

  final String name;
  final String locale;

  /// `female`, `male` or `unknown` (as detected by the native side).
  final String gender;
  final bool networkRequired;
}


/// Result of running text through the native pipeline.
class ProcessTextResult {
  const ProcessTextResult(this.status, {this.reason, this.transactionId});

  /// `stored`, `duplicate`, `rejected`, `disabled` or `error`.
  final String status;
  final String? reason;
  final int? transactionId;
}

/// Events pushed from the native background pipeline.
sealed class NativeEvent {
  const NativeEvent();
}

class TransactionAddedEvent extends NativeEvent {
  const TransactionAddedEvent(this.id);
  final int id;
}

class ListenerStatusEvent extends NativeEvent {
  const ListenerStatusEvent(this.connected);
  final bool connected;
}

/// Thin typed wrapper around the platform channels.
///
/// Android: MainActivity.kt / NativeBridge.kt. iOS: AppDelegate.swift.
class NativeBridge {
  NativeBridge({MethodChannel? methods, EventChannel? events})
      : _methods = methods ?? const MethodChannel('money_reader/native'),
        _events = events ?? const EventChannel('money_reader/events');

  final MethodChannel _methods;
  final EventChannel _events;

  Stream<NativeEvent>? _eventStream;

  Stream<NativeEvent> get events => _eventStream ??= _events
      .receiveBroadcastStream()
      .handleError((Object _) {}, test: (e) => e is MissingPluginException)
      .map<NativeEvent?>((dynamic raw) {
        if (raw is! Map) return null;
        switch (raw['event']) {
          case 'transaction_added':
            return TransactionAddedEvent((raw['id'] as num).toInt());
          case 'listener_status':
            return ListenerStatusEvent(raw['connected'] == true);
        }
        return null;
      })
      .where((e) => e != null)
      .cast<NativeEvent>()
      .asBroadcastStream();

  Future<T?> _invoke<T>(String method, [Object? args]) async {
    try {
      return await _methods.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    }
  }

  Future<NativeStatus> getStatus() async {
    final map = await _invoke<Map<Object?, Object?>>('getStatus');
    return map == null ? NativeStatus.unknown : NativeStatus.fromMap(map);
  }

  /// Called just before the app sends the user to a system screen, so the
  /// return isn't treated as a fresh app open (no app open ad then).
  VoidCallback? onOpensSystemScreen;

  Future<void> openNotificationAccessSettings() {
    onOpensSystemScreen?.call();
    return _invoke<void>('openNotificationAccessSettings');
  }

  Future<void> openBatteryOptimizationSettings() {
    onOpensSystemScreen?.call();
    return _invoke<void>('openBatteryOptimizationSettings');
  }

  Future<void> openAppDetails() {
    onOpensSystemScreen?.call();
    return _invoke<void>('openAppDetails');
  }

  Future<bool> rebindListener() async =>
      await _invoke<bool>('rebindListener') ?? false;

  /// Launchable apps. Icons are PNG-encoded natively, so skip them when only
  /// package names are needed.
  Future<List<InstalledApp>> getInstalledApps({bool includeIcons = true}) async {
    final list = await _invoke<List<Object?>>(
            'getInstalledApps', {'includeIcons': includeIcons}) ??
        const [];
    return list.whereType<Map<Object?, Object?>>().map((m) {
      return InstalledApp(
        m['packageName'] as String,
        m['label'] as String? ?? m['packageName'] as String,
        m['icon'] as Uint8List?,
      );
    }).toList();
  }

  /// Speaks [text]. [fallbackText] (English) is used when no voice exists
  /// for [localeTag]. Returns false when speech could not start.
  Future<bool> speak({
    required String text,
    required String localeTag,
    required double rate,
    required double volume,
    String? fallbackText,
    String gender = 'female',
    String? voiceName,
  }) async =>
      await _invoke<bool>('speak', {
        'text': text,
        'language': localeTag,
        'rate': rate,
        'volume': volume,
        'fallbackText': fallbackText,
        'gender': gender,
        'voiceName': voiceName,
      }) ??
      false;

  /// Opens the system text-to-speech settings (to install voices).
  Future<bool> openTtsSettings() async {
    onOpensSystemScreen?.call();
    return await _invoke<bool>('openTtsSettings') ?? false;
  }

  /// Installed voices for a language code (`ur` or `en`).
  Future<List<TtsVoice>> getVoices(String language) async {
    final list = await _invoke<List<Object?>>('getVoices', {'language': language}) ??
        const [];
    return list.whereType<Map<Object?, Object?>>().map((m) => TtsVoice(
          m['name'] as String,
          m['locale'] as String? ?? '',
          m['gender'] as String? ?? 'unknown',
          m['networkRequired'] == true,
        )).toList();
  }

  /// Tells the native pipeline that settings or monitored apps changed.
  Future<void> invalidateCaches() => _invoke<void>('invalidateCaches');

  /// Asks to allow notifications: the system dialog where Android still shows
  /// it, otherwise the app's notification settings. Returns `dialog`,
  /// `settings`, `granted`, or null where not available.
  Future<String?> requestNotificationPermission() {
    onOpensSystemScreen?.call();
    return _invoke<String>('requestNotificationPermission');
  }

  /// Debug builds: posts yesterday's summary notification now. False when
  /// notifications are not allowed (or not available).
  Future<bool> showTestSummary() async =>
      await _invoke<bool>('showTestSummary') ?? false;

  /// Re-arms (or cancels) the after-midnight summary alarm.
  Future<void> scheduleDailySummary() => _invoke<void>('scheduleDailySummary');

  /// The day of a tapped daily summary notification, once; else null.
  Future<DateTime?> takeOpenHistoryDay() async {
    final ms = await _invoke<num>('takeOpenHistoryDay');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms.toInt());
  }

  Future<void> stopSpeaking() => _invoke<void>('stopSpeaking');

  /// True while an announcement is being spoken or waiting to be.
  Future<bool> isSpeaking() async => await _invoke<bool>('isSpeaking') ?? false;

  /// Android only: runs [text] through the real background pipeline.
  Future<ProcessTextResult?> processText(String text) async {
    final map =
        await _invoke<Map<Object?, Object?>>('processText', {'text': text});
    if (map == null) return null;
    return ProcessTextResult(
      map['status'] as String? ?? 'error',
      reason: map['reason'] as String?,
      transactionId: (map['transactionId'] as num?)?.toInt(),
    );
  }
}
