import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_reader/data/app_database.dart';
import 'package:money_reader/data/app_settings.dart';
import 'package:money_reader/data/repositories.dart';
import 'package:money_reader/parsing/parsing_config.dart';
import 'package:money_reader/parsing/transaction_parser.dart';
import 'package:money_reader/platform/native_bridge.dart';
import 'package:money_reader/processing/local_transaction_processor.dart';
import 'package:money_reader/speech/urdu_transliterator.dart';

class FakeBridge extends NativeBridge {
  final spoken = <String>[];
  final genders = <String>[];

  @override
  Future<bool> speak({
    required String text,
    required String localeTag,
    required double rate,
    required double volume,
    String? fallbackText,
    String gender = 'female',
    String? voiceName,
  }) async {
    spoken.add('$localeTag|$text');
    genders.add('$gender|${voiceName ?? 'auto'}');
    return true;
  }
}

void main() {
  late AppDatabase db;
  late FakeBridge bridge;
  late LocalTransactionProcessor processor;
  late SettingsRepository settings;
  late TransactionsRepository transactions;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    bridge = FakeBridge();
    settings = SettingsRepository(db);
    transactions = TransactionsRepository(db);
    processor = LocalTransactionProcessor(
      parser: TransactionParser(ParsingConfig.fromJsonString(
          File('assets/config/parsing_rules.json').readAsStringSync())),
      transactions: transactions,
      settings: settings,
      bridge: bridge,
      urduNames: UrduTransliterator.fromJsonString(
          File('assets/config/urdu_names.json').readAsStringSync()),
    );
  });

  tearDown(() => db.close());

  test('stores and announces, then suppresses the duplicate', () async {
    const text = 'You have received Rs. 5,000 from Ahmed Khan.';
    final first = await processor.process(text);
    expect(first.status, 'stored');
    expect(bridge.spoken,
        ['ur-PK|احمد خان نے آپ کو پانچ ہزار روپے بھیجے ہیں۔']);

    final second = await processor.process(text);
    expect(second.status, 'duplicate');
    expect(bridge.spoken, hasLength(1));

    final rows = await transactions.recentSince(0);
    expect(rows.single.counterparty, 'Ahmed Khan');
    expect(rows.single.amountMinor, 500000);
    expect(rows.single.announced, isTrue);
    expect(rows.single.rawText, text);
  });

  test('respects language, sent toggle and raw-text privacy', () async {
    await settings.set(SettingKeys.language, 'ur');
    await settings.set(SettingKeys.announceSent, false);
    await settings.set(SettingKeys.storeRawText, false);

    await processor.process('PKR 2,500 has been transferred to Ali Ahmed.');
    expect(bridge.spoken, isEmpty);

    await processor.process('Your account has been credited with Rs. 10,000.');
    expect(bridge.spoken, ['ur-PK|آپ کو دس ہزار روپے موصول ہوئے ہیں۔']);

    final rows = await transactions.recentSince(0);
    expect(rows, hasLength(2));
    expect(rows.every((r) => r.rawText == null), isTrue);
  });

  test('Urdu male voice with the name in Urdu script', () async {
    await settings.set(SettingKeys.language, 'ur');
    await settings.set(SettingKeys.voiceGender, 'male');
    await settings.set('voice_ur_male', 'ur-pk-x-test-local');
    await processor.process('Rs. 2,500.00 received from MUHAMMAD ALI 03451234567');
    expect(bridge.spoken,
        ['ur-PK|محمد علی نے آپ کو ڈھائی ہزار روپے بھیجے ہیں۔']);
    expect(bridge.genders, ['male|ur-pk-x-test-local']);
  });

  test('OTP messages are neither stored nor spoken', () async {
    final result = await processor.process(
        'Your OTP for transfer of Rs. 5,000 to Ali Khan is 482913.');
    expect(result.status, 'rejected');
    expect(result.reason, 'sensitive');
    expect(await transactions.recentSince(0), isEmpty);
    expect(bridge.spoken, isEmpty);
  });

  test('retention removes old rows', () async {
    await processor.process('You have received Rs. 100 from Ali.',
        now: DateTime(2020));
    await processor.process('You have received Rs. 200 from Ali.');
    await transactions.applyRetention(30);
    final rows = await transactions.recentSince(0);
    expect(rows.single.amountMinor, 20000);
  });
}
