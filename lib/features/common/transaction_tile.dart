import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/app_database.dart';
import 'formatting.dart';
import '../../l10n/strings.dart';

class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.row, this.onTap, this.showDate = false});

  final TransactionRow row;
  final VoidCallback? onTap;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = S.of(context);
    final color = row.isReceived ? scheme.received : scheme.sent;
    final sign = row.isReceived ? '+' : '−';
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.14),
        foregroundColor: color,
        child: Icon(row.isReceived ? Icons.south_west : Icons.north_east),
      ),
      title: Text(
        row.counterparty == null
            ? (row.isReceived ? s.moneyReceived : s.moneySent)
            : (row.isReceived ? s.fromName(row.counterparty!) : s.toName(row.counterparty!)),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${row.sourceLabel} · ${showDate ? formatDateTime(row.timestampMs, s.locale) : formatTime(row.timestampMs, s.locale)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Text(
        '$sign ${formatMoney(row.amountMinor, currency: row.currency)}',
        style: Theme.of(context)
            .textTheme
            .titleSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
