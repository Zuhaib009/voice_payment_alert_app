import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../../data/app_database.dart';
import '../../data/repositories.dart';
import '../../l10n/strings.dart';
import '../../parsing/amount_utils.dart';
import '../../parsing/transaction_type.dart';

String formatMoney(int amountMinor, {String currency = 'PKR'}) =>
    '$currency ${formatAmountMinor(amountMinor)}';

bool _symbolsLoaded = false;

/// Date format for [locale] ('en' or 'ur'). Urdu month and day names;
/// digits stay 0-9 as on Pakistani bank messages.
DateFormat _format(String pattern, String locale) {
  if (locale != 'en' && !_symbolsLoaded) {
    initializeDateFormatting(); // Synchronous: bundled data.
    _symbolsLoaded = true;
  }
  return DateFormat(pattern, locale);
}

String formatDateTime(int ms, [String locale = 'en']) =>
    _format('d MMM yyyy, h:mm a', locale).format(DateTime.fromMillisecondsSinceEpoch(ms));

String formatTime(int ms, [String locale = 'en']) =>
    _format('h:mm a', locale).format(DateTime.fromMillisecondsSinceEpoch(ms));

/// "December 2026" style month name.
String formatMonth(DateTime d, [String locale = 'en']) =>
    _format('MMMM yyyy', locale).format(d);

/// "Today", "3 – 9 Dec 2026", "28 Nov – 5 Dec 2026" or
/// "28 Dec 2025 – 3 Jan 2026" for a range of whole days.
String formatRange(DateRange range, [S s = S.english]) {
  final a = range.start;
  final b = range.lastDay;
  if (range.isSingleDay) return formatDay(a.millisecondsSinceEpoch, s);
  final l = s.locale;
  if (a.year == b.year && a.month == b.month) {
    return '${a.day} – ${_format('d MMM yyyy', l).format(b)}';
  }
  if (a.year == b.year) {
    return '${_format('d MMM', l).format(a)} – ${_format('d MMM yyyy', l).format(b)}';
  }
  return '${_format('d MMM yyyy', l).format(a)} – ${_format('d MMM yyyy', l).format(b)}';
}

String formatDay(int ms, [S s = S.english]) {
  final date = DateTime.fromMillisecondsSinceEpoch(ms);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return s.today;
  if (diff == 1) return s.yesterday;
  return _format('EEEE, d MMM yyyy', s.locale).format(date);
}

extension TransactionRowX on TransactionRow {
  TransactionType get txType =>
      TransactionType.fromWire(type) ?? TransactionType.received;
  bool get isReceived => txType == TransactionType.received;
}
