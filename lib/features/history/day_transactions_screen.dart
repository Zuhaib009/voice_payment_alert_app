import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../data/app_database.dart';
import '../../data/repositories.dart';
import '../../l10n/strings.dart';
import '../common/formatting.dart';
import '../common/totals_view.dart';
import '../common/transaction_tile.dart';
import 'transaction_detail_screen.dart';

/// Shows the calendar, from the oldest stored transaction up to today.
Future<DateTime?> pickTransactionDate(BuildContext context, DateTime initial) async {
  final controller = AppScope.of(context);
  final s = S.of(context);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final oldest = await controller.transactions.oldestDate();
  var first = oldest == null
      ? DateTime(now.year - 1)
      : DateTime(oldest.year, oldest.month, oldest.day);
  if (first.isAfter(initial)) first = initial;
  if (!context.mounted) return null;
  return showDatePicker(
    context: context,
    initialDate: initial.isAfter(today) ? today : initial,
    firstDate: first,
    lastDate: today,
    helpText: s.selectDate,
  );
}

/// Opens the calendar; when a date is chosen, shows that day's transactions.
Future<void> pickDayAndOpen(BuildContext context) async {
  final picked = await pickTransactionDate(context, DateTime.now());
  if (picked == null || !context.mounted) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => DayTransactionsScreen(day: picked)));
}

/// All transactions of one day with that day's totals.
class DayTransactionsScreen extends StatefulWidget {
  const DayTransactionsScreen({super.key, required this.day});

  final DateTime day;

  @override
  State<DayTransactionsScreen> createState() => _DayTransactionsScreenState();
}

class _DayTransactionsScreenState extends State<DayTransactionsScreen> {
  late DateTime _day =
      DateTime(widget.day.year, widget.day.month, widget.day.day);

  bool get _isToday {
    final now = DateTime.now();
    return _day == DateTime(now.year, now.month, now.day);
  }

  void _move(int days) => setState(
      () => _day = DateTime(_day.year, _day.month, _day.day + days));

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final s = S.of(context);
    final range = DateRange.day(_day);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.navHistory),
        actions: [
          IconButton(
            tooltip: s.selectDate,
            icon: const Icon(Icons.calendar_month),
            onPressed: () async {
              final picked = await pickTransactionDate(context, _day);
              if (picked != null) setState(() => _day = picked);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: s.previousDay,
                          icon: const Icon(Icons.chevron_left),
                          onPressed: () => _move(-1),
                        ),
                        Expanded(
                          child: Text(
                            formatDay(_day.millisecondsSinceEpoch, s),
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: s.nextDay,
                          icon: const Icon(Icons.chevron_right),
                          onPressed: _isToday ? null : () => _move(1),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    StreamBuilder<PeriodTotals>(
                      key: ValueKey(range),
                      stream: controller.transactions.watchTotals(range),
                      builder: (context, snap) =>
                          TotalsView(totals: snap.data ?? PeriodTotals.zero),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<TransactionRow>>(
              key: ValueKey(range),
              stream: controller.transactions.watchRange(range),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final rows = snap.data!;
                if (rows.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(s.noTransactionsOnDay,
                          textAlign: TextAlign.center),
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: rows.length,
                  itemBuilder: (context, i) => TransactionTile(
                    row: rows[i],
                    onTap: () => openTransactionDetail(context, rows[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
