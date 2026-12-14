package com.xhbtech.paymentalerts.parser

enum class RejectReason(val wireName: String) {
    EMPTY("empty"),
    SENSITIVE("sensitive"),
    NOT_TRANSACTION("notTransaction"),
    NO_AMOUNT("noAmount"),
    INVALID_AMOUNT("invalidAmount"),
}

data class ParsedTransaction(
    val amountMinor: Long,
    val currency: String,
    val type: TransactionType,
    /** Sender (received) or recipient (sent); null when not named in the message. */
    val counterparty: String?,
    val ruleId: String,
)

sealed class ParseOutcome {
    data class Success(val transaction: ParsedTransaction) : ParseOutcome()
    data class Rejected(val reason: RejectReason) : ParseOutcome()
}

/**
 * Rule-driven extractor for Pakistani transaction messages.
 *
 * Pure Kotlin (no Android APIs) so it runs in JVM unit tests. Mirrors
 * lib/parsing/transaction_parser.dart; both read assets/config/parsing_rules.json.
 */
class TransactionParser(val config: ParsingConfig) {

    private val names = NameSanitizer(config)

    /**
     * @param source package name, "sms" or "manual".
     * @param channel "sms", "notification" or "manual".
     */
    fun parse(text: String, source: String, channel: String = defaultChannel(source)): ParseOutcome {
        val normalized = normalize(text)
        if (normalized.isEmpty()) return ParseOutcome.Rejected(RejectReason.EMPTY)
        if (config.ignorePatterns.any { it.containsMatchIn(normalized) }) {
            return ParseOutcome.Rejected(RejectReason.SENSITIVE)
        }

        var sawInvalidAmount = false
        for (rule in config.rules) {
            if (!rule.appliesTo(source, channel)) continue
            for (match in rule.pattern.findAll(normalized)) {
                val amount = AmountUtils.parseAmountMinor(match.group("amount")) ?: continue
                if (!validAmount(amount)) {
                    sawInvalidAmount = true
                    continue
                }
                val type = rule.type ?: inferType(normalized) ?: continue
                val name = if (rule.hasNameGroup) names.sanitize(match.group("name"), rule.nameSide) else null
                if (rule.requireName && name == null) continue
                return ParseOutcome.Success(ParsedTransaction(amount, config.currency, type, name, rule.id))
            }
        }

        val fallbackReject = if (sawInvalidAmount) RejectReason.INVALID_AMOUNT else RejectReason.NOT_TRANSACTION
        if (!config.fallbackEnabled) return ParseOutcome.Rejected(fallbackReject)
        val type = inferType(normalized) ?: return ParseOutcome.Rejected(fallbackReject)
        val amount = firstTransactionAmount(normalized)
            ?: return ParseOutcome.Rejected(if (sawInvalidAmount) RejectReason.INVALID_AMOUNT else RejectReason.NO_AMOUNT)
        if (!validAmount(amount)) return ParseOutcome.Rejected(RejectReason.INVALID_AMOUNT)
        return ParseOutcome.Success(ParsedTransaction(amount, config.currency, type, null, "fallback"))
    }

    /** True when an SMS from [address] must be ignored (personal mobile number). */
    fun isIgnoredSmsSender(address: String?): Boolean {
        val normalized = address?.replace(Regex("[\\s\\-()]"), "") ?: return false
        return config.smsIgnoreSender?.matches(normalized) == true
    }

    /** Override ("to your account") wins; else the earliest keyword; ties go to received. */
    fun inferType(normalized: String): TransactionType? {
        if (config.receivedOverride.containsMatchIn(normalized)) return TransactionType.RECEIVED
        val received = config.receivedKeywords.find(normalized)
        val sent = config.sentKeywords.find(normalized)
        return when {
            received == null && sent == null -> null
            received == null -> TransactionType.SENT
            sent == null -> TransactionType.RECEIVED
            received.range.first <= sent.range.first -> TransactionType.RECEIVED
            else -> TransactionType.SENT
        }
    }

    private fun firstTransactionAmount(normalized: String): Long? {
        for (match in config.amountPattern.findAll(normalized)) {
            val before = normalized.substring(0, match.range.first)
            if (config.nonTransactionAmountContext.containsMatchIn(before)) continue
            AmountUtils.parseAmountMinor(match.group("amount"))?.let { return it }
        }
        return null
    }

    private fun validAmount(amountMinor: Long) = amountMinor > 0 && amountMinor <= config.maxAmountMinor

    companion object {
        private val WHITESPACE = Regex("[\\s\\u00a0\\u2007\\u202f\\ufeff]+")

        fun normalize(text: String): String = text.replace(WHITESPACE, " ").trim()

        fun defaultChannel(source: String) = when (source) {
            "sms" -> "sms"
            "manual" -> "manual"
            else -> "notification"
        }

        private fun MatchResult.group(name: String): String? =
            try {
                groups[name]?.value
            } catch (_: IllegalArgumentException) {
                null
            }
    }
}
