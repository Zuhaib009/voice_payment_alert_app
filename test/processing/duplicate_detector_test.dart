import 'package:flutter_test/flutter_test.dart';
import 'package:money_reader/parsing/transaction_type.dart';
import 'package:money_reader/processing/duplicate_detector.dart';
import 'package:money_reader/processing/text_hash.dart';

DuplicateCandidate c({
  String source = 'sms',
  int amount = 500000,
  String? name = 'Ahmed Khan',
  TransactionType type = TransactionType.received,
  int t = 0,
  String hash = 'h1',
}) =>
    DuplicateCandidate(
        type: type,
        amountMinor: amount,
        counterparty: name,
        sourcePackage: source,
        timestampMs: t,
        rawHash: hash);

bool dup(DuplicateCandidate candidate, List<DuplicateCandidate> recent,
        {bool enabled = true}) =>
    DuplicateDetector.isDuplicate(
        candidate: candidate,
        recent: recent,
        crossSourceEnabled: enabled,
        crossSourceWindowMs: 5 * 60000);

void main() {
  test('SMS and app notification for the same transfer are one transaction',
      () {
    final sms = c(source: 'sms', hash: 'a');
    final app = c(source: 'pk.com.telenor.phoenix', hash: 'b', t: 30000,
        name: 'AHMED KHAN 0345');
    expect(dup(app, [sms]), isTrue);
  });

  test('unknown name on one side still matches', () {
    expect(dup(c(source: 'x', hash: 'b', name: null), [c(hash: 'a')]), isTrue);
  });

  test('different names are not duplicates', () {
    expect(dup(c(source: 'x', hash: 'b', name: 'Sara Bibi'), [c(hash: 'a')]),
        isFalse);
  });

  test('different amount or type is not a duplicate', () {
    expect(dup(c(source: 'x', hash: 'b', amount: 1), [c(hash: 'a')]), isFalse);
    expect(
        dup(c(source: 'x', hash: 'b', type: TransactionType.sent),
            [c(hash: 'a')]),
        isFalse);
  });

  test('outside the window is not a duplicate', () {
    expect(dup(c(source: 'x', hash: 'b', t: 6 * 60000), [c(hash: 'a')]),
        isFalse);
  });

  test('two real transfers from the same app are both kept', () {
    expect(dup(c(hash: 'b', t: 1000), [c(hash: 'a')]), isFalse);
  });

  test('identical text is always a duplicate, even with detection off', () {
    expect(dup(c(t: 1000), [c()], enabled: false), isTrue);
    expect(dup(c(source: 'x', hash: 'b'), [c(hash: 'a')], enabled: false),
        isFalse);
  });

  test('text hash ignores whitespace and case', () {
    expect(textHash('You  received\nRs 5'), textHash('you received rs 5'));
    expect(textHash('a'), isNot(textHash('b')));
  });
}
