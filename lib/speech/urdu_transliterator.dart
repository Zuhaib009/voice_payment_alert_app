import 'dart:convert';

/// Writes Latin-script names in Urdu script for Urdu announcements.
///
/// Urdu text-to-speech voices read Latin words badly or switch to an English
/// voice mid-sentence, so "Ahmed Khan" is spoken as "احمد خان". Known words
/// come from assets/config/urdu_names.json; other words are transliterated by
/// simple phonetic rules. Mirrors android/.../speech/UrduTransliterator.kt.
class UrduTransliterator {
  UrduTransliterator({required this.words, required this.letters});

  final Map<String, String> words;
  final Map<String, String> letters;

  factory UrduTransliterator.fromJsonString(String source) {
    final json = jsonDecode(source) as Map<String, dynamic>;
    return UrduTransliterator(
      words: (json['words'] as Map<String, dynamic>).cast<String, String>(),
      letters: (json['letters'] as Map<String, dynamic>).cast<String, String>(),
    );
  }

  static const _vowels = 'aeiou';

  String transliterate(String name) => name
      .split(RegExp(r'[\s\-]+'))
      .map(_word)
      .where((w) => w.isNotEmpty)
      .join(' ');

  String _word(String raw) {
    final token = raw.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
    if (token.isEmpty) return '';
    final known = words[token];
    if (known != null) return known;
    // Initials and abbreviations ("M.", "HBL") are spelled letter by letter.
    if (token.length <= 4 && !token.split('').any(_vowels.contains)) {
      return token.split('').map((c) => letters[c] ?? '').join(' ');
    }
    return _phonetic(token);
  }

  static const _digraphs = {
    'kh': 'خ', 'gh': 'غ', 'sh': 'ش', 'ch': 'چ', 'zh': 'ژ', 'th': 'تھ',
    'ph': 'پھ', 'bh': 'بھ', 'dh': 'دھ', 'jh': 'جھ', 'ck': 'ک',
  };

  static const _consonants = {
    'b': 'ب', 'c': 'ک', 'd': 'د', 'f': 'ف', 'g': 'گ', 'h': 'ہ', 'j': 'ج',
    'k': 'ک', 'l': 'ل', 'm': 'م', 'n': 'ن', 'p': 'پ', 'q': 'ق', 'r': 'ر',
    's': 'س', 't': 'ت', 'v': 'و', 'w': 'و', 'x': 'کس', 'y': 'ی', 'z': 'ز',
  };

  /// Vowel groups, longest first: [initial, medial, final].
  static const _vowelGroups = <String, List<String>>{
    'aa': ['آ', 'ا', 'ا'],
    'ee': ['ای', 'ی', 'ی'],
    'oo': ['او', 'و', 'و'],
    'ai': ['اے', 'ی', 'ے'],
    'ay': ['اے', 'ی', 'ے'],
    'ei': ['ای', 'ی', 'ے'],
    'ey': ['ای', 'ی', 'ے'],
    'au': ['او', 'و', 'و'],
    'ou': ['او', 'و', 'و'],
    'ie': ['ای', 'ی', 'ی'],
    'a': ['ا', '', 'ا'],
    'e': ['ا', '', 'ے'],
    'i': ['ا', 'ی', 'ی'],
    'o': ['او', 'و', 'و'],
    'u': ['ا', 'و', 'و'],
  };

  String _phonetic(String t) {
    final out = StringBuffer();
    var i = 0;
    while (i < t.length) {
      final c = t[i];
      // Doubled consonants ("Hassan", "Abbas") are written once.
      if (i > 0 && c == t[i - 1] && !_vowels.contains(c)) {
        i++;
        continue;
      }
      if (i + 1 < t.length) {
        final pair = _digraphs[t.substring(i, i + 2)];
        if (pair != null) {
          out.write(pair);
          i += 2;
          continue;
        }
      }
      String? group;
      for (final key in _vowelGroups.keys) {
        if (t.startsWith(key, i)) {
          group = key;
          break;
        }
      }
      if (group != null) {
        final forms = _vowelGroups[group]!;
        final end = i + group.length;
        out.write(i == 0 ? forms[0] : (end == t.length ? forms[2] : forms[1]));
        i = end;
        continue;
      }
      out.write(_consonants[c] ?? '');
      i++;
    }
    return out.toString();
  }
}
