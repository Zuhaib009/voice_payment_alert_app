package com.xhbtech.paymentalerts.parser

import org.json.JSONArray
import org.json.JSONObject

enum class TransactionType(val wireName: String) {
    RECEIVED("received"),
    SENT("sent");

    companion object {
        fun fromWire(value: String?): TransactionType? = entries.firstOrNull { it.wireName == value }
    }
}

enum class NameSide { BEFORE, AFTER }

/** One configurable extraction rule (see assets/config/parsing_rules.json). */
data class ParsingRule(
    val id: String,
    val sources: Set<String>,
    val type: TransactionType?,
    val nameSide: NameSide,
    val priority: Int,
    val pattern: Regex,
    val requireName: Boolean,
) {
    val hasNameGroup: Boolean = pattern.pattern.contains("(?<name>")
    val hasAmountGroup: Boolean = pattern.pattern.contains("(?<amount>")

    fun appliesTo(source: String, channel: String): Boolean =
        "*" in sources || source in sources || channel in sources
}

/**
 * Parsed form of the shared JSON configuration. The same file drives the Dart
 * parser (lib/parsing/parsing_config.dart), and both are tested against
 * test/fixtures/parser_samples.json.
 */
class ParsingConfig(
    val version: Int,
    val currency: String,
    val maxAmountMinor: Long,
    val fallbackEnabled: Boolean,
    /** SMS from matching sender addresses (personal mobile numbers) are ignored. */
    val smsIgnoreSender: Regex?,
    val ignorePatterns: List<Regex>,
    val receivedOverride: Regex,
    val receivedKeywords: Regex,
    val sentKeywords: Regex,
    val nonTransactionAmountContext: Regex,
    val amountPattern: Regex,
    val nameStopWords: Set<String>,
    val nameHonorifics: Set<String>,
    /** Sorted by descending priority, stable for equal priorities. */
    val rules: List<ParsingRule>,
) {
    companion object {
        private fun compile(pattern: String) = Regex(pattern, RegexOption.IGNORE_CASE)

        private fun JSONArray?.strings(): List<String> =
            if (this == null) emptyList() else (0 until length()).map { getString(it) }

        fun fromJson(source: String): ParsingConfig = fromJson(JSONObject(source))

        fun fromJson(json: JSONObject): ParsingConfig {
            val macrosJson = json.optJSONObject("macros") ?: JSONObject()
            val macros = macrosJson.keys().asSequence().associateWith { macrosJson.getString(it) }
            fun expand(pattern: String): String =
                macros.entries.fold(pattern) { acc, (key, value) -> acc.replace("{$key}", value) }

            val rawRules = json.optJSONArray("rules") ?: JSONArray()
            val rules = (0 until rawRules.length()).map { index ->
                val r = rawRules.getJSONObject(index)
                val id = r.getString("id")
                val typeName = if (r.has("type")) r.getString("type") else null
                val type = TransactionType.fromWire(typeName)
                require(typeName == null || type != null) { "Rule $id: unknown type \"$typeName\"" }
                val rule = ParsingRule(
                    id = id,
                    sources = r.optJSONArray("sources")?.strings()?.toSet() ?: setOf("*"),
                    type = type,
                    nameSide = if (r.optString("nameSide") == "before") NameSide.BEFORE else NameSide.AFTER,
                    priority = r.optInt("priority", 0),
                    pattern = compile(expand(r.getString("pattern"))),
                    requireName = r.optBoolean("requireName", false),
                )
                require(rule.hasAmountGroup) { "Rule $id has no (?<amount>) group" }
                index to rule
            }.sortedWith(compareByDescending<Pair<Int, ParsingRule>> { it.second.priority }.thenBy { it.first })
                .map { it.second }

            return ParsingConfig(
                version = json.optInt("version", 1),
                currency = json.optString("currency", "PKR"),
                maxAmountMinor = json.optLong("maxAmount", 100_000_000L) * 100L,
                fallbackEnabled = json.optBoolean("fallbackEnabled", true),
                smsIgnoreSender = json.optString("smsIgnoreSenderPattern", "").takeIf { it.isNotEmpty() }?.let(::compile),
                ignorePatterns = json.optJSONArray("ignorePatterns").strings().map(::compile),
                receivedOverride = compile(json.getString("receivedOverride")),
                receivedKeywords = compile(json.getString("receivedKeywords")),
                sentKeywords = compile(json.getString("sentKeywords")),
                nonTransactionAmountContext = compile(json.getString("nonTransactionAmountContext")),
                amountPattern = compile(expand("{CUR}\\s*{AMOUNT}")),
                nameStopWords = json.optJSONArray("nameStopWords").strings().map { it.lowercase() }.toSet(),
                nameHonorifics = json.optJSONArray("nameHonorifics").strings().map { it.lowercase() }.toSet(),
                rules = rules,
            )
        }
    }
}
