package com.xhbtech.paymentalerts.parser

/**
 * Trims the text captured by a rule's `name` group down to the actual name
 * and validates it. Never invents a name: returns null when nothing plausible
 * remains. Mirrors lib/parsing/name_sanitizer.dart.
 */
class NameSanitizer(private val config: ParsingConfig) {

    fun sanitize(raw: String?, side: NameSide): String? {
        if (raw == null) return null
        val tokens = raw.split(WHITESPACE).filter { it.isNotEmpty() }
        if (tokens.isEmpty()) return null

        val kept = ArrayList<String>()
        if (side == NameSide.AFTER) {
            for (token in tokens) {
                val key = key(token)
                if (key in config.nameStopWords) break
                kept.add(token)
                if (endsSentence(token, key)) break
            }
            // "SARA BIBI A/C ..." leaves a dangling single letter.
            if (kept.size > 1 && SINGLE_LETTER.matches(kept.last())) kept.removeAt(kept.lastIndex)
        } else {
            for (token in tokens.asReversed()) {
                val key = key(token)
                if (key in config.nameStopWords) {
                    // Skip auxiliaries next to the verb ("ALI KHAN has sent").
                    if (kept.isEmpty()) continue
                    break
                }
                if (kept.isNotEmpty() && endsSentence(token, key)) break
                kept.add(0, token)
            }
        }

        var name = kept.joinToString(" ")
        name = name.replace(TRAILING_JUNK, "").replace(LEADING_JUNK, "")
        if (name.isEmpty() || name.length > MAX_LENGTH) return null
        if (LETTER.findAll(name).count() < 2) return null
        return normaliseCase(name)
    }

    private fun key(token: String): String = token.lowercase().replace(KEY_TRIM, "")

    private fun endsSentence(token: String, key: String): Boolean =
        token.endsWith('.') && key.length > 1 && key !in config.nameHonorifics

    /** "MUHAMMAD ALI" -> "Muhammad Ali", so TTS does not spell it out. */
    private fun normaliseCase(name: String): String {
        val letters = name.replace(NON_LETTER, "")
        if (letters.length < 2 || letters != letters.uppercase()) return name
        return name.split(' ').joinToString(" ") { word ->
            if (word.isEmpty()) word else word.substring(0, 1).uppercase() + word.substring(1).lowercase()
        }
    }

    companion object {
        const val MAX_LENGTH = 50
        private val WHITESPACE = Regex("\\s+")
        private val SINGLE_LETTER = Regex("^[A-Za-z]$")
        private val TRAILING_JUNK = Regex("[\\s.'\\-]+$")
        private val LEADING_JUNK = Regex("^[\\s.'\\-]+")
        private val LETTER = Regex("[A-Za-z]")
        private val NON_LETTER = Regex("[^A-Za-z]")
        private val KEY_TRIM = Regex("^[.'\\-]+|[.'\\-:]+$")
    }
}
