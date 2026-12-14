import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_reader/parsing/amount_utils.dart';
import 'package:money_reader/parsing/parsing_config.dart';
import 'package:money_reader/parsing/transaction_parser.dart';
import 'package:money_reader/parsing/transaction_type.dart';

void main() {
  final config = ParsingConfig.fromJsonString(
      File('assets/config/parsing_rules.json').readAsStringSync());
  final parser = TransactionParser(config);

  group('shared fixtures', () {
    final fixtures = jsonDecode(
            File('test/fixtures/parser_samples.json').readAsStringSync())
        as Map<String, dynamic>;
    for (final sample
        in (fixtures['samples'] as List).cast<Map<String, dynamic>>()) {
      test(sample['id'], () {
        final outcome = parser.parse(sample['text'] as String,
            source: sample['source'] as String);
        final expected = sample['expected'] as Map<String, dynamic>?;
        if (expected == null) {
          expect(outcome.transaction, isNull,
              reason: 'should be ignored but parsed ${outcome.transaction}');
          return;
        }
        final tx = outcome.transaction;
        expect(tx, isNotNull, reason: 'rejected: ${outcome.rejectReason}');
        expect(tx!.amountMinor, expected['amountMinor'], reason: '$tx');
        expect(tx.counterparty, expected['name'], reason: '$tx');
        expect(tx.type.wireName, expected['type'], reason: '$tx');
        expect(tx.currency, 'PKR');
      });
    }
  });

  group('SMS senders', () {
    final fixtures = jsonDecode(
            File('test/fixtures/parser_samples.json').readAsStringSync())
        as Map<String, dynamic>;
    for (final c
        in (fixtures['smsSenders'] as List).cast<Map<String, dynamic>>()) {
      test('${c['address']}', () {
        expect(parser.isIgnoredSmsSender(c['address'] as String), c['ignored']);
      });
    }
  });

  group('reject reasons', () {
    test('empty', () {
      expect(parser.parse('  \n ', source: 'sms').rejectReason,
          RejectReason.empty);
    });
    test('OTP is classed as sensitive', () {
      expect(
          parser.parse('Your OTP is 1234', source: 'sms').rejectReason,
          RejectReason.sensitive);
    });
    test('transaction words without amount', () {
      expect(
          parser
              .parse('You have received money from Ali', source: 'sms')
              .rejectReason,
          RejectReason.noAmount);
    });
    test('amount over configured maximum', () {
      expect(
          parser
              .parse('You have received Rs. 999999999999 from Ali',
                  source: 'sms')
              .rejectReason,
          RejectReason.invalidAmount);
    });
  });

  group('rule sources', () {
    test('a package-specific rule only applies to that package', () {
      final json = jsonDecode(
              File('assets/config/parsing_rules.json').readAsStringSync())
          as Map<String, dynamic>;
      (json['rules'] as List).insert(0, {
        'id': 'acme_special',
        'sources': ['com.acme.bank'],
        'type': 'received',
        'priority': 999,
        'pattern': r'ACME IN {CUR}\s*{AMOUNT} BY {NAME}',
      });
      final custom = TransactionParser(ParsingConfig.fromJson(json));
      const text = 'ACME IN PKR 300 BY ZARA ALI';
      expect(custom.parse(text, source: 'com.acme.bank').transaction?.ruleId,
          'acme_special');
      expect(custom.parse(text, source: 'com.other').transaction, isNull);
    });
  });

  group('amounts', () {
    test('parseAmountMinor', () {
      expect(parseAmountMinor('5,000'), 500000);
      expect(parseAmountMinor('1,50,000.5'), 15000050);
      expect(parseAmountMinor('99.05'), 9905);
      expect(parseAmountMinor('abc'), isNull);
      expect(parseAmountMinor(null), isNull);
    });
    test('formatAmountMinor', () {
      expect(formatAmountMinor(500000), '5,000');
      expect(formatAmountMinor(9950), '99.50');
      expect(formatAmountMinor(100000000), '1,000,000');
    });
  });

  test('type inference prefers explicit "to your account"', () {
    expect(parser.inferType('Rs 5 transferred to your account'),
        TransactionType.received);
    expect(parser.inferType('Rs 5 debited, later credited'),
        TransactionType.sent);
  });
}
