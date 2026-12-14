package com.xhbtech.paymentalerts.bridge

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

/**
 * Pushes pipeline events to the Flutter UI when it is running. When no UI is
 * attached the events are simply dropped: the data is already in the database.
 */
object EventStream : EventChannel.StreamHandler {
    private val main = Handler(Looper.getMainLooper())

    @Volatile
    private var sink: EventChannel.EventSink? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    fun emitTransactionAdded(id: Long) = emit(mapOf("event" to "transaction_added", "id" to id))

    fun emitListenerStatus(connected: Boolean) = emit(mapOf("event" to "listener_status", "connected" to connected))

    private fun emit(event: Map<String, Any>) {
        main.post { sink?.success(event) }
    }
}
