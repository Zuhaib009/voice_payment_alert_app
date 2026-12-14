package com.xhbtech.paymentalerts.pipeline

import com.xhbtech.paymentalerts.parser.TransactionType
import java.security.MessageDigest

data class DuplicateCandidate(
    val type: TransactionType,
    val amountMinor: Long,
    val counterparty: String?,
    val sourcePackage: String,
    val timestampMs: Long,
    val rawHash: String,
)

/**
 * Mirrors lib/processing/duplicate_detector.dart:
 * 1. identical text within 24 h (re-posted notification) -> duplicate, always;
 * 2. same type + amount + compatible name from a different source within the
 *    user's window (SMS and app notification for one transfer) -> duplicate,
 *    when duplicate detection is enabled.
 */
object DuplicateDetector {
    const val EXACT_WINDOW_MS = 24L * 60 * 60 * 1000

    fun isDuplicate(
        candidate: DuplicateCandidate,
        recent: Iterable<DuplicateCandidate>,
        crossSourceEnabled: Boolean,
        crossSourceWindowMs: Long,
    ): Boolean {
        for (existing in recent) {
            val age = kotlin.math.abs(candidate.timestampMs - existing.timestampMs)
            if (existing.rawHash == candidate.rawHash && age <= EXACT_WINDOW_MS) return true
            if (!crossSourceEnabled || age > crossSourceWindowMs) continue
            if (existing.sourcePackage == candidate.sourcePackage) continue
            if (existing.type != candidate.type || existing.amountMinor != candidate.amountMinor) continue
            if (namesCompatible(existing.counterparty, candidate.counterparty)) return true
        }
        return false
    }

    fun namesCompatible(a: String?, b: String?): Boolean {
        val na = normalise(a)
        val nb = normalise(b)
        if (na.isEmpty() || nb.isEmpty()) return true
        if (na == nb || na.startsWith(nb) || nb.startsWith(na)) return true
        return na.substringBefore(' ') == nb.substringBefore(' ')
    }

    private fun normalise(name: String?): String =
        (name ?: "").lowercase().replace(Regex("[^a-z ]"), "").replace(Regex("\\s+"), " ").trim()
}

object TextHash {
    /** SHA-256 of the normalised, lower-cased text. Mirrors lib/processing/text_hash.dart. */
    fun of(text: String): String {
        val normalized = com.xhbtech.paymentalerts.parser.TransactionParser.normalize(text).lowercase()
        val digest = MessageDigest.getInstance("SHA-256").digest(normalized.toByteArray(Charsets.UTF_8))
        return digest.joinToString("") { "%02x".format(it) }
    }
}
