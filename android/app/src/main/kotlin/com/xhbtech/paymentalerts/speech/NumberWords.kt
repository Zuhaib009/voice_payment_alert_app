package com.xhbtech.paymentalerts.speech

/**
 * Spells whole numbers in the South Asian system (thousand, lakh, crore).
 * Mirrors lib/speech/number_words.dart.
 */
object NumberWords {
    private val enOnes = listOf(
        "zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
        "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen",
    )
    private val enTens = listOf("", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety")

    /** Urdu 0-99 are irregular and listed individually. */
    private val ur = listOf(
        "صفر", "ایک", "دو", "تین", "چار", "پانچ", "چھ", "سات", "آٹھ", "نو",
        "دس", "گیارہ", "بارہ", "تیرہ", "چودہ", "پندرہ", "سولہ", "سترہ", "اٹھارہ", "انیس",
        "بیس", "اکیس", "بائیس", "تئیس", "چوبیس", "پچیس", "چھبیس", "ستائیس", "اٹھائیس", "انتیس",
        "تیس", "اکتیس", "بتیس", "تینتیس", "چونتیس", "پینتیس", "چھتیس", "سینتیس", "اڑتیس", "انتالیس",
        "چالیس", "اکتالیس", "بیالیس", "تینتالیس", "چوالیس", "پینتالیس", "چھیالیس", "سینتالیس", "اڑتالیس", "انچاس",
        "پچاس", "اکاون", "باون", "ترپن", "چون", "پچپن", "چھپن", "ستاون", "اٹھاون", "انسٹھ",
        "ساٹھ", "اکسٹھ", "باسٹھ", "تریسٹھ", "چونسٹھ", "پینسٹھ", "چھیاسٹھ", "سڑسٹھ", "اڑسٹھ", "انہتر",
        "ستر", "اکہتر", "بہتر", "تہتر", "چوہتر", "پچہتر", "چھہتر", "ستتر", "اٹھہتر", "اناسی",
        "اسی", "اکیاسی", "بیاسی", "تراسی", "چوراسی", "پچاسی", "چھیاسی", "ستاسی", "اٹھاسی", "نواسی",
        "نوے", "اکانوے", "بانوے", "ترانوے", "چورانوے", "پچانوے", "چھیانوے", "ستانوے", "اٹھانوے", "ننانوے",
    )

    private val enScale = listOf("hundred", "thousand", "lakh", "crore", "arab")
    private val urScale = listOf("سو", "ہزار", "لاکھ", "کروڑ", "ارب")

    fun english(n: Long): String = spell(n, ::enBelowHundred, enScale, enOnes[0])

    /** Plain Urdu spelling: 2500 -> "دو ہزار پانچ سو". */
    fun urdu(n: Long): String = spell(n, { ur[it] }, urScale, ur[0])

    /**
     * Urdu as people say it: halves become ڈیڑھ / ڈھائی / ساڑھے
     * (2500 -> "ڈھائی ہزار", 150000 -> "ڈیڑھ لاکھ"), 1100-1900 are counted in
     * hundreds ("بارہ سو"), and 100 is "سو".
     */
    fun urduSpoken(n: Long): String {
        if (n == 100L) return urScale[0]
        if (n in 1100L..1900L && n % 100 == 0L && n != 1500L) return "${ur[(n / 100).toInt()]} ${urScale[0]}"
        // unit, scale index, largest whole count before the half
        val units = listOf(Triple(10_000_000L, 3, 99L), Triple(100_000L, 2, 99L), Triple(1_000L, 1, 99L), Triple(100L, 0, 9L))
        for ((unit, scale, maxWhole) in units) {
            val half = unit / 2
            if (n > unit && n % half == 0L && (n / half) % 2 == 1L) {
                val whole = n / unit
                if (whole <= maxWhole) return "${half(whole.toInt())} ${urScale[scale]}"
            }
        }
        return urdu(n)
    }

    private fun half(whole: Int): String = when (whole) {
        1 -> "ڈیڑھ"
        2 -> "ڈھائی"
        else -> "ساڑھے ${ur[whole]}"
    }

    private fun enBelowHundred(n: Int): String {
        if (n < 20) return enOnes[n]
        val tens = enTens[n / 10]
        val ones = n % 10
        return if (ones == 0) tens else "$tens-${enOnes[ones]}"
    }

    private fun spell(n: Long, belowHundred: (Int) -> String, scale: List<String>, zero: String): String {
        require(n >= 0) { "n must be non-negative" }
        if (n == 0L) return zero
        val parts = ArrayList<String>()
        var rest = n
        fun take(unit: Long, word: String) {
            if (rest >= unit) {
                val count = rest / unit
                rest %= unit
                val countWords = if (count < 100) belowHundred(count.toInt()) else spell(count, belowHundred, scale, zero)
                parts.add("$countWords $word")
            }
        }
        take(1_000_000_000L, scale[4])
        take(10_000_000L, scale[3])
        take(100_000L, scale[2])
        take(1_000L, scale[1])
        take(100L, scale[0])
        if (rest > 0) parts.add(belowHundred(rest.toInt()))
        return parts.joinToString(" ")
    }
}
