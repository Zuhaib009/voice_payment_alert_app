import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../data/repositories.dart';
import '../../l10n/strings.dart';
import '../common/formatting.dart';

/// The quick choices, in display order. A null range means all dates.
List<(String, DateRange?)> datePresets(S s, DateTime now) => [
      (s.today, DateRange.day(now)),
      (s.yesterday, DateRange.day(DateTime(now.year, now.month, now.day - 1))),
      (s.last7Days,
          DateRange.days(DateTime(now.year, now.month, now.day - 6), now)),
      (s.thisMonth, DateRange.month(now)),
      (s.thisYear, DateRange.year(now)),
      (s.allDates, null),
    ];

/// Name of a quick choice ("Today", "This month", …) when [range] is one,
/// otherwise null.
String? presetName(DateRange? range, S s) {
  for (final (label, r) in datePresets(s, DateTime.now())) {
    if (r == range) return label;
  }
  return null;
}

/// What the user picked in [showDateRangeSheet].
class DateSelection {
  const DateSelection(this.range);

  /// Null means all dates.
  final DateRange? range;
}

/// Quick choices (today, yesterday, last 7 days, this month, this year,
/// all dates) plus a single-day calendar and a range calendar.
/// Returns null when the sheet is dismissed without a choice.
Future<DateSelection?> showDateRangeSheet(
    BuildContext context, DateRange? current) {
  return showModalBottomSheet<DateSelection>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetContext) => _DateRangeSheet(current: current),
  );
}

class _DateRangeSheet extends StatelessWidget {
  const _DateRangeSheet({required this.current});

  final DateRange? current;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final now = DateTime.now();
    final presets = datePresets(s, now);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(s.selectDates,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            for (final (label, range) in presets)
              ListTile(
                leading: Icon(range == current
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked),
                title: Text(label),
                subtitle: range == null || formatRange(range, s) == label
                    ? null
                    : Text(formatRange(range, s)),
                onTap: () => Navigator.pop(context, DateSelection(range)),
              ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.today),
              title: Text(s.oneDay),
              onTap: () async {
                final day = await _pickDay(context, current?.start ?? now);
                if (day != null && context.mounted) {
                  Navigator.pop(context, DateSelection(DateRange.day(day)));
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.date_range),
              title: Text(s.dateRange),
              onTap: () async {
                final range = await _pickRange(context, current);
                if (range != null && context.mounted) {
                  Navigator.pop(context, DateSelection(range));
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// First and last selectable day: the oldest stored transaction (or a year
/// ago) up to today.
Future<(DateTime, DateTime)> _bounds(BuildContext context, DateTime from) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final oldest = await AppScope.of(context).transactions.oldestDate();
  var first = oldest == null
      ? DateTime(now.year - 1, now.month, now.day)
      : DateTime(oldest.year, oldest.month, oldest.day);
  if (first.isAfter(from)) first = DateTime(from.year, from.month, from.day);
  return (first, today);
}

Future<DateTime?> _pickDay(BuildContext context, DateTime initial) async {
  final s = S.of(context);
  final (first, last) = await _bounds(context, initial);
  if (!context.mounted) return null;
  return showDatePicker(
    context: context,
    initialDate: initial.isAfter(last) ? last : initial,
    firstDate: first,
    lastDate: last,
    helpText: s.oneDay,
  );
}

Future<DateRange?> _pickRange(BuildContext context, DateRange? current) async {
  final s = S.of(context);
  final now = DateTime.now();
  final (first, last) = await _bounds(context, current?.start ?? now);
  if (!context.mounted) return null;
  DateTimeRange? initial;
  if (current != null) {
    final end = current.lastDay.isAfter(last) ? last : current.lastDay;
    if (!end.isBefore(current.start)) {
      initial = DateTimeRange(start: current.start, end: end);
    }
  }
  final picked = await showDateRangePicker(
    context: context,
    initialDateRange: initial,
    firstDate: first,
    lastDate: last,
    helpText: s.dateRangeHint,
  );
  return picked == null ? null : DateRange.days(picked.start, picked.end);
}
