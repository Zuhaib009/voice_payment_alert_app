package com.xhbtech.paymentalerts

import com.xhbtech.paymentalerts.pipeline.AnnouncementHours
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class AnnouncementHoursTest {
    private fun t(h: Int, m: Int) = h * 60 + m

    @Test
    fun sameDayWindow() {
        assertFalse(AnnouncementHours.isWithin(t(8, 59), t(9, 0), t(22, 0)))
        assertTrue(AnnouncementHours.isWithin(t(9, 0), t(9, 0), t(22, 0)))
        assertFalse(AnnouncementHours.isWithin(t(22, 0), t(9, 0), t(22, 0)))
    }

    @Test
    fun overnightWindow() {
        assertTrue(AnnouncementHours.isWithin(t(23, 30), t(22, 0), t(6, 0)))
        assertTrue(AnnouncementHours.isWithin(t(2, 0), t(22, 0), t(6, 0)))
        assertFalse(AnnouncementHours.isWithin(t(12, 0), t(22, 0), t(6, 0)))
    }

    @Test
    fun equalTimesMeanAllDay() {
        assertTrue(AnnouncementHours.isWithin(t(3, 0), t(9, 0), t(9, 0)))
    }
}
