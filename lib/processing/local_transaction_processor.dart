import 'package:drift/drift.dart';

import '../data/app_database.dart';
import '../data/app_settings.dart';
import '../data/repositories.dart';
import '../parsing/transaction_parser.dart';
import '../parsing/transaction_type.dart';
import '../platform/native_bridge.dart';
import '../speech/announcement_formatter.dart';
import '../speech/urdu_transliterator.dart';
import 'duplicate_detector.dart';
import 'text_hash.dart';

/// In-Dart pipeline for pasted or typed messages on platforms without a native
/// background pipeline (iOS). Android uses the Kotlin pipeline instead, via
/// [NativeBridge.processText], so behaviour is identical to background events.
class LocalTransactionProcessor {
  LocalTransactionProcessor({
    required this.parser,
    required this.transactions,
    required this.settings,
    required this.bridge,
    this.urduNames,
  });

  final TransactionParser parser;
  final TransactionsRepository transactions;
  final SettingsRepository settings;
  final NativeBridge bridge;
  final UrduTransliterator? urduNames;

  Future<ProcessTextResult> process(String text, {DateTime? now}) async {
    final current = await settings.load();
    final outcome = parser.parse(text, source: 'manual', channel: 'manual');
    final tx = outcome.transaction;
    if (tx == null) {
      return ProcessTextResult('rejected', reason: outcome.rejectReason?.name);
    }
    final timestamp = (now ?? DateTime.now()).millisecondsSinceEpoch;
    final hash = textHash(text);
    final recent = await transactions
        .recentSince(timestamp - DuplicateDetector.exactWindowMs);
    final duplicate = DuplicateDetector.isDuplicate(
      candidate: DuplicateCandidate(
        type: tx.type,
        amountMinor: tx.amountMinor,
        counterparty: tx.counterparty,
        sourcePackage: 'manual',
        timestampMs: timestamp,
        rawHash: hash,
      ),
      recent: recent.map(_toCandidate),
      crossSourceEnabled: current.duplicateDetection,
      crossSourceWindowMs: current.duplicateWindowMinutes * 60000,
    );
    if (duplicate) return const ProcessTextResult('duplicate');

    final announce = shouldAnnounce(current, tx.type);
    final id = await transactions.insert(TransactionsCompanion.insert(
      counterparty: Value(tx.counterparty),
      amountMinor: tx.amountMinor,
      currency: Value(tx.currency),
      type: tx.type.wireName,
      sourcePackage: 'manual',
      sourceLabel: 'Manual entry',
      channel: 'manual',
      timestampMs: timestamp,
      rawText: Value(current.storeRawText ? text : null),
      rawHash: hash,
      ruleId: tx.ruleId,
      announced: Value(announce),
    ));
    await transactions.applyRetention(current.retentionDays);
    if (announce) {
      await bridge.speak(
        text: AnnouncementFormatter.format(
          language: current.language,
          type: tx.type,
          amountMinor: tx.amountMinor,
          counterparty: tx.counterparty,
          urduNames: urduNames,
        ),
        gender: current.voiceGender.name,
        voiceName: current.voiceName,
        localeTag: current.language.localeTag,
        rate: current.speechRate,
        volume: current.volume,
        fallbackText: AnnouncementFormatter.fallbackFor(current.language,
            type: tx.type,
            amountMinor: tx.amountMinor,
            counterparty: tx.counterparty),
      );
    }
    return ProcessTextResult('stored', transactionId: id);
  }

  static bool shouldAnnounce(AppSettings s, TransactionType type) =>
      s.monitoringEnabled &&
      s.announcementsEnabled &&
      (type == TransactionType.received ? s.announceReceived : s.announceSent);

  static DuplicateCandidate _toCandidate(TransactionRow r) => DuplicateCandidate(
        type: TransactionType.fromWire(r.type) ?? TransactionType.received,
        amountMinor: r.amountMinor,
        counterparty: r.counterparty,
        sourcePackage: r.sourcePackage,
        timestampMs: r.timestampMs,
        rawHash: r.rawHash,
      );
}
