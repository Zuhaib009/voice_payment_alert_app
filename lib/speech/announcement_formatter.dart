import '../parsing/transaction_type.dart';
import 'number_words.dart';
import 'urdu_transliterator.dart';

/// Supported announcement languages.
enum AnnouncementLanguage {
  english('en', 'en-US'),
  urdu('ur', 'ur-PK');

  const AnnouncementLanguage(this.code, this.localeTag);

  final String code;
  final String localeTag;

  static AnnouncementLanguage fromCode(String? code) =>
      code == 'ur' ? AnnouncementLanguage.urdu : AnnouncementLanguage.english;
}

/// Builds the sentence spoken for a transaction.
///
/// Mirrors android/.../speech/AnnouncementFormatter.kt.
class AnnouncementFormatter {
  const AnnouncementFormatter._();

  /// [urduNames] writes the counterparty in Urdu script for Urdu sentences;
  /// without it the name stays in Latin letters.
  static String format({
    required AnnouncementLanguage language,
    required TransactionType type,
    required int amountMinor,
    String? counterparty,
    UrduTransliterator? urduNames,
  }) {
    final name = (counterparty?.trim().isEmpty ?? true) ? null : counterparty!.trim();
    if (language == AnnouncementLanguage.english) {
      return _english(type, amountMinor, name);
    }
    final urduName = name == null
        ? null
        : (urduNames?.transliterate(name) ?? name).trim();
    return _urdu(type, amountMinor,
        (urduName?.isEmpty ?? true) ? null : urduName);
  }

  /// English version used as fallback when the chosen voice is missing.
  static String? fallbackFor(
    AnnouncementLanguage language, {
    required TransactionType type,
    required int amountMinor,
    String? counterparty,
  }) =>
      language == AnnouncementLanguage.english
          ? null
          : format(
              language: AnnouncementLanguage.english,
              type: type,
              amountMinor: amountMinor,
              counterparty: counterparty);

  static String englishAmount(int amountMinor) {
    final rupees = amountMinor ~/ 100;
    final paisa = amountMinor % 100;
    final rupeeWords =
        '${NumberWords.english(rupees)} ${rupees == 1 ? 'rupee' : 'rupees'}';
    if (paisa == 0) return rupeeWords;
    final paisaWords = '${NumberWords.english(paisa)} paisa';
    return rupees == 0 ? paisaWords : '$rupeeWords and $paisaWords';
  }

  static String urduAmount(int amountMinor) {
    final rupees = amountMinor ~/ 100;
    final paisa = amountMinor % 100;
    final rupeeWords =
        '${NumberWords.urduSpoken(rupees)} ${rupees == 1 ? 'روپیہ' : 'روپے'}';
    if (paisa == 0) return rupeeWords;
    final paisaWords = '${NumberWords.urdu(paisa)} پیسے';
    return rupees == 0 ? paisaWords : '$rupeeWords اور $paisaWords';
  }

  static String _english(TransactionType type, int amountMinor, String? name) {
    final amount = englishAmount(amountMinor);
    switch (type) {
      case TransactionType.received:
        return name == null
            ? 'You have received $amount.'
            : 'You have received $amount from $name.';
      case TransactionType.sent:
        return name == null
            ? 'You have sent $amount.'
            : 'You have sent $amount to $name.';
    }
  }

  /// Everyday spoken Urdu: "احمد خان نے آپ کو ڈھائی ہزار روپے بھیجے ہیں۔"
  static String _urdu(TransactionType type, int amountMinor, String? name) {
    final amount = urduAmount(amountMinor);
    final singular = amountMinor == 100;
    final sentVerb = singular ? 'بھیجا ہے' : 'بھیجے ہیں';
    switch (type) {
      case TransactionType.received:
        if (name != null) return '$name نے آپ کو $amount $sentVerb۔';
        return 'آپ کو $amount ${singular ? 'موصول ہوا ہے' : 'موصول ہوئے ہیں'}۔';
      case TransactionType.sent:
        return name == null
            ? 'آپ نے $amount $sentVerb۔'
            : 'آپ نے $name کو $amount $sentVerb۔';
    }
  }
}
