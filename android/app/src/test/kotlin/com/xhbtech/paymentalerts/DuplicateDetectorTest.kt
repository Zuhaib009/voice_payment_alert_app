package com.xhbtech.paymentalerts

import com.xhbtech.paymentalerts.parser.TransactionType
import com.xhbtech.paymentalerts.pipeline.DuplicateCandidate
import com.xhbtech.paymentalerts.pipeline.DuplicateDetector
import com.xhbtech.paymentalerts.pipeline.TextHash
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class DuplicateDetectorTest {
    private fun c(
        source: String = "sms",
        amount: Long = 500000,
        name: String? = "Ahmed Khan",
        type: TransactionType = TransactionType.RECEIVED,
        t: Long = 0,
        hash: String = "h1",
    ) = DuplicateCandidate(type, amount, name, source, t, hash)

    private fun dup(candidate: DuplicateCandidate, recent: List<DuplicateCandidate>, enabled: Boolean = true) =
        DuplicateDetector.isDuplicate(candidate, recent, enabled, 5 * 60_000L)

    @Test
    fun smsAndNotificationForSameTransfer() {
        assertTrue(dup(c(source = "pk.com.telenor.phoenix", hash = "b", t = 30_000, name = "AHMED KHAN 0345"), listOf(c(hash = "a"))))
    }

    @Test
    fun unknownNameMatches() = assertTrue(dup(c(source = "x", hash = "b", name = null), listOf(c(hash = "a"))))

    @Test
    fun differentNameAmountTypeOrWindow() {
        assertFalse(dup(c(source = "x", hash = "b", name = "Sara Bibi"), listOf(c(hash = "a"))))
        assertFalse(dup(c(source = "x", hash = "b", amount = 1), listOf(c(hash = "a"))))
        assertFalse(dup(c(source = "x", hash = "b", type = TransactionType.SENT), listOf(c(hash = "a"))))
        assertFalse(dup(c(source = "x", hash = "b", t = 6 * 60_000L), listOf(c(hash = "a"))))
    }

    @Test
    fun twoRealTransfersFromSameAppAreKept() = assertFalse(dup(c(hash = "b", t = 1000), listOf(c(hash = "a"))))

    @Test
    fun identicalTextIsAlwaysDuplicate() {
        assertTrue(dup(c(t = 1000), listOf(c()), enabled = false))
        assertFalse(dup(c(source = "x", hash = "b"), listOf(c(hash = "a")), enabled = false))
    }

    @Test
    fun textHash() {
        assertEquals(TextHash.of("You  received\nRs 5"), TextHash.of("you received rs 5"))
        assertNotEquals(TextHash.of("a"), TextHash.of("b"))
        // Same algorithm as the Dart side (sha256 of normalised lower-case text).
        assertEquals("ca978112ca1bbdcafac231b39a23dc4da786eff8147c4e72b9807785afee48bb", TextHash.of("A"))
    }
}
