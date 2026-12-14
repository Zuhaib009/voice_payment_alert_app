import 'dart:convert';

import 'transaction_type.dart';

/// Which side of the verb the counterparty name appears on.
enum NameSide { before, after }

/// One configurable extraction rule (see assets/config/parsing_rules.json).
class ParsingRule {
  ParsingRule({
    required this.id,
    required this.sources,
    required this.type,
    required this.nameSide,
    required this.priority,
    required this.pattern,
    this.requireName = false,
  });

  final String id;
  final Set<String> sources;
  final TransactionType? type;
  final NameSide nameSide;
  final int priority;
  final RegExp pattern;
  final bool requireName;

  bool get hasNameGroup => pattern.pattern.contains('(?<name>');
  bool get hasAmountGroup => pattern.pattern.contains('(?<amount>');

  bool appliesTo(String source, String channel) =>
      sources.contains('*') ||
      sources.contains(source) ||
      sources.contains(channel);
}

/// Parsed form of the shared JSON parsing configuration.
///
/// The same JSON file is read by the Kotlin parser on Android, so both
/// platforms extract transactions identically.
class ParsingConfig {
  ParsingConfig({
    required this.version,
    required this.currency,
    required this.maxAmountMinor,
    required this.fallbackEnabled,
    required this.smsIgnoreSender,
    required this.ignorePatterns,
    required this.receivedOverride,
    required this.receivedKeywords,
    required this.sentKeywords,
    required this.nonTransactionAmountContext,
    required this.amountPattern,
    required this.nameStopWords,
    required this.nameHonorifics,
    required this.rules,
  });

  final int version;
  final String currency;
  final int maxAmountMinor;
  final bool fallbackEnabled;

  /// SMS from matching sender addresses (personal mobile numbers) are ignored.
  final RegExp? smsIgnoreSender;
  final List<RegExp> ignorePatterns;
  final RegExp receivedOverride;
  final RegExp receivedKeywords;
  final RegExp sentKeywords;
  final RegExp nonTransactionAmountContext;

  /// `{CUR}\s*{AMOUNT}`: used by the keyword fallback to find amounts.
  final RegExp amountPattern;
  final Set<String> nameStopWords;
  final Set<String> nameHonorifics;

  /// Sorted by descending priority (stable for equal priorities).
  final List<ParsingRule> rules;

  static RegExp _compile(String pattern) =>
      RegExp(pattern, caseSensitive: false);

  static ParsingConfig fromJsonString(String source) =>
      fromJson(jsonDecode(source) as Map<String, dynamic>);

  static ParsingConfig fromJson(Map<String, dynamic> json) {
    final macros = (json['macros'] as Map<String, dynamic>? ?? const {})
        .map((k, v) => MapEntry(k, v as String));

    String expand(String pattern) {
      var result = pattern;
      macros.forEach((key, value) {
        result = result.replaceAll('{$key}', value);
      });
      return result;
    }

    final rawRules = (json['rules'] as List<dynamic>? ?? const [])
        .cast<Map<String, dynamic>>();
    final indexed = <(int, ParsingRule)>[];
    for (var i = 0; i < rawRules.length; i++) {
      final r = rawRules[i];
      final typeName = r['type'] as String?;
      final type = TransactionType.fromWire(typeName);
      if (typeName != null && type == null) {
        throw FormatException('Rule ${r['id']}: unknown type "$typeName"');
      }
      final rule = ParsingRule(
        id: r['id'] as String,
        sources: ((r['sources'] as List<dynamic>?) ?? const ['*'])
            .cast<String>()
            .toSet(),
        type: type,
        nameSide:
            r['nameSide'] == 'before' ? NameSide.before : NameSide.after,
        priority: (r['priority'] as num?)?.toInt() ?? 0,
        pattern: _compile(expand(r['pattern'] as String)),
        requireName: r['requireName'] as bool? ?? false,
      );
      if (!rule.hasAmountGroup) {
        throw FormatException('Rule ${rule.id} has no (?<amount>) group');
      }
      // Java (Android) rejects repeated group names; keep Dart equally strict.
      for (final group in const ['(?<amount>', '(?<name>']) {
        if (group.allMatches(rule.pattern.pattern).length > 1) {
          throw FormatException('Rule ${rule.id} repeats the group $group');
        }
      }
      indexed.add((i, rule));
    }
    indexed.sort((a, b) {
      final byPriority = b.$2.priority.compareTo(a.$2.priority);
      return byPriority != 0 ? byPriority : a.$1.compareTo(b.$1);
    });

    final maxAmount = (json['maxAmount'] as num?)?.toInt() ?? 100000000;
    return ParsingConfig(
      version: (json['version'] as num?)?.toInt() ?? 1,
      currency: json['currency'] as String? ?? 'PKR',
      maxAmountMinor: maxAmount * 100,
      fallbackEnabled: json['fallbackEnabled'] as bool? ?? true,
      smsIgnoreSender: (json['smsIgnoreSenderPattern'] as String?)?.isNotEmpty == true
          ? _compile(json['smsIgnoreSenderPattern'] as String)
          : null,
      ignorePatterns: ((json['ignorePatterns'] as List<dynamic>?) ?? const [])
          .cast<String>()
          .map(_compile)
          .toList(),
      receivedOverride: _compile(json['receivedOverride'] as String),
      receivedKeywords: _compile(json['receivedKeywords'] as String),
      sentKeywords: _compile(json['sentKeywords'] as String),
      nonTransactionAmountContext:
          _compile(json['nonTransactionAmountContext'] as String),
      amountPattern: _compile(expand(r'{CUR}\s*{AMOUNT}')),
      nameStopWords: ((json['nameStopWords'] as List<dynamic>?) ?? const [])
          .cast<String>()
          .map((s) => s.toLowerCase())
          .toSet(),
      nameHonorifics: ((json['nameHonorifics'] as List<dynamic>?) ?? const [])
          .cast<String>()
          .map((s) => s.toLowerCase())
          .toSet(),
      rules: indexed.map((e) => e.$2).toList(growable: false),
    );
  }
}
