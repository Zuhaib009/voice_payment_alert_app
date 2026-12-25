import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_reader/data/app_database.dart';
import 'package:money_reader/data/repositories.dart';

/// Records every SQL statement the app sends.
class _Recorder extends QueryInterceptor {
  final statements = <String>[];

  @override
  Future<int> runInsert(QueryExecutor executor, String statement, List<Object?> args) {
    statements.add(statement);
    return super.runInsert(executor, statement, args);
  }

  @override
  Future<int> runUpdate(QueryExecutor executor, String statement, List<Object?> args) {
    statements.add(statement);
    return super.runUpdate(executor, statement, args);
  }

  @override
  Future<List<Map<String, Object?>>> runSelect(
      QueryExecutor executor, String statement, List<Object?> args) {
    statements.add(statement);
    return super.runSelect(executor, statement, args);
  }
}

// Android 9 and 10 ship SQLite 3.22. Syntax added later is a syntax error
// there (the language screen could not save its choice and stayed open).
// UPSERT (ON CONFLICT DO UPDATE) needs 3.24, RETURNING 3.35.
void main() {
  test('settings and monitored apps use SQL that SQLite 3.22 understands',
      () async {
    final recorder = _Recorder();
    final db = AppDatabase(NativeDatabase.memory().interceptWith(recorder));
    final settings = SettingsRepository(db);
    final apps = MonitoredAppsRepository(db);

    await settings.set('app_language', 'ur');
    await settings.set('app_language', 'en'); // overwrite
    await apps.upsert('pk.example', 'Example');
    await apps.upsert('pk.example', 'Example 2', enabled: false);

    expect((await settings.load()).appLanguage, 'en');
    final rows = await db.select(db.monitoredApps).get();
    expect(rows.single.label, 'Example 2');
    expect(rows.single.enabled, isFalse);

    for (final sql in recorder.statements) {
      final upper = sql.toUpperCase();
      expect(upper, isNot(contains('ON CONFLICT')), reason: sql);
      expect(upper, isNot(contains('RETURNING')), reason: sql);
    }
    await db.close();
  });
}
