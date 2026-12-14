import '../parsing/transaction_type.dart';

/// Minimal view of a stored transaction needed for duplicate checks.
class DuplicateCandidate {
  const DuplicateCandidate({
    required this.type,
    required this.amountMinor,
    required this.counterparty,
    required this.sourcePackage,
    required this.timestampMs,
    required this.rawHash,
  });

  final TransactionType type;
  final int amountMinor;
  final String? counterparty;
  final String sourcePackage;
  final int timestampMs;
  final String rawHash;
}

/// Decides whether a newly parsed transaction was already recorded.
///
/// Two checks, mirrored in android/.../pipeline/DuplicateDetector.kt:
/// 1. Same text (hash) seen within [exactWindowMs]: a re-posted notification
///    or a repeated broadcast. Always applied.
/// 2. Same direction and amount, compatible names, from a *different* source
///    within the user's window: the same transaction arriving as both an SMS
///    and an app notification. Applied when duplicate detection is enabled.
///    Two identical transfers from the same source are kept, because a wallet
///    reports each real transfer once with its own transaction ID.
class DuplicateDetector {
  const DuplicateDetector._();

  static const int exactWindowMs = 24 * 60 * 60 * 1000;

  static bool isDuplicate({
    required DuplicateCandidate candidate,
    required Iterable<DuplicateCandidate> recent,
    required bool crossSourceEnabled,
    required int crossSourceWindowMs,
  }) {
    for (final existing in recent) {
      final age = (candidate.timestampMs - existing.timestampMs).abs();
      if (existing.rawHash == candidate.rawHash && age <= exactWindowMs) {
        return true;
      }
      if (!crossSourceEnabled || age > crossSourceWindowMs) continue;
      if (existing.sourcePackage == candidate.sourcePackage) continue;
      if (existing.type != candidate.type) continue;
      if (existing.amountMinor != candidate.amountMinor) continue;
      if (namesCompatible(existing.counterparty, candidate.counterparty)) {
        return true;
      }
    }
    return false;
  }

  /// Unknown names match anything; otherwise one normalised name must equal or
  /// start with the other ("Ali Raza" vs "Ali Raza Khan"), or the first names
  /// must agree.
  static bool namesCompatible(String? a, String? b) {
    final na = _normalise(a);
    final nb = _normalise(b);
    if (na.isEmpty || nb.isEmpty) return true;
    if (na == nb || na.startsWith(nb) || nb.startsWith(na)) return true;
    return na.split(' ').first == nb.split(' ').first;
  }

  static String _normalise(String? name) => (name ?? '')
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z ]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
