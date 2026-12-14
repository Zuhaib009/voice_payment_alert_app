package com.xhbtech.paymentalerts.pipeline

import java.util.Calendar

/**
 * "Announce only between [start] and [end]" (minutes after midnight, local
 * time). Mirrors lib/processing/announcement_hours.dart.
 *
 * - start < end: same day, e.g. 09:00–22:00.
 * - start > end: overnight, e.g. 22:00–06:00.
 * - start == end: the whole day.
 */
object AnnouncementHours {
    fun isWithin(minuteOfDay: Int, start: Int, end: Int): Boolean = when {
        start == end -> true
        start < end -> minuteOfDay in start until end
        else -> minuteOfDay >= start || minuteOfDay < end
    }

    fun minuteOfDay(timeMs: Long): Int {
        val c = Calendar.getInstance().apply { timeInMillis = timeMs }
        return c.get(Calendar.HOUR_OF_DAY) * 60 + c.get(Calendar.MINUTE)
    }
}
