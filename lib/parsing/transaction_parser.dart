import 'amount_utils.dart';
import 'name_sanitizer.dart';
import 'parsing_config.dart';
import 'transaction_type.dart';

/// Why a message did not produce a transaction.
enum RejectReason {
  empty,
  sensitive,
  notTransaction,
  noAmount,
  invalidAmount,
}

/// A transaction successfully extracted from message text.
class ParsedTransaction {
  const ParsedTransaction({
    required this.amountMinor,
    required this.currency,
    required this.type,
    required this.counterparty,
    required this.ruleId,
  });

  final int amountMinor;
  final String currency;
  final TransactionType type;

  /// Sender for received transactions, recipient for sent ones.
  /// Null when the message does not name anybody.
  final String? counterparty;
  final String ruleId;

  @override
  String toString() =>
      'ParsedTransaction($type, $amountMinor, $counterparty, rule=$ruleId)';
}

/// Result of [TransactionParser.parse]: exactly one of [transaction] and
/// [rejectReason] is non-null.
class ParseOutcome {
  const ParseOutcome.success(ParsedTransaction this.transaction)
      : rejectReason = null;
  const ParseOutcome.rejected(RejectReason this.rejectReason)
      : transaction = null;

  final ParsedTransaction? transaction;
  final RejectReason? rejectReason;

  bool get isTransaction => transaction != null;
}

/// Rule-driven extractor of Pakistani transaction messages.
///
/// Mirrors android/.../parser/TransactionParser.kt; both are driven by
/// assets/config/parsing_rules.json and checked against the same fixtures.
class TransactionParser {
  TransactionParser(this.config) : _names = NameSanitizer(config);

  final ParsingConfig config;
  final NameSanitizer _names;

  static String normalize(String text) =>
      text.replaceAll(' ', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  /// [source] is a package name, `sms` or `manual`; [channel] is `sms`,
  /// `notification` or `manual`.
  ParseOutcome parse(String text, {required String source, String? channel}) {
    final normalized = normalize(text);
    if (normalized.isEmpty) {
      return const ParseOutcome.rejected(RejectReason.empty);
    }
    if (config.ignorePatterns.any((p) => p.hasMatch(normalized))) {
      return const ParseOutcome.rejected(RejectReason.sensitive);
    }
    final effectiveChannel = channel ?? (source == 'sms' ? 'sms' : 'notification');

    var sawInvalidAmount = false;
    for (final rule in config.rules) {
      if (!rule.appliesTo(source, effectiveChannel)) continue;
      for (final match in rule.pattern.allMatches(normalized)) {
        final amount = parseAmountMinor(_group(match, 'amount'));
        if (amount == null) continue;
        if (!_validAmount(amount)) {
          sawInvalidAmount = true;
          continue;
        }
        final type = rule.type ?? inferType(normalized);
        if (type == null) continue;
        final name = rule.hasNameGroup
            ? _names.sanitize(_group(match, 'name'), rule.nameSide)
            : null;
        if (rule.requireName && name == null) continue;
        return ParseOutcome.success(ParsedTransaction(
          amountMinor: amount,
          currency: config.currency,
          type: type,
          counterparty: name,
          ruleId: rule.id,
        ));
      }
    }

    if (!config.fallbackEnabled) {
      return ParseOutcome.rejected(
          sawInvalidAmount ? RejectReason.invalidAmount : RejectReason.notTransaction);
    }
    final type = inferType(normalized);
    if (type == null) {
      return ParseOutcome.rejected(
          sawInvalidAmount ? RejectReason.invalidAmount : RejectReason.notTransaction);
    }
    final amount = _firstTransactionAmount(normalized);
    if (amount == null) {
      return ParseOutcome.rejected(
          sawInvalidAmount ? RejectReason.invalidAmount : RejectReason.noAmount);
    }
    if (!_validAmount(amount)) {
      return const ParseOutcome.rejected(RejectReason.invalidAmount);
    }
    return ParseOutcome.success(ParsedTransaction(
      amountMinor: amount,
      currency: config.currency,
      type: type,
      counterparty: null,
      ruleId: 'fallback',
    ));
  }

  /// True when an SMS from [address] must be ignored (personal mobile number).
  bool isIgnoredSmsSender(String? address) {
    if (address == null) return false;
    final normalized = address.replaceAll(RegExp(r'[\s\-()]'), '');
    final pattern = config.smsIgnoreSender;
    if (pattern == null) return false;
    final match = pattern.firstMatch(normalized);
    return match != null && match.start == 0 && match.end == normalized.length;
  }

  /// Infers direction from keywords. The override (e.g. "to your account")
  /// wins; otherwise the earliest keyword decides; ties go to "received".
  TransactionType? inferType(String normalized) {
    if (config.receivedOverride.hasMatch(normalized)) {
      return TransactionType.received;
    }
    final received = config.receivedKeywords.firstMatch(normalized);
    final sent = config.sentKeywords.firstMatch(normalized);
    if (received == null && sent == null) return null;
    if (received == null) return TransactionType.sent;
    if (sent == null) return TransactionType.received;
    return received.start <= sent.start
        ? TransactionType.received
        : TransactionType.sent;
  }

  int? _firstTransactionAmount(String normalized) {
    for (final match in config.amountPattern.allMatches(normalized)) {
      final before = normalized.substring(0, match.start);
      if (config.nonTransactionAmountContext.hasMatch(before)) continue;
      final amount = parseAmountMinor(_group(match, 'amount'));
      if (amount != null) return amount;
    }
    return null;
  }

  bool _validAmount(int amountMinor) =>
      amountMinor > 0 && amountMinor <= config.maxAmountMinor;

  static String? _group(RegExpMatch match, String name) =>
      match.groupNames.contains(name) ? match.namedGroup(name) : null;
}
