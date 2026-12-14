import 'package:material_ui/material_ui.dart';

enum StatusLevel { ok, warning, error, neutral }

/// One row of the dashboard's status list.
class StatusTile extends StatelessWidget {
  const StatusTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.level,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final StatusLevel level;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (color, badge) = switch (level) {
      StatusLevel.ok => (const Color(0xFF2E9D63), Icons.check_circle),
      StatusLevel.warning => (const Color(0xFFE09B12), Icons.error),
      StatusLevel.error => (scheme.error, Icons.cancel),
      StatusLevel.neutral => (scheme.outline, Icons.remove_circle_outline),
    };
    return ListTile(
      leading: Icon(icon, color: scheme.onSurfaceVariant),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: actionLabel != null && onAction != null
          ? TextButton(onPressed: onAction, child: Text(actionLabel!))
          : Icon(badge, color: color, semanticLabel: level.name),
    );
  }
}
