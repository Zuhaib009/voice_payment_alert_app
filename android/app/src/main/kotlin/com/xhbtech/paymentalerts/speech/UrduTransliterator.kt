package com.xhbtech.paymentalerts.speech

import org.json.JSONObject

/**
 * Writes Latin-script names in Urdu script for Urdu announcements, so Urdu
 * voices do not stumble over or switch language on "Ahmed Khan" (-> احمد خان).
 * Dictionary: assets/config/urdu_names.json; unknown words use phonetic rules.
 * Mirrors lib/speech/urdu_transliterator.dart.
 */
class UrduTransliterator(private val words: Map<String, String>, private val letters: Map<String, String>) {

    fun transliterate(name: String): String =
        name.split(SEPARATORS).map(::word).filter { it.isNotEmpty() }.joinToString(" ")

    private fun word(raw: String): String {
        val token = raw.lowercase().replace(NON_LETTERS, "")
        if (token.isEmpty()) return ""
        words[token]?.let { return it }
        // Initials and abbreviations ("M.", "HBL") are spelled letter by letter.
        if (token.length <= 4 && token.none { it in VOWELS }) {
            return token.map { letters[it.toString()].orEmpty() }.joinToString(" ")
        }
        return phonetic(token)
    }

    private fun phonetic(t: String): String {
        val out = StringBuilder()
        var i = 0
        while (i < t.length) {
            val c = t[i]
            // Doubled consonants ("Hassan", "Abbas") are written once.
            if (i > 0 && c == t[i - 1] && c !in VOWELS) {
                i++
                continue
            }
            if (i + 1 < t.length) {
                val pair = DIGRAPHS[t.substring(i, i + 2)]
                if (pair != null) {
                    out.append(pair)
                    i += 2
                    continue
                }
            }
            val group = VOWEL_GROUPS.keys.firstOrNull { t.startsWith(it, i) }
            if (group != null) {
                val forms = VOWEL_GROUPS.getValue(group)
                val end = i + group.length
                out.append(if (i == 0) forms[0] else if (end == t.length) forms[2] else forms[1])
                i = end
                continue
            }
            out.append(CONSONANTS[c].orEmpty())
            i++
        }
        return out.toString()
    }

    companion object {
        private const val VOWELS = "aeiou"
        private val SEPARATORS = Regex("[\\s\\-]+")
        private val NON_LETTERS = Regex("[^a-z]")

        private val DIGRAPHS = mapOf(
            "kh" to "خ", "gh" to "غ", "sh" to "ش", "ch" to "چ", "zh" to "ژ", "th" to "تھ",
            "ph" to "پھ", "bh" to "بھ", "dh" to "دھ", "jh" to "جھ", "ck" to "ک",
        )

        private val CONSONANTS = mapOf(
            'b' to "ب", 'c' to "ک", 'd' to "د", 'f' to "ف", 'g' to "گ", 'h' to "ہ", 'j' to "ج",
            'k' to "ک", 'l' to "ل", 'm' to "م", 'n' to "ن", 'p' to "پ", 'q' to "ق", 'r' to "ر",
            's' to "س", 't' to "ت", 'v' to "و", 'w' to "و", 'x' to "کس", 'y' to "ی", 'z' to "ز",
        )

        /** Longest first (LinkedHashMap keeps order): initial, medial, final. */
        private val VOWEL_GROUPS = linkedMapOf(
            "aa" to listOf("آ", "ا", "ا"),
            "ee" to listOf("ای", "ی", "ی"),
            "oo" to listOf("او", "و", "و"),
            "ai" to listOf("اے", "ی", "ے"),
            "ay" to listOf("اے", "ی", "ے"),
            "ei" to listOf("ای", "ی", "ے"),
            "ey" to listOf("ای", "ی", "ے"),
            "au" to listOf("او", "و", "و"),
            "ou" to listOf("او", "و", "و"),
            "ie" to listOf("ای", "ی", "ی"),
            "a" to listOf("ا", "", "ا"),
            "e" to listOf("ا", "", "ے"),
            "i" to listOf("ا", "ی", "ی"),
            "o" to listOf("او", "و", "و"),
            "u" to listOf("ا", "و", "و"),
        )

        fun fromJson(source: String): UrduTransliterator {
            val json = JSONObject(source)
            fun JSONObject.strings(): Map<String, String> = keys().asSequence().associateWith { getString(it) }
            return UrduTransliterator(json.getJSONObject("words").strings(), json.getJSONObject("letters").strings())
        }
    }
}
