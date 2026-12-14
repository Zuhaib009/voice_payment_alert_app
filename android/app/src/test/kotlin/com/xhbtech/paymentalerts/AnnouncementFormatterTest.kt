package com.xhbtech.paymentalerts

import com.xhbtech.paymentalerts.parser.TransactionType
import com.xhbtech.paymentalerts.speech.AnnouncementFormatter
import com.xhbtech.paymentalerts.speech.AnnouncementLanguage
import com.xhbtech.paymentalerts.speech.NumberWords
import com.xhbtech.paymentalerts.speech.UrduTransliterator
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Test

/** Same fixtures as test/speech/announcement_formatter_test.dart. */
class AnnouncementFormatterTest {
    private val fixtures = JSONObject(ProjectFiles.read("test/fixtures/announcement_samples.json"))
    private val urduNames = UrduTransliterator.fromJson(ProjectFiles.read("assets/config/urdu_names.json"))

    @Test
    fun numberWords() {
        val numbers = fixtures.getJSONArray("numbers")
        for (i in 0 until numbers.length()) {
            val c = numbers.getJSONObject(i)
            assertEquals(c.getString("en"), NumberWords.english(c.getLong("n")))
            assertEquals(c.getString("ur"), NumberWords.urdu(c.getLong("n")))
            assertEquals(c.getString("urSpoken"), NumberWords.urduSpoken(c.getLong("n")))
        }
    }

    @Test
    fun announcements() {
        val cases = fixtures.getJSONArray("announcements")
        for (i in 0 until cases.length()) {
            val c = cases.getJSONObject(i)
            val type = TransactionType.fromWire(c.getString("type"))!!
            val name = if (c.isNull("name")) null else c.getString("name")
            for (lang in AnnouncementLanguage.entries) {
                assertEquals(
                    c.getString(lang.code),
                    AnnouncementFormatter.format(lang, type, c.getLong("amountMinor"), name, urduNames),
                )
            }
        }
    }

    @Test
    fun transliteration() {
        val cases = fixtures.getJSONArray("transliteration")
        for (i in 0 until cases.length()) {
            val c = cases.getJSONObject(i)
            assertEquals(c.getString("out"), urduNames.transliterate(c.getString("in")))
        }
    }

    @Test
    fun languageFromTag() {
        assertEquals(AnnouncementLanguage.URDU, AnnouncementLanguage.fromTag("ur-PK"))
        assertEquals(AnnouncementLanguage.ENGLISH, AnnouncementLanguage.fromTag("en-US"))
        assertEquals(AnnouncementLanguage.ENGLISH, AnnouncementLanguage.fromTag(null))
    }
}
