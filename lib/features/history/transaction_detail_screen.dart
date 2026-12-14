import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/theme.dart';
import '../../data/app_database.dart';
import '../common/formatting.dart';
import '../../l10n/strings.dart';

/// Opens the details of [row]. Closing them is a natural break, so a
/// full-screen ad may follow (subject to the ad rules).
Future<void> openTransactionDetail(BuildContext context, TransactionRow row) async {
  final ads = AppScope.of(context).ads;
  await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => TransactionDetailScreen(row: row)));
  await ads.maybeShowInterstitial();
}

class TransactionDetailScreen extends StatelessWidget {
  const TransactionDetailScreen({super.key, required this.row});

  final TransactionRow row;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    final color = row.isReceived ? scheme.received : scheme.sent;
    final channel = switch (row.channel) {
      'sms' => s.sms,
      'notification' => s.channelNotification,
      _ => s.channelManual,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(s.transaction),
        actions: [
          IconButton(
            tooltip: s.delete,
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              await controller.transactions.delete(row.id);
              if (context.mounted) Navigator.pop(context);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(row.isReceived ? Icons.south_west : Icons.north_east,
                      color: color, size: 36),
                  const SizedBox(height: 8),
                  Text(row.isReceived ? s.received : s.sent,
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(formatMoney(row.amountMinor, currency: row.currency),
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: color, fontWeight: FontWeight.w700)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                _Field(row.isReceived ? s.sender : s.recipient,
                    row.counterparty ?? s.unknown),
                _Field(s.dateAndTime, formatDateTime(row.timestampMs, s.locale)),
                _Field(s.source, row.sourceLabel),
                _Field(s.detectedVia, channel),
                _Field(s.announced, row.announced ? s.yes : s.no),
                _Field(s.matchedRule, row.ruleId),
              ],
            ),
          ),
          if (row.rawText != null) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.originalMessage,
                        style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 8),
                    SelectableText(row.rawText!),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            icon: const Icon(Icons.volume_up),
            label: Text(s.announceAgain),
            onPressed: () => controller.announce(
              type: row.txType,
              amountMinor: row.amountMinor,
              counterparty: row.counterparty,
            ),
          ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => ListTile(
        title: Text(label, style: Theme.of(context).textTheme.bodySmall),
        subtitle: Text(value, style: Theme.of(context).textTheme.bodyLarge),
      );
}
