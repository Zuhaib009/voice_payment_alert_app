import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_reader/data/app_database.dart';
import 'package:money_reader/data/repositories.dart';

void main() {
  late AppDatabase db;
  late TransactionsRepository repo;

  Future<void> add(String type, int amountMinor, DateTime at) =>
      db.into(db.transactions).insert(TransactionsCompanion.insert(
            amountMinor: amountMinor,
            type: type,
            sourcePackage: 'manual',
            sourceLabel: 'Manual',
            channel: 'manual',
            timestampMs: at.millisecondsSinceEpoch,
            rawHash: '$type$amountMinor${at.millisecondsSinceEpoch}',
            ruleId: 'r',
          ));

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repo = TransactionsRepository(db);
    final day = DateTime(2026, 12, 15);
    await add('received', 500000, day.add(const Duration(hours: 9)));
    await add('received', 120050, day.add(const Duration(hours: 23, minutes: 59)));
    await add('sent', 30000, day.add(const Duration(hours: 12)));
    await add('received', 100000, DateTime(2026, 12, 14, 22)); // day before
    await add('sent', 70000, DateTime(2026, 11, 30, 10)); // last month
    await add('received', 900000, DateTime(2025, 12, 15)); // last year
  });

  tearDown(() => db.close());

  test('day totals include only that local day', () async {
    final t = await repo.watchTotals(DateRange.day(DateTime(2026, 12, 15, 17))).first;
    expect(t.receivedMinor, 620050);
    expect(t.receivedCount, 2);
    expect(t.sentMinor, 30000);
    expect(t.sentCount, 1);
    expect(t.netMinor, 590050);
    expect(t.count, 3);
  });

  test('month and year totals', () async {
    final month = await repo.watchTotals(DateRange.month(DateTime(2026, 12, 3))).first;
    expect(month.receivedMinor, 720050);
    expect(month.sentMinor, 30000);
    final year = await repo.watchTotals(DateRange.year(DateTime(2026, 6))).first;
    expect(year.receivedMinor, 720050);
    expect(year.sentMinor, 100000);
    expect(year.count, 5);
  });

  test('an empty period is zero', () async {
    final t = await repo.watchTotals(DateRange.day(DateTime(2026, 1, 1))).first;
    expect(t.receivedMinor, 0);
    expect(t.sentMinor, 0);
    expect(t.count, 0);
  });

  test('watchRange lists that day newest first; oldestDate', () async {
    final rows = await repo.watchRange(DateRange.day(DateTime(2026, 12, 15))).first;
    expect(rows.map((r) => r.amountMinor), [120050, 30000, 500000]);
    expect(await repo.oldestDate(), DateTime(2025, 12, 15));
  });

  test('ranges cross month and year ends correctly', () {
    expect(DateRange.day(DateTime(2026, 12, 31)).end, DateTime(2027, 1, 1));
    expect(DateRange.month(DateTime(2026, 12, 9)).end, DateTime(2027, 1, 1));
    expect(DateRange.year(DateTime(2026, 3)).start, DateTime(2026));
  });

  test('a multi-day range and all dates', () async {
    final range = DateRange.days(DateTime(2026, 12, 14), DateTime(2026, 12, 15));
    final t = await repo.watchTotals(range).first;
    expect(t.receivedMinor, 720050);
    expect(t.count, 4);
    final rows = await repo.watch(HistoryFilter.received, range: range).first;
    expect(rows.length, 3);
    final all = await repo.watchTotals(null).first;
    expect(all.count, 6);
    expect(range.lastDay, DateTime(2026, 12, 15));
    expect(range.isSingleDay, isFalse);
    expect(DateRange.days(DateTime(2026, 12, 15), DateTime(2026, 12, 15)).isSingleDay,
        isTrue);
  });
}
