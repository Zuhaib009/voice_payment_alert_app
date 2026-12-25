import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../data/repositories.dart';
import '../../l10n/strings.dart';
import 'formatting.dart';

/// Received and sent side by side, with the net amount underneath.
class TotalsView extends StatelessWidget {
  const TotalsView({super.key, required this.totals, this.showNet = true});

  final PeriodTotals totals;
  final bool showNet;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final s = S.of(context);
    final net = totals.netMinor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _Amount(
                icon: Icons.south_west,
                label: s.received,
                amountMinor: totals.receivedMinor,
                count: totals.receivedCount,
                color: scheme.received,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _Amount(
                icon: Icons.north_east,
                label: s.sent,
                amountMinor: totals.sentMinor,
                count: totals.sentCount,
                color: scheme.sent,
              ),
            ),
          ],
        ),
        if (showNet) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: Text(s.net, style: text.bodyMedium)),
              Text(
                '${net < 0 ? '−' : ''}${formatMoney(net.abs())}',
                style: text.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: net < 0 ? scheme.sent : null,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({
    required this.icon,
    required this.label,
    required this.amountMinor,
    required this.count,
    required this.color,
  });

  final IconData icon;
  final String label;
  final int amountMinor;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(label,
                    style: text.labelLarge?.copyWith(color: color),
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              formatMoney(amountMinor),
              style: text.titleLarge
                  ?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
          Text(S.of(context).transactionsCount(count), style: text.bodySmall),
        ],
      ),
    );
  }
}
