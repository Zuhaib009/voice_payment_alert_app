import 'package:material_ui/material_ui.dart';

import '../../app/app_controller.dart';
import '../../app/app_scope.dart';
import '../../data/app_database.dart';
import '../../data/repositories.dart';
import '../common/formatting.dart';
import '../common/totals_view.dart';
import '../common/transaction_tile.dart';
import 'date_range_sheet.dart';
import 'transaction_detail_screen.dart';
import '../../l10n/strings.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  HistoryFilter _filter = HistoryFilter.all;

  /// Selected dates; null shows all dates.
  DateRange? _range;

  // Queries are opened once per filter/date choice, not on every rebuild.
  Stream<List<TransactionRow>>? _rows;
  Stream<PeriodTotals>? _totals;
  (HistoryFilter, DateRange?)? _rowsKey;
  DateRange? _totalsKey;
  bool _totalsOpened = false;

  ValueNotifier<OpenHistoryRequest?>? _openHistory;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final notifier = AppScope.of(context).openHistory;
    if (!identical(notifier, _openHistory)) {
      _openHistory?.removeListener(_onOpenHistory);
      _openHistory = notifier..addListener(_onOpenHistory);
    }
  }

  @override
  void dispose() {
    _openHistory?.removeListener(_onOpenHistory);
    super.dispose();
  }

  /// A tapped daily summary: show that day.
  void _onOpenHistory() {
    final request = _openHistory?.value;
    if (request == null || !mounted) return;
    setState(() {
      _range = DateRange.day(request.day);
      _filter = HistoryFilter.all;
    });
  }

  Stream<List<TransactionRow>> _rowsStream() {
    final key = (_filter, _range);
    if (_rows == null || _rowsKey != key) {
      _rowsKey = key;
      _rows = AppScope.of(context).transactions.watch(_filter, range: _range);
    }
    return _rows!;
  }

  Stream<PeriodTotals> _totalsStream() {
    if (!_totalsOpened || _totalsKey != _range) {
      _totalsOpened = true;
      _totalsKey = _range;
      _totals = AppScope.of(context).transactions.watchTotals(_range);
    }
    return _totals!;
  }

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

  Future<void> _chooseDates() async {
    final picked = await showDateRangeSheet(context, _range);
    if (picked != null && mounted) setState(() => _range = picked.range);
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
            tooltip: s.selectDates,
            icon: const Icon(Icons.calendar_month),
            onPressed: _chooseDates,
          ),
          IconButton(
            tooltip: s.clearHistory,
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: _clearAll,
          ),
        ],
      ),
      body: StreamBuilder<List<TransactionRow>>(
        stream: _rowsStream(),
        builder: (context, snap) {
          final rows = snap.data ?? const <TransactionRow>[];
          final header = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SummaryCard(
                range: _range,
                totals: _totalsStream(),
                onChoose: _chooseDates,
                onShowAll: () => setState(() => _range = null),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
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
              if (rows.isEmpty) {
                return _EmptyHistory(
                    message:
                        _range == null ? s.noTransactions : s.noTransactionsInRange);
              }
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

/// Totals for the selected dates. Tapping the title changes the dates.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.range,
    required this.totals,
    required this.onChoose,
    required this.onShowAll,
  });

  final DateRange? range;
  final Stream<PeriodTotals> totals;
  final VoidCallback onChoose;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final text = Theme.of(context).textTheme;
    final preset = presetName(range, s);
    final title = preset ?? formatRange(range!, s);
    final dates = range == null || preset == null ? null : formatRange(range!, s);
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              onTap: onChoose,
              leading: const Icon(Icons.calendar_month),
              title: Text(title,
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              subtitle: dates == null || dates == title ? null : Text(dates),
              trailing: range == null
                  ? const Icon(Icons.arrow_drop_down)
                  : IconButton(
                      tooltip: s.showAllDates,
                      icon: const Icon(Icons.close),
                      onPressed: onShowAll,
                    ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: StreamBuilder<PeriodTotals>(
                stream: totals,
                builder: (context, snap) =>
                    TotalsView(totals: snap.data ?? PeriodTotals.zero),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({required this.message});

  final String message;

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
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
