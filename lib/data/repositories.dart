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

  // INSERT OR REPLACE, not insertOnConflictUpdate: the upsert syntax
  // (ON CONFLICT DO UPDATE) needs SQLite 3.24, and Android 10 and older ship
  // 3.22, where it is a syntax error.
  Future<void> set(String key, Object value) => _db.into(_db.appSettingsTable).insert(
      SettingRow(key: key, value: value.toString()),
      mode: InsertMode.insertOrReplace);
}

enum HistoryFilter { all, received, sent }

/// Received and sent totals (in paisa) for a period.
class PeriodTotals {
  const PeriodTotals({
    this.receivedMinor = 0,
    this.sentMinor = 0,
    this.receivedCount = 0,
    this.sentCount = 0,
  });

  final int receivedMinor;
  final int sentMinor;
  final int receivedCount;
  final int sentCount;

  /// Received minus sent.
  int get netMinor => receivedMinor - sentMinor;
  int get count => receivedCount + sentCount;

  static const zero = PeriodTotals();
}

/// A half-open time range [start, end) in local time.
class DateRange {
  const DateRange(this.start, this.end);

  final DateTime start;
  final DateTime end;

  factory DateRange.day(DateTime d) {
    final start = DateTime(d.year, d.month, d.day);
    return DateRange(start, DateTime(d.year, d.month, d.day + 1));
  }

  /// From the start of [first] to the end of [last] (whole days).
  factory DateRange.days(DateTime first, DateTime last) => DateRange(
      DateTime(first.year, first.month, first.day),
      DateTime(last.year, last.month, last.day + 1));

  factory DateRange.month(DateTime d) =>
      DateRange(DateTime(d.year, d.month), DateTime(d.year, d.month + 1));

  factory DateRange.year(DateTime d) =>
      DateRange(DateTime(d.year), DateTime(d.year + 1));

  /// The last day included (the range ends at the start of the next day).
  DateTime get lastDay => DateTime(end.year, end.month, end.day - 1);

  bool get isSingleDay => DateRange.day(start) == this;

  int get startMs => start.millisecondsSinceEpoch;
  int get endMs => end.millisecondsSinceEpoch;

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

class TransactionsRepository {
  TransactionsRepository(this._db);

  final AppDatabase _db;

  /// Transactions matching [filter], newest first; only those in [range]
  /// when given.
  Stream<List<TransactionRow>> watch(HistoryFilter filter, {DateRange? range}) {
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
    if (range != null) {
      query.where((t) =>
          t.timestampMs.isBiggerOrEqualValue(range.startMs) &
          t.timestampMs.isSmallerThanValue(range.endMs));
    }
    return query.watch();
  }

  /// Transactions in [range], newest first.
  Stream<List<TransactionRow>> watchRange(DateRange range) =>
      (_db.select(_db.transactions)
            ..where((t) =>
                t.timestampMs.isBiggerOrEqualValue(range.startMs) &
                t.timestampMs.isSmallerThanValue(range.endMs))
            ..orderBy([
              (t) => OrderingTerm.desc(t.timestampMs),
              (t) => OrderingTerm.desc(t.id),
            ]))
          .watch();

  /// Received and sent totals in [range] (all dates when null), updated as
  /// rows change.
  Stream<PeriodTotals> watchTotals(DateRange? range) {
    final t = _db.transactions;
    final sum = t.amountMinor.sum();
    final count = t.id.count();
    final query = _db.selectOnly(t)
      ..addColumns([t.type, sum, count])
      ..groupBy([t.type]);
    if (range != null) {
      query.where(t.timestampMs.isBiggerOrEqualValue(range.startMs) &
          t.timestampMs.isSmallerThanValue(range.endMs));
    }
    return query.watch().map((rows) {
      var received = 0, sent = 0, receivedCount = 0, sentCount = 0;
      for (final row in rows) {
        final type = row.read(t.type);
        if (type == TransactionType.received.wireName) {
          received = row.read(sum) ?? 0;
          receivedCount = row.read(count) ?? 0;
        } else if (type == TransactionType.sent.wireName) {
          sent = row.read(sum) ?? 0;
          sentCount = row.read(count) ?? 0;
        }
      }
      return PeriodTotals(
        receivedMinor: received,
        sentMinor: sent,
        receivedCount: receivedCount,
        sentCount: sentCount,
      );
    });
  }

  /// Time of the oldest stored transaction, or null when there are none.
  Future<DateTime?> oldestDate() async {
    final t = _db.transactions;
    final min = t.timestampMs.min();
    final row = await (_db.selectOnly(t)..addColumns([min])).getSingle();
    final ms = row.read(min);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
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
      _db.into(_db.monitoredApps).insert(
          MonitoredAppRow(
          packageName: packageName,
          label: label,
          enabled: enabled,
          builtin: builtin),
          mode: InsertMode.insertOrReplace); // see SettingsRepository.set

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
