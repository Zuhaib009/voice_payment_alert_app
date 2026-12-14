package com.xhbtech.paymentalerts

import com.xhbtech.paymentalerts.speech.AnnouncementQueue
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AnnouncementQueueTest {
    @Test
    fun simultaneousItemsAreSpokenOneAtATimeInArrivalOrder() {
        val q = AnnouncementQueue<String>()
        q.add("first")
        q.add("second")
        q.add("third")

        assertEquals("first", q.startNext())
        // Nothing else may start while the first is still speaking.
        assertNull(q.startNext())
        q.add("fourth")
        assertNull(q.startNext())

        val spoken = mutableListOf("first")
        assertTrue(q.complete("first"))
        while (true) {
            val next = q.startNext() ?: break
            assertNull(q.startNext())
            spoken += next
            assertTrue(q.complete(next))
        }
        assertEquals(listOf("first", "second", "third", "fourth"), spoken)
        assertTrue(q.isIdle)
    }

    @Test
    fun lateOrDuplicateCompletionDoesNotSkipTheNextItem() {
        val q = AnnouncementQueue<String>()
        q.add("a")
        q.add("b")
        assertEquals("a", q.startNext())
        assertTrue(q.complete("a"))
        assertEquals("b", q.startNext())
        // A second "done" for "a" (e.g. after a timeout) must not end "b".
        assertFalse(q.complete("a"))
        assertEquals("b", q.active)
    }

    @Test
    fun clearPendingKeepsTheActiveItem() {
        val q = AnnouncementQueue<String>()
        listOf("a", "b", "c").forEach(q::add)
        q.startNext()
        assertEquals(listOf("b", "c"), q.clearPending())
        assertEquals("a", q.active)
        assertFalse(q.isIdle)
    }
}
