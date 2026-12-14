import 'dart:io';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_reader/data/app_database.dart';
import 'package:sqlite3/sqlite3.dart';

List<String> nativeStatements() => File('assets/config/schema.sql')
    .readAsStringSync()
    .split('\n')
    .where((l) => !l.trimLeft().startsWith('--'))
    .join('\n')
    .split(RegExp(r';\s*$', multiLine: true))
    .map((s) => s.trim())
    .where((s) => s.isNotEmpty)
    .toList();

Future<Map<String, List<String>>> describe(AppDatabase db) async {
  final result = <String, List<String>>{};
  for (final table in ['transactions', 'app_settings', 'monitored_apps']) {
    final rows = await db.customSelect('PRAGMA table_info("$table")').get();
    result[table] = [
      for (final r in rows)
        '${r.read<String>('name')} ${r.read<String>('type')} '
            'notnull=${r.read<int>('notnull')} pk=${r.read<int>('pk')} '
            'default=${r.readNullable<String>('dflt_value')}',
    ];
  }
  return result;
}

void main() {
  test('native schema.sql matches the Drift schema', () async {
    final driftOnly = AppDatabase(NativeDatabase.memory());
    final expected = await describe(driftOnly);
    await driftOnly.close();

    // Simulate the native pipeline creating the database first.
    final nativeFirst = AppDatabase(NativeDatabase.memory(setup: (Database raw) {
      for (final statement in nativeStatements()) {
        raw.execute(statement);
      }
    }));
    expect(await describe(nativeFirst), expected);

    // Drift can read and write rows in the natively created tables.
    await nativeFirst.into(nativeFirst.transactions).insert(
          TransactionsCompanion.insert(
            amountMinor: 500000,
            type: 'received',
            sourcePackage: 'sms',
            sourceLabel: 'SMS',
            channel: 'sms',
            timestampMs: 1,
            rawHash: 'h',
            ruleId: 'r',
            counterparty: const Value('Ahmed Khan'),
          ),
        );
    final row = await nativeFirst.select(nativeFirst.transactions).getSingle();
    expect(row.counterparty, 'Ahmed Khan');
    expect(row.announced, isFalse);
    expect(row.currency, 'PKR');
    await nativeFirst.close();
  });
}
