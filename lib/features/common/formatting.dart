import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../../data/app_database.dart';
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
