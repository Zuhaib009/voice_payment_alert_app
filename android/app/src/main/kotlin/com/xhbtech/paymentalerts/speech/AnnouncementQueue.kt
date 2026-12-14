package com.xhbtech.paymentalerts.speech

/**
 * Strictly serial queue: at most one announcement is active at a time, and
 * the next one is handed out only after the active one is [complete]d.
 * Order is first in, first out, however close together items arrive.
 *
 * Not thread-safe: SpeechService uses it on the main thread only. Kept free
 * of Android classes so it can be unit-tested on the JVM.
 */
class AnnouncementQueue<T : Any> {
    private val pending = ArrayDeque<T>()

    /** The announcement currently being spoken, if any. */
    var active: T? = null
        private set

    val isIdle: Boolean get() = active == null && pending.isEmpty()
    val pendingCount: Int get() = pending.size

    fun add(item: T) {
        pending.addLast(item)
    }

    /**
     * Makes the oldest waiting item active and returns it, or null when one is
     * already active or nothing is waiting.
     */
    fun startNext(): T? {
        if (active != null) return null
        return pending.removeFirstOrNull()?.also { active = it }
    }

    /** Ends [item]. False (and no change) if it is not the active item. */
    fun complete(item: T): Boolean {
        if (active !== item) return false
        active = null
        return true
    }

    /** Removes and returns everything that has not started yet. */
    fun clearPending(): List<T> = pending.toList().also { pending.clear() }
}
