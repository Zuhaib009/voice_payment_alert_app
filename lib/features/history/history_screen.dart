import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../data/app_database.dart';
import '../../data/repositories.dart';
import '../common/formatting.dart';
import '../common/totals_view.dart';
import '../common/transaction_tile.dart';
import 'day_transactions_screen.dart';
import 'transaction_detail_screen.dart';
import '../../l10n/strings.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  HistoryFilter _filter = HistoryFilter.all;

  Future<void> _clearAll() async {
    final controller = AppScope.of(context);
    final s = S.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.delete_sweep),
        title: Text(s.clearHistoryQuestion),
        content: Text(s.clearHistoryBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(s.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(s.clear)),
        ],
      ),
    );
    if (confirmed == true) await controller.transactions.clear();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final s = S.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.navHistory),
        actions: [
          IconButton(
            tooltip: s.selectDate,
            icon: const Icon(Icons.calendar_month),
            onPressed: () => pickDayAndOpen(context),
          ),
          IconButton(
            tooltip: s.clearHistory,
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: _clearAll,
          ),
        ],
      ),
      body: StreamBuilder<List<TransactionRow>>(
        stream: controller.transactions.watch(_filter),
        builder: (context, snap) {
          final rows = snap.data ?? const <TransactionRow>[];
          final header = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SummaryCard(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(s.allTransactions,
                    style: Theme.of(context).textTheme.titleSmall),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: SegmentedButton<HistoryFilter>(
                  segments: [
                    ButtonSegment(
                        value: HistoryFilter.all, label: Text(s.filterAll)),
                    ButtonSegment(
                        value: HistoryFilter.received,
                        label: Text(s.received),
                        icon: const Icon(Icons.south_west)),
                    ButtonSegment(
                        value: HistoryFilter.sent,
                        label: Text(s.sent),
                        icon: const Icon(Icons.north_east)),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (s) => setState(() => _filter = s.first),
                ),
              ),
            ],
          );
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 24),
            itemCount: 1 + (rows.isEmpty ? 1 : rows.length),
            itemBuilder: (context, index) {
              if (index == 0) return header;
              if (!snap.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (rows.isEmpty) return const _EmptyHistory();
              final i = index - 1;
              final row = rows[i];
              final day = formatDay(row.timestampMs, s);
              final showHeader =
                  i == 0 || formatDay(rows[i - 1].timestampMs, s) != day;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showHeader)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Text(day,
                          style: Theme.of(context).textTheme.labelLarge),
                    ),
                  Dismissible(
                    key: ValueKey(row.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      color: Theme.of(context).colorScheme.errorContainer,
                      child: const Icon(Icons.delete),
                    ),
                    onDismissed: (_) {
                      controller.transactions.delete(row.id);
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(s.transactionDeleted)));
                    },
                    child: TransactionTile(
                      row: row,
                      onTap: () => openTransactionDetail(context, row),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

enum _Period { today, month, year }

/// Received and sent totals for today, this month or this year, plus a
/// button that opens the calendar.
class _SummaryCard extends StatefulWidget {
  const _SummaryCard();

  @override
  State<_SummaryCard> createState() => _SummaryCardState();
}

class _SummaryCardState extends State<_SummaryCard> {
  _Period _period = _Period.today;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final s = S.of(context);
    final now = DateTime.now();
    final range = switch (_period) {
      _Period.today => DateRange.day(now),
      _Period.month => DateRange.month(now),
      _Period.year => DateRange.year(now),
    };
    final label = switch (_period) {
      _Period.today => formatDay(now.millisecondsSinceEpoch, s),
      _Period.month => formatMonth(now, s.locale),
      _Period.year => '${now.year}',
    };
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(s.summary,
                      style: Theme.of(context).textTheme.titleSmall),
                ),
                Text(label, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 8),
            SegmentedButton<_Period>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: _Period.today, label: Text(s.today)),
                ButtonSegment(value: _Period.month, label: Text(s.thisMonth)),
                ButtonSegment(value: _Period.year, label: Text(s.thisYear)),
              ],
              selected: {_period},
              onSelectionChanged: (p) => setState(() => _period = p.first),
            ),
            const SizedBox(height: 12),
            StreamBuilder<PeriodTotals>(
              key: ValueKey(range),
              stream: controller.transactions.watchTotals(range),
              builder: (context, snap) =>
                  TotalsView(totals: snap.data ?? PeriodTotals.zero),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_month),
              label: Text(s.selectDate),
              onPressed: () => pickDayAndOpen(context),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.receipt_long_outlined,
                size: 64, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(S.of(context).noTransactions, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
