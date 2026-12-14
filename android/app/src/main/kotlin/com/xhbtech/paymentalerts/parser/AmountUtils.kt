package com.xhbtech.paymentalerts.parser

object AmountUtils {
    private val plainDecimal = Regex("^(\\d+)(?:\\.(\\d{1,2}))?$")

    /** "1,50,000.5" -> 15000050 (paisa). Integer arithmetic only. */
    fun parseAmountMinor(raw: String?): Long? {
        if (raw == null) return null
        val match = plainDecimal.find(raw.replace(",", "").trim()) ?: return null
        val whole = match.groupValues[1].toLongOrNull() ?: return null
        if (whole > Long.MAX_VALUE / 100 - 100) return null
        val fraction = match.groupValues[2].padEnd(2, '0')
        return whole * 100 + fraction.toLong()
    }

    /** 500000 -> "5,000", 9950 -> "99.50". */
    fun formatAmountMinor(amountMinor: Long): String {
        val whole = (amountMinor / 100).toString()
        val paisa = amountMinor % 100
        val grouped = StringBuilder()
        whole.forEachIndexed { i, c ->
            if (i > 0 && (whole.length - i) % 3 == 0) grouped.append(',')
            grouped.append(c)
        }
        if (paisa != 0L) grouped.append('.').append(paisa.toString().padStart(2, '0'))
        return grouped.toString()
    }
}
