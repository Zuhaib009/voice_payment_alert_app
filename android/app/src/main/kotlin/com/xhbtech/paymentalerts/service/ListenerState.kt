package com.xhbtech.paymentalerts.service

import android.content.ComponentName
import android.content.Context
import android.app.NotificationManager
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import android.service.notification.NotificationListenerService
import android.util.Log
import com.xhbtech.paymentalerts.bridge.EventStream

/** Health of the notification listener binding. */
object ListenerState {
    private const val TAG = "ListenerState"
    private const val PREFS = "listener_state"
    private const val KEY_LAST_CONNECTED = "last_connected_ms"

    /** True only while the system has the listener bound in this process. */
    @Volatile
    var connected: Boolean = false
        private set

    fun component(context: Context) = ComponentName(context, NotificationReaderService::class.java)

    fun hasAccess(context: Context): Boolean {
        val component = component(context)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            return nm.isNotificationListenerAccessGranted(component)
        }
        val enabled = Settings.Secure.getString(context.contentResolver, "enabled_notification_listeners").orEmpty()
        return enabled.split(':').any { ComponentName.unflattenFromString(it) == component }
    }

    fun lastConnectedMs(context: Context): Long =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getLong(KEY_LAST_CONNECTED, 0L)

    fun onConnected(context: Context) {
        connected = true
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putLong(KEY_LAST_CONNECTED, System.currentTimeMillis()).apply()
        EventStream.emitListenerStatus(true)
    }

    fun onDisconnected() {
        connected = false
        EventStream.emitListenerStatus(false)
    }

    /**
     * Asks the system to bind the listener again (after a disconnect, an update
     * or a reboot). If that is not enough, toggling the component's enabled
     * state makes the system notice it again. Does nothing without access.
     */
    fun requestRebind(context: Context, forceToggle: Boolean = false): Boolean {
        if (!hasAccess(context)) return false
        val component = component(context)
        try {
            if (forceToggle) {
                val pm = context.packageManager
                pm.setComponentEnabledSetting(component, PackageManager.COMPONENT_ENABLED_STATE_DISABLED, PackageManager.DONT_KILL_APP)
                pm.setComponentEnabledSetting(component, PackageManager.COMPONENT_ENABLED_STATE_ENABLED, PackageManager.DONT_KILL_APP)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                NotificationListenerService.requestRebind(component)
            }
            return true
        } catch (e: Exception) {
            Log.w(TAG, "Rebind request failed", e)
            return false
        }
    }
}
