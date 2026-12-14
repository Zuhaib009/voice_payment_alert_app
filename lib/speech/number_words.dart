/// Spells whole numbers using the South Asian system (thousand, lakh, crore),
/// which is how amounts are spoken in Pakistan.
///
/// Mirrors android/.../speech/NumberWords.kt.
class NumberWords {
  NumberWords._();

  static const List<String> _enOnes = [
    'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight',
    'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen',
    'sixteen', 'seventeen', 'eighteen', 'nineteen',
  ];
  static const List<String> _enTens = [
    '', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy',
    'eighty', 'ninety',
  ];

  /// Urdu numbers 0-99 are irregular and must be listed individually.
  static const List<String> _ur = [
    'صفر', 'ایک', 'دو', 'تین', 'چار', 'پانچ', 'چھ', 'سات', 'آٹھ', 'نو',
    'دس', 'گیارہ', 'بارہ', 'تیرہ', 'چودہ', 'پندرہ', 'سولہ', 'سترہ', 'اٹھارہ', 'انیس',
    'بیس', 'اکیس', 'بائیس', 'تئیس', 'چوبیس', 'پچیس', 'چھبیس', 'ستائیس', 'اٹھائیس', 'انتیس',
    'تیس', 'اکتیس', 'بتیس', 'تینتیس', 'چونتیس', 'پینتیس', 'چھتیس', 'سینتیس', 'اڑتیس', 'انتالیس',
    'چالیس', 'اکتالیس', 'بیالیس', 'تینتالیس', 'چوالیس', 'پینتالیس', 'چھیالیس', 'سینتالیس', 'اڑتالیس', 'انچاس',
    'پچاس', 'اکاون', 'باون', 'ترپن', 'چون', 'پچپن', 'چھپن', 'ستاون', 'اٹھاون', 'انسٹھ',
    'ساٹھ', 'اکسٹھ', 'باسٹھ', 'تریسٹھ', 'چونسٹھ', 'پینسٹھ', 'چھیاسٹھ', 'سڑسٹھ', 'اڑسٹھ', 'انہتر',
    'ستر', 'اکہتر', 'بہتر', 'تہتر', 'چوہتر', 'پچہتر', 'چھہتر', 'ستتر', 'اٹھہتر', 'اناسی',
    'اسی', 'اکیاسی', 'بیاسی', 'تراسی', 'چوراسی', 'پچاسی', 'چھیاسی', 'ستاسی', 'اٹھاسی', 'نواسی',
    'نوے', 'اکانوے', 'بانوے', 'ترانوے', 'چورانوے', 'پچانوے', 'چھیانوے', 'ستانوے', 'اٹھانوے', 'ننانوے',
  ];

  static const List<String> _urScale = ['سو', 'ہزار', 'لاکھ', 'کروڑ', 'ارب'];

  static String english(int n) => _spell(n, _enBelowHundred, const [
        'hundred', 'thousand', 'lakh', 'crore', 'arab',
      ], 'zero');

  /// Plain Urdu spelling: 2500 -> "دو ہزار پانچ سو".
  static String urdu(int n) => _spell(n, (v) => _ur[v], _urScale, _ur[0]);

  /// Urdu as people say it: halves become ڈیڑھ / ڈھائی / ساڑھے
  /// (2500 -> "ڈھائی ہزار", 150000 -> "ڈیڑھ لاکھ", 3500 -> "ساڑھے تین ہزار"),
  /// 1100-1900 are counted in hundreds ("بارہ سو"), and 100 is "سو".
  static String urduSpoken(int n) {
    if (n == 100) return _urScale[0];
    if (n >= 1100 && n <= 1900 && n % 100 == 0 && n != 1500) {
      return '${_ur[n ~/ 100]} ${_urScale[0]}';
    }
    // (unit, word, largest whole count allowed before the half)
    const units = [(10000000, 3, 99), (100000, 2, 99), (1000, 1, 99), (100, 0, 9)];
    for (final (unit, scale, maxWhole) in units) {
      final half = unit ~/ 2;
      if (n > unit && n % half == 0 && (n ~/ half).isOdd) {
        final whole = n ~/ unit;
        if (whole <= maxWhole) return '${_half(whole)} ${_urScale[scale]}';
      }
    }
    return urdu(n);
  }

  static String _half(int whole) => switch (whole) {
        1 => 'ڈیڑھ',
        2 => 'ڈھائی',
        _ => 'ساڑھے ${_ur[whole]}',
      };

  static String _enBelowHundred(int n) {
    if (n < 20) return _enOnes[n];
    final tens = _enTens[n ~/ 10];
    final ones = n % 10;
    return ones == 0 ? tens : '$tens-${_enOnes[ones]}';
  }

  /// [scale] = [hundred, thousand, lakh, crore, arab].
  static String _spell(
    int n,
    String Function(int) belowHundred,
    List<String> scale,
    String zero,
  ) {
    if (n < 0) throw ArgumentError.value(n, 'n', 'must be non-negative');
    if (n == 0) return zero;
    final parts = <String>[];
    var rest = n;
    void take(int unit, String word) {
      if (rest >= unit) {
        final count = rest ~/ unit;
        rest %= unit;
        // Counts above 99 crore/arab are spelled recursively.
        final countWords = count < 100
            ? belowHundred(count)
            : _spell(count, belowHundred, scale, zero);
        parts.add('$countWords $word');
      }
    }

    take(1000000000, scale[4]);
    take(10000000, scale[3]);
    take(100000, scale[2]);
    take(1000, scale[1]);
    take(100, scale[0]);
    if (rest > 0) parts.add(belowHundred(rest));
    return parts.join(' ');
  }
}
