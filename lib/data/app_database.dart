import 'dart:io' show Platform;

import 'package:drift/drift.dart';
import 'package:drift_sqflite/drift_sqflite.dart';

import 'db_schema.dart';

part 'app_database.g.dart';

// Table names are literals because drift_dev reads them statically; they must
// equal the constants in DbSchema.

/// Detected transactions. Column names are mirrored in TransactionRepository.kt.
@DataClassName('TransactionRow')
class Transactions extends Table {
  @override
  String get tableName => 'transactions';

  IntColumn get id => integer().autoIncrement()();

  /// Sender (received) or recipient (sent); null when the message names nobody.
  TextColumn get counterparty => text().nullable()();

  /// Amount in paisa, so no floating point is involved.
  IntColumn get amountMinor => integer()();
  TextColumn get currency => text().withDefault(const Constant('PKR'))();

  /// `received` or `sent`.
  TextColumn get type => text()();

  /// Android package name, `sms` or `manual`.
  TextColumn get sourcePackage => text()();
  TextColumn get sourceLabel => text()();

  /// `sms`, `notification` or `manual`.
  TextColumn get channel => text()();

  /// Epoch milliseconds when the message was received.
  IntColumn get timestampMs => integer()();

  /// Original text; null when the user disabled storing message text.
  TextColumn get rawText => text().nullable()();

  /// SHA-256 of the normalised text, used for duplicate detection.
  TextColumn get rawHash => text()();
  TextColumn get ruleId => text()();
  BoolColumn get announced => boolean().withDefault(const Constant(false))();
}

/// Key/value settings read by both Flutter and the native pipeline.
@DataClassName('SettingRow')
class AppSettingsTable extends Table {
  @override
  String get tableName => 'app_settings';

  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Applications whose notifications are monitored.
@DataClassName('MonitoredAppRow')
class MonitoredApps extends Table {
  @override
  String get tableName => 'monitored_apps';

  TextColumn get packageName => text()();
  TextColumn get label => text()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  /// Came from assets/config/known_apps.json rather than being added manually.
  BoolColumn get builtin => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {packageName};
}

@DriftDatabase(tables: [Transactions, AppSettingsTable, MonitoredApps])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ??
            SqfliteQueryExecutor.inDatabaseFolder(path: DbSchema.fileName));

  @override
  int get schemaVersion => DbSchema.version;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        // createAll uses CREATE TABLE IF NOT EXISTS, so it is safe when the
        // native side created the tables first.
        onCreate: (m) async {
          await m.createAll();
          await customStatement(
              'CREATE INDEX IF NOT EXISTS "idx_transactions_timestamp" '
              'ON "transactions" ("timestamp_ms")');
        },
        beforeOpen: (details) async {
          // On Android the file is already opened in WAL mode (sqflite's
          // wal_enabled flag in AndroidManifest.xml, and the native pipeline's
          // own connection). Changing the journal mode there needs an
          // exclusive lock, which fails while the background service has the
          // file open, so it is only done on other platforms.
          if (executor.dialect == SqlDialect.sqlite && !Platform.isAndroid) {
            try {
              await customSelect('PRAGMA journal_mode=WAL').get();
            } catch (_) {
              // Only a performance setting: never block startup on it.
            }
          }
        },
      );

  /// Called when the native pipeline inserted rows so Drift streams refresh.
  void notifyExternalChange() {
    markTablesUpdated([transactions, appSettingsTable, monitoredApps]);
  }
}
