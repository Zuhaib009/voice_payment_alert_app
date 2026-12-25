package com.xhbtech.paymentalerts

import android.content.Context
import android.content.Intent
import android.os.Bundle
import com.xhbtech.paymentalerts.bridge.NativeBridge
import com.xhbtech.paymentalerts.service.ListenerState
import com.xhbtech.paymentalerts.summary.DailySummary
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor

/**
 * Uses one Flutter engine for the whole life of the process.
 *
 * The notification listener keeps the process alive after the user closes
 * the app. By default each launch would then start a second Flutter engine
 * inside that surviving process, and on some phones that engine never drew
 * its first frame: the app stayed on the launch screen until it was
 * force-stopped. Reusing the first engine avoids that and makes reopening
 * instant (the UI is exactly as the user left it).
 */
class MainActivity : FlutterActivity() {
    private var bridge: NativeBridge? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // Not when Android recreates the activity with its old intent.
        if (savedInstanceState == null) takeSummaryTap(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        takeSummaryTap(intent)
    }

    /** A tap on the daily summary opens History on that day (read by the UI on resume). */
    private fun takeSummaryTap(intent: Intent?) {
        val day = intent?.getLongExtra(DailySummary.EXTRA_HISTORY_DAY, 0L) ?: 0L
        if (day > 0) {
            pendingHistoryDayMs = day
            intent?.removeExtra(DailySummary.EXTRA_HISTORY_DAY)
        }
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine = sharedEngine(context)

    /** Keep the engine (and the Dart UI) when this activity closes. */
    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        // Plugins were registered once when the shared engine was created;
        // only the activity-bound bridge is (re)attached here.
        super.configureFlutterEngine(flutterEngine)
        bridge = NativeBridge(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        // The engine outlives this activity: stop routing calls to it. Calls
        // made while no activity is open get MissingPluginException, which the
        // Dart bridge treats as "not available".
        bridge?.detach()
        bridge = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onResume() {
        super.onResume()
        // Opening the app is the only way back after a force-stop: make sure
        // the listener is bound again as soon as the user does so.
        if (ListenerState.hasAccess(this) && !ListenerState.connected) {
            ListenerState.requestRebind(this)
        }
        DailySummary.schedule(this)
    }

    companion object {
        private const val ENGINE_ID = "payment_alerts_main"

        /** Day (start, ms) to show in History after a summary tap; 0 when none. */
        @Volatile
        var pendingHistoryDayMs = 0L

        /** Created on first launch (not by the background service), then reused. */
        fun sharedEngine(context: Context): FlutterEngine {
            FlutterEngineCache.getInstance().get(ENGINE_ID)?.let { return it }
            // Registers all plugins automatically (GeneratedPluginRegistrant).
            val engine = FlutterEngine(context.applicationContext)
            engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
            FlutterEngineCache.getInstance().put(ENGINE_ID, engine)
            return engine
        }
    }
}
