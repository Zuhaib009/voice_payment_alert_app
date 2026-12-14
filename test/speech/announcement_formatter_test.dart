import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_reader/parsing/transaction_type.dart';
import 'package:money_reader/speech/announcement_formatter.dart';
import 'package:money_reader/speech/number_words.dart';
import 'package:money_reader/speech/urdu_transliterator.dart';

void main() {
  final fixtures = jsonDecode(
          File('test/fixtures/announcement_samples.json').readAsStringSync())
      as Map<String, dynamic>;
  final urduNames = UrduTransliterator.fromJsonString(
      File('assets/config/urdu_names.json').readAsStringSync());

  group('number words', () {
    for (final c in (fixtures['numbers'] as List).cast<Map<String, dynamic>>()) {
      test('${c['n']}', () {
        expect(NumberWords.english(c['n'] as int), c['en']);
        expect(NumberWords.urdu(c['n'] as int), c['ur']);
        expect(NumberWords.urduSpoken(c['n'] as int), c['urSpoken']);
      });
    }
  });

  group('announcements', () {
    for (final c
        in (fixtures['announcements'] as List).cast<Map<String, dynamic>>()) {
      test('${c['type']} ${c['amountMinor']} ${c['name']}', () {
        final type = TransactionType.fromWire(c['type'] as String)!;
        for (final lang in AnnouncementLanguage.values) {
          expect(
            AnnouncementFormatter.format(
              language: lang,
              type: type,
              amountMinor: c['amountMinor'] as int,
              counterparty: c['name'] as String?,
              urduNames: urduNames,
            ),
            c[lang.code],
          );
        }
      });
    }
  });

  group('transliteration', () {
    for (final c
        in (fixtures['transliteration'] as List).cast<Map<String, dynamic>>()) {
      test(c['in'] as String, () {
        expect(urduNames.transliterate(c['in'] as String), c['out']);
      });
    }
  });

  test('without a dictionary the name stays as written', () {
    expect(
      AnnouncementFormatter.format(
          language: AnnouncementLanguage.urdu,
          type: TransactionType.received,
          amountMinor: 500000,
          counterparty: 'Ahmed Khan'),
      'Ahmed Khan نے آپ کو پانچ ہزار روپے بھیجے ہیں۔',
    );
  });
}
