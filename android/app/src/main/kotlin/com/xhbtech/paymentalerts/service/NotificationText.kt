package com.xhbtech.paymentalerts.service

import android.app.Notification
import android.os.Build
import android.os.Bundle
import android.os.Parcelable

/** One message found in a notification. [timeMs] is 0 when the notification gives none. */
data class NotificationMessage(val text: String, val timeMs: Long = 0L)

/**
 * Extracts readable text from a notification's standard extras.
 *
 * How a notification is *shown* (lock screen, heads-up pop-up, status bar,
 * notification drawer, silent/minimised, Do Not Disturb, "hide sensitive
 * content" on the lock screen) does not matter: the listener always receives
 * the full notification. What matters is its *style*, handled here:
 *
 * - MessagingStyle (Google Messages, Samsung Messages, chat-like bank apps):
 *   every message in the conversation, with its own time.
 * - InboxStyle ("3 new messages" with one line each): every line.
 * - BigTextStyle / plain: title + big text (or text).
 * - Fallbacks: big title, ticker text (some apps with custom layouts only fill these).
 */
object NotificationText {

    fun extract(notification: Notification): List<NotificationMessage> {
        val extras = notification.extras ?: Bundle.EMPTY
        val title = (extras.getCharSequence(Notification.EXTRA_TITLE_BIG)
            ?: extras.getCharSequence(Notification.EXTRA_TITLE))?.toString()?.trim().orEmpty()

        messagingStyle(extras).takeIf { it.isNotEmpty() }?.let { return it }

        val lines = extras.getCharSequenceArray(Notification.EXTRA_TEXT_LINES)
            ?.mapNotNull { it?.toString()?.trim()?.takeIf(String::isNotEmpty) }
            .orEmpty()
        if (lines.isNotEmpty()) return lines.map { NotificationMessage(it) }

        val body = (
            extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
                ?: extras.getCharSequence(Notification.EXTRA_TEXT)
                ?: notification.tickerText
            )?.toString()?.trim().orEmpty()
        val combined = when {
            body.isEmpty() -> title
            title.isEmpty() || body.contains(title, ignoreCase = true) -> body
            else -> "${title.trimEnd('.', ':')}. $body"
        }
        return if (combined.isBlank()) emptyList() else listOf(NotificationMessage(combined))
    }

    private fun messagingStyle(extras: Bundle): List<NotificationMessage> {
        val messages: Array<out Parcelable>? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            extras.getParcelableArray(Notification.EXTRA_MESSAGES, Parcelable::class.java)
        } else {
            @Suppress("DEPRECATION")
            extras.getParcelableArray(Notification.EXTRA_MESSAGES)
        }
        return messages.orEmpty().mapNotNull { item ->
            val bundle = item as? Bundle ?: return@mapNotNull null
            val text = bundle.getCharSequence("text")?.toString()?.trim()?.takeIf(String::isNotEmpty)
                ?: return@mapNotNull null
            NotificationMessage(text, bundle.getLong("time", 0L))
        }
    }
}
