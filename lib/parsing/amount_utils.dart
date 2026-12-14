/// Converts an amount string such as `1,50,000.5` into minor units (paisa).
///
/// Uses integer arithmetic only, so no floating point rounding can occur.
/// Returns null for anything that is not a plain positive decimal number.
int? parseAmountMinor(String? raw) {
  if (raw == null) return null;
  final cleaned = raw.replaceAll(',', '').trim();
  final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(cleaned);
  if (match == null) return null;
  final whole = int.tryParse(match.group(1)!);
  if (whole == null) return null;
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  return whole * 100 + int.parse(fraction);
}

/// `500000` -> `5,000`, `9950` -> `99.50`.
String formatAmountMinor(int amountMinor) {
  final whole = amountMinor ~/ 100;
  final paisa = amountMinor % 100;
  final digits = whole.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(',');
    buffer.write(digits[i]);
  }
  if (paisa != 0) buffer.write('.${paisa.toString().padLeft(2, '0')}');
  return buffer.toString();
}
