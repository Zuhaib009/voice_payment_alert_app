package com.xhbtech.paymentalerts

import com.xhbtech.paymentalerts.parser.AmountUtils
import com.xhbtech.paymentalerts.parser.ParseOutcome
import com.xhbtech.paymentalerts.parser.ParsingConfig
import com.xhbtech.paymentalerts.parser.RejectReason
import com.xhbtech.paymentalerts.parser.TransactionParser
import com.xhbtech.paymentalerts.parser.TransactionType
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test

class TransactionParserTest {
    private val rulesJson = ProjectFiles.read("assets/config/parsing_rules.json")
    private val parser = TransactionParser(ParsingConfig.fromJson(rulesJson))

    /** Same fixtures as test/parsing/transaction_parser_test.dart. */
    @Test
    fun sharedFixtures() {
        val samples = JSONObject(ProjectFiles.read("test/fixtures/parser_samples.json")).getJSONArray("samples")
        val failures = mutableListOf<String>()
        for (i in 0 until samples.length()) {
            val s = samples.getJSONObject(i)
            val id = s.getString("id")
            val outcome = parser.parse(s.getString("text"), s.getString("source"))
            val expected = s.optJSONObject("expected")
            if (expected == null) {
                if (outcome is ParseOutcome.Success) failures += "$id: expected ignore, got ${outcome.transaction}"
                continue
            }
            if (outcome !is ParseOutcome.Success) {
                failures += "$id: rejected ${(outcome as ParseOutcome.Rejected).reason}"
                continue
            }
            val tx = outcome.transaction
            val expectedName = if (expected.isNull("name")) null else expected.getString("name")
            if (tx.amountMinor != expected.getLong("amountMinor") ||
                tx.counterparty != expectedName ||
                tx.type.wireName != expected.getString("type") ||
                tx.currency != "PKR"
            ) {
                failures += "$id: got $tx, expected $expected"
            }
        }
        if (failures.isNotEmpty()) fail(failures.joinToString("\n"))
        assertTrue(samples.length() > 30)
    }

    @Test
    fun smsSenders() {
        val senders = JSONObject(ProjectFiles.read("test/fixtures/parser_samples.json")).getJSONArray("smsSenders")
        for (i in 0 until senders.length()) {
            val c = senders.getJSONObject(i)
            assertEquals(c.getString("address"), c.getBoolean("ignored"), parser.isIgnoredSmsSender(c.getString("address")))
        }
    }

    @Test
    fun rejectReasons() {
        assertEquals(RejectReason.EMPTY, (parser.parse(" \n ", "sms") as ParseOutcome.Rejected).reason)
        assertEquals(RejectReason.SENSITIVE, (parser.parse("Your OTP is 1234", "sms") as ParseOutcome.Rejected).reason)
        assertEquals(
            RejectReason.NO_AMOUNT,
            (parser.parse("You have received money from Ali", "sms") as ParseOutcome.Rejected).reason,
        )
        assertEquals(
            RejectReason.INVALID_AMOUNT,
            (parser.parse("You have received Rs. 999999999999 from Ali", "sms") as ParseOutcome.Rejected).reason,
        )
    }

    @Test
    fun packageSpecificRule() {
        val json = JSONObject(rulesJson)
        val rules = json.getJSONArray("rules")
        val custom = JSONObject()
            .put("id", "acme_special")
            .put("sources", org.json.JSONArray().put("com.acme.bank"))
            .put("type", "received")
            .put("priority", 999)
            .put("pattern", "ACME IN {CUR}\\s*{AMOUNT} BY {NAME}")
        rules.put(custom)
        val p = TransactionParser(ParsingConfig.fromJson(json))
        val text = "ACME IN PKR 300 BY ZARA ALI"
        val hit = p.parse(text, "com.acme.bank") as ParseOutcome.Success
        assertEquals("acme_special", hit.transaction.ruleId)
        assertEquals("Zara Ali", hit.transaction.counterparty)
        assertTrue(p.parse(text, "com.other") is ParseOutcome.Rejected)
    }

    @Test
    fun amounts() {
        assertEquals(500000L, AmountUtils.parseAmountMinor("5,000"))
        assertEquals(15000050L, AmountUtils.parseAmountMinor("1,50,000.5"))
        assertEquals(9905L, AmountUtils.parseAmountMinor("99.05"))
        assertNull(AmountUtils.parseAmountMinor("abc"))
        assertEquals("5,000", AmountUtils.formatAmountMinor(500000))
        assertEquals("99.50", AmountUtils.formatAmountMinor(9950))
    }

    @Test
    fun typeInference() {
        assertEquals(TransactionType.RECEIVED, parser.inferType("Rs 5 transferred to your account"))
        assertEquals(TransactionType.SENT, parser.inferType("Rs 5 debited, later credited"))
    }
}
