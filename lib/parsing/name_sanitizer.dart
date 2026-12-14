import 'parsing_config.dart';

/// Cleans the raw text captured by a rule's `name` group.
///
/// The `{NAME}` macro captures a generous run of letters; this trims it to the
/// actual name by stopping at stop words ("on", "via", "your", ...) and at
/// sentence ends, then validates the result. It never invents a name: if
/// nothing plausible remains it returns null and the sender stays unknown.
class NameSanitizer {
  NameSanitizer(this.config);

  final ParsingConfig config;

  static const int maxLength = 50;

  String? sanitize(String? raw, NameSide side) {
    if (raw == null) return null;
    var tokens = raw
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (tokens.isEmpty) return null;

    final kept = <String>[];
    if (side == NameSide.after) {
      for (final token in tokens) {
        final key = _key(token);
        if (config.nameStopWords.contains(key)) break;
        kept.add(token);
        if (_endsSentence(token, key)) break;
      }
      // "SARA BIBI A/C ..." leaves a dangling single letter.
      if (kept.length > 1 && RegExp(r'^[A-Za-z]$').hasMatch(kept.last)) {
        kept.removeLast();
      }
    } else {
      for (final token in tokens.reversed) {
        final key = _key(token);
        if (config.nameStopWords.contains(key)) {
          // Skip auxiliaries next to the verb ("ALI KHAN has sent").
          if (kept.isEmpty) continue;
          break;
        }
        // A sentence end before the name, e.g. "Payment. ALI KHAN sent you".
        if (kept.isNotEmpty && _endsSentence(token, key)) break;
        kept.insert(0, token);
      }
    }

    var name = kept.join(' ');
    name = name.replaceAll(RegExp(r"[\s.'\-]+$"), '');
    name = name.replaceAll(RegExp(r"^[\s.'\-]+"), '');
    if (name.isEmpty || name.length > maxLength) return null;
    if (RegExp(r'[A-Za-z]').allMatches(name).length < 2) return null;
    return _normaliseCase(name);
  }

  String _key(String token) =>
      token.toLowerCase().replaceAll(RegExp(r"^[.'\-]+|[.'\-:]+$"), '');

  bool _endsSentence(String token, String key) =>
      token.endsWith('.') &&
      key.length > 1 &&
      !config.nameHonorifics.contains(key);

  /// ALL-CAPS names ("MUHAMMAD ALI") are converted to title case so that
  /// text-to-speech does not spell them out letter by letter.
  String _normaliseCase(String name) {
    final letters = name.replaceAll(RegExp(r'[^A-Za-z]'), '');
    if (letters.length < 2 || letters != letters.toUpperCase()) return name;
    return name
        .split(' ')
        .map((word) => word.isEmpty
            ? word
            : word[0].toUpperCase() + word.substring(1).toLowerCase())
        .join(' ');
  }
}
