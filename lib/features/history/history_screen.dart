import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../data/app_database.dart';
import '../../data/repositories.dart';
import '../common/formatting.dart';
import '../common/transaction_tile.dart';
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
            tooltip: s.clearHistory,
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: _clearAll,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<HistoryFilter>(
                segments: [
                  ButtonSegment(value: HistoryFilter.all, label: Text(s.filterAll)),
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
          ),
          Expanded(
            child: StreamBuilder<List<TransactionRow>>(
              stream: controller.transactions.watch(_filter),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final rows = snap.data!;
                if (rows.isEmpty) {
                  return const _EmptyHistory();
                }
                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: rows.length,
                  itemBuilder: (context, i) {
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
          ),
        ],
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
        padding: const EdgeInsets.all(32),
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
