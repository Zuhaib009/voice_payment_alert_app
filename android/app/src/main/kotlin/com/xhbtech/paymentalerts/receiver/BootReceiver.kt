package com.xhbtech.paymentalerts.receiver

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import com.xhbtech.paymentalerts.service.ListenerState

/**
 * After a reboot or an app update the system rebinds enabled notification
 * listeners on its own; this receiver only nudges it in case the binding was
 * lost, so detection resumes without the user opening the app. It starts no
 * service and schedules no work.
 */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED -> {
                val requested = ListenerState.requestRebind(context)
                Log.i(TAG, "${intent.action}: listener rebind requested=$requested")
            }
        }
    }

    companion object {
        private const val TAG = "BootReceiver"
    }
}
