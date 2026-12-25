package com.xhbtech.paymentalerts.service

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import android.util.LruCache
import com.xhbtech.paymentalerts.pipeline.Channel
import com.xhbtech.paymentalerts.pipeline.IncomingMessage
import com.xhbtech.paymentalerts.pipeline.TransactionProcessor
import com.xhbtech.paymentalerts.summary.DailySummary

/**
 * Receives every posted notification once the user grants notification access.
 *
 * The system binds this service itself and keeps it bound while access is
 * granted: after the app is swiped away from recents, while the screen is
 * locked, and again after a reboot. That is what makes background detection
 * reliable without a permanent foreground service. A force-stop unbinds it
 * until the user opens the app again; Android allows no workaround.
 *
 * Notifications from apps the user did not select are dropped before their
 * text is read.
 */
class NotificationReaderService : NotificationListenerService() {

    /** Last processed content per notification key, to skip silent re-posts quickly. */
    private val lastTextByKey = LruCache<String, Int>(64)

    /** Messages already submitted (key + text), so a growing conversation only sends its new messages. */
    private val seenMessages = LruCache<String, Boolean>(512)

    override fun onListenerConnected() {
        super.onListenerConnected()
        Log.i(TAG, "Listener connected")
        ListenerState.onConnected(this)
        catchUp()
        // The process may be new (after a force-stop): re-arm the summary alarm.
        DailySummary.schedule(this)
    }

    /**
     * Notifications that arrived while the listener was not connected (just
     * after a reboot, an app update or a force-stop) are still in the drawer:
     * process the recent ones. Ones already handled are rejected as duplicates.
     */
    private fun catchUp() {
        val now = System.currentTimeMillis()
        val active = try {
            activeNotifications.orEmpty()
        } catch (e: Exception) {
            Log.w(TAG, "Could not read active notifications", e)
            return
        }
        active.filter { now - it.postTime in 0..CATCH_UP_WINDOW_MS }
            .sortedBy { it.postTime }
            .forEach { sbn ->
                try {
                    handle(sbn)
                } catch (e: Exception) {
                    Log.e(TAG, "Catch-up failed for ${sbn.packageName}", e)
                }
            }
    }

    override fun onListenerDisconnected() {
        super.onListenerDisconnected()
        Log.w(TAG, "Listener disconnected; requesting rebind")
        ListenerState.onDisconnected()
        ListenerState.requestRebind(this)
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        try {
            // Backup for the midnight alarm: any notification after midnight
            // can trigger yesterday's summary.
            DailySummary.checkDue(this)
        } catch (e: Exception) {
            Log.w(TAG, "Daily summary check failed", e)
        }
        try {
            handle(sbn)
        } catch (e: Exception) {
            // Never let one malformed notification crash the listener.
            Log.e(TAG, "Failed to handle notification from ${sbn.packageName}", e)
        }
    }

    private fun handle(sbn: StatusBarNotification) {
        if (sbn.packageName == packageName) return
        val processor = TransactionProcessor.get(this)
        if (!processor.isMonitored(sbn.packageName)) return

        val notification = sbn.notification ?: return
        if (notification.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        if (sbn.isOngoing) return

        val messages = NotificationText.extract(notification)
        if (messages.isEmpty()) return
        val signature = messages.hashCode()
        if (lastTextByKey.get(sbn.key) == signature) return
        lastTextByKey.put(sbn.key, signature)

        val now = System.currentTimeMillis()
        val postTime = sbn.postTime.takeIf { it > 0 } ?: now
        for (message in messages) {
            // A conversation notification still lists old messages: never
            // announce one that is clearly old, and send each message once.
            if (message.timeMs > 0 && now - message.timeMs > MAX_MESSAGE_AGE_MS) continue
            val seenKey = "${sbn.key}|${message.text}"
            if (seenMessages.get(seenKey) != null) continue
            seenMessages.put(seenKey, true)
            processor.submit(
                IncomingMessage(
                    channel = Channel.NOTIFICATION,
                    source = sbn.packageName,
                    text = message.text,
                    timestampMs = message.timeMs.takeIf { it > 0 } ?: postTime,
                ),
            )
        }
    }

    companion object {
        private const val TAG = "NotificationReader"

        /** How far back to look for missed notifications when the listener (re)connects. */
        private const val CATCH_UP_WINDOW_MS = 15L * 60 * 1000

        /** Messages older than this inside a conversation notification are not announced. */
        private const val MAX_MESSAGE_AGE_MS = 30L * 60 * 1000
    }
}
