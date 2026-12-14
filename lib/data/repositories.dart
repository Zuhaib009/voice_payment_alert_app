import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../parsing/transaction_type.dart';
import 'app_database.dart';
import 'app_settings.dart';

class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  Stream<AppSettings> watch() => _db
      .select(_db.appSettingsTable)
      .watch()
      .map((rows) => AppSettings({for (final r in rows) r.key: r.value}));

  Future<AppSettings> load() async {
    final rows = await _db.select(_db.appSettingsTable).get();
    return AppSettings({for (final r in rows) r.key: r.value});
  }

  Future<void> set(String key, Object value) => _db
      .into(_db.appSettingsTable)
      .insertOnConflictUpdate(SettingRow(key: key, value: value.toString()));
}

enum HistoryFilter { all, received, sent }

class TransactionsRepository {
  TransactionsRepository(this._db);

  final AppDatabase _db;

  Stream<List<TransactionRow>> watch(HistoryFilter filter) {
    final query = _db.select(_db.transactions)
      ..orderBy([
        (t) => OrderingTerm.desc(t.timestampMs),
        (t) => OrderingTerm.desc(t.id),
      ]);
    switch (filter) {
      case HistoryFilter.all:
        break;
      case HistoryFilter.received:
        query.where((t) => t.type.equals(TransactionType.received.wireName));
      case HistoryFilter.sent:
        query.where((t) => t.type.equals(TransactionType.sent.wireName));
    }
    return query.watch();
  }

  Stream<TransactionRow?> watchLatest() {
    final query = _db.select(_db.transactions)
      ..orderBy([(t) => OrderingTerm.desc(t.timestampMs)])
      ..limit(1);
    return query.watchSingleOrNull();
  }

  Stream<int> watchCount() {
    final count = _db.transactions.id.count();
    return (_db.selectOnly(_db.transactions)..addColumns([count]))
        .map((row) => row.read(count) ?? 0)
        .watchSingle();
  }

  /// Rows newer than [sinceMs], newest first (used by duplicate detection).
  Future<List<TransactionRow>> recentSince(int sinceMs) =>
      (_db.select(_db.transactions)
            ..where((t) => t.timestampMs.isBiggerOrEqualValue(sinceMs))
            ..orderBy([(t) => OrderingTerm.desc(t.timestampMs)]))
          .get();

  Future<int> insert(TransactionsCompanion row) =>
      _db.into(_db.transactions).insert(row);

  Future<void> delete(int id) =>
      (_db.delete(_db.transactions)..where((t) => t.id.equals(id))).go();

  Future<void> clear() => _db.delete(_db.transactions).go();

  Future<void> applyRetention(int retentionDays, {DateTime? now}) async {
    if (retentionDays <= 0) return;
    final cutoff = (now ?? DateTime.now())
        .subtract(Duration(days: retentionDays))
        .millisecondsSinceEpoch;
    await (_db.delete(_db.transactions)
          ..where((t) => t.timestampMs.isSmallerThanValue(cutoff)))
        .go();
  }

  Future<void> removeStoredText() =>
      _db.update(_db.transactions).write(
          const TransactionsCompanion(rawText: Value(null)));
}

/// An app offered in assets/config/known_apps.json.
class KnownApp {
  const KnownApp(this.packageName, this.label, this.category);

  final String packageName;
  final String label;
  final String category;

  static Future<List<KnownApp>> loadFromAssets() async {
    final json = jsonDecode(
            await rootBundle.loadString('assets/config/known_apps.json'))
        as Map<String, dynamic>;
    return (json['apps'] as List)
        .cast<Map<String, dynamic>>()
        .map((a) => KnownApp(
            a['package'] as String, a['label'] as String, a['category'] as String))
        .toList();
  }
}

class MonitoredAppsRepository {
  MonitoredAppsRepository(this._db);

  final AppDatabase _db;

  Stream<List<MonitoredAppRow>> watch() => (_db.select(_db.monitoredApps)
        ..orderBy([(a) => OrderingTerm.asc(a.label)]))
      .watch();

  Future<void> upsert(String packageName, String label,
          {bool enabled = true, bool builtin = false}) =>
      _db.into(_db.monitoredApps).insertOnConflictUpdate(MonitoredAppRow(
          packageName: packageName,
          label: label,
          enabled: enabled,
          builtin: builtin));

  Future<void> setEnabled(String packageName, bool enabled) =>
      (_db.update(_db.monitoredApps)
            ..where((a) => a.packageName.equals(packageName)))
          .write(MonitoredAppsCompanion(enabled: Value(enabled)));

  Future<void> remove(String packageName) => (_db.delete(_db.monitoredApps)
        ..where((a) => a.packageName.equals(packageName)))
      .go();

  /// Adds the known wallet/bank apps that are installed, without touching
  /// entries the user already configured.
  Future<void> seedDefaults(
      List<KnownApp> known, Set<String> installedPackages) async {
    final existing = (await _db.select(_db.monitoredApps).get())
        .map((r) => r.packageName)
        .toSet();
    await _db.batch((batch) {
      for (final app in known) {
        if (existing.contains(app.packageName)) continue;
        if (!installedPackages.contains(app.packageName)) continue;
        batch.insert(
          _db.monitoredApps,
          MonitoredAppRow(
              packageName: app.packageName,
              label: app.label,
              // Bank SMS are read from the messaging app's notifications.
              enabled: true,
              builtin: true),
          mode: InsertMode.insertOrIgnore,
        );
      }
    });
  }
}
