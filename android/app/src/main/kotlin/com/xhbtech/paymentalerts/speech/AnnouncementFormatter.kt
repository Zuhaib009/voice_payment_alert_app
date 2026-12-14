package com.xhbtech.paymentalerts.speech

import com.xhbtech.paymentalerts.parser.TransactionType

enum class AnnouncementLanguage(val code: String, val language: String, val country: String) {
    ENGLISH("en", "en", "US"),
    URDU("ur", "ur", "PK");

    companion object {
        fun fromCode(code: String?): AnnouncementLanguage = if (code == "ur") URDU else ENGLISH

        /** Accepts "ur", "ur-PK", "en-US", ... */
        fun fromTag(tag: String?): AnnouncementLanguage = fromCode(tag?.substringBefore('-'))
    }
}

/** Builds the spoken sentence. Mirrors lib/speech/announcement_formatter.dart. */
object AnnouncementFormatter {

    /** [urduNames] writes the counterparty in Urdu script in Urdu sentences. */
    fun format(
        language: AnnouncementLanguage,
        type: TransactionType,
        amountMinor: Long,
        counterparty: String?,
        urduNames: UrduTransliterator? = null,
    ): String {
        val name = counterparty?.trim()?.takeIf { it.isNotEmpty() }
        if (language == AnnouncementLanguage.ENGLISH) return english(type, amountMinor, name)
        val urduName = name?.let { (urduNames?.transliterate(it) ?: it).trim() }?.takeIf { it.isNotEmpty() }
        return urdu(type, amountMinor, urduName)
    }

    fun englishAmount(amountMinor: Long): String {
        val rupees = amountMinor / 100
        val paisa = amountMinor % 100
        val rupeeWords = "${NumberWords.english(rupees)} ${if (rupees == 1L) "rupee" else "rupees"}"
        if (paisa == 0L) return rupeeWords
        val paisaWords = "${NumberWords.english(paisa)} paisa"
        return if (rupees == 0L) paisaWords else "$rupeeWords and $paisaWords"
    }

    fun urduAmount(amountMinor: Long): String {
        val rupees = amountMinor / 100
        val paisa = amountMinor % 100
        val rupeeWords = "${NumberWords.urduSpoken(rupees)} ${if (rupees == 1L) "روپیہ" else "روپے"}"
        if (paisa == 0L) return rupeeWords
        val paisaWords = "${NumberWords.urdu(paisa)} پیسے"
        return if (rupees == 0L) paisaWords else "$rupeeWords اور $paisaWords"
    }

    private fun english(type: TransactionType, amountMinor: Long, name: String?): String {
        val amount = englishAmount(amountMinor)
        return when (type) {
            TransactionType.RECEIVED -> if (name == null) "You have received $amount." else "You have received $amount from $name."
            TransactionType.SENT -> if (name == null) "You have sent $amount." else "You have sent $amount to $name."
        }
    }

    /** Everyday spoken Urdu: "احمد خان نے آپ کو ڈھائی ہزار روپے بھیجے ہیں۔" */
    private fun urdu(type: TransactionType, amountMinor: Long, name: String?): String {
        val amount = urduAmount(amountMinor)
        val singular = amountMinor == 100L
        val sentVerb = if (singular) "بھیجا ہے" else "بھیجے ہیں"
        return when (type) {
            TransactionType.RECEIVED ->
                if (name != null) "$name نے آپ کو $amount $sentVerb۔"
                else "آپ کو $amount ${if (singular) "موصول ہوا ہے" else "موصول ہوئے ہیں"}۔"
            TransactionType.SENT ->
                if (name == null) "آپ نے $amount $sentVerb۔" else "آپ نے $name کو $amount $sentVerb۔"
        }
    }
}
