package com.xhbtech.paymentalerts.summary

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import com.xhbtech.paymentalerts.MainActivity
import com.xhbtech.paymentalerts.R
import com.xhbtech.paymentalerts.data.MoneyReaderDatabase
import com.xhbtech.paymentalerts.data.TransactionRepository
import com.xhbtech.paymentalerts.parser.AmountUtils
import com.xhbtech.paymentalerts.pipeline.AppExecutors
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/** Totals of one day, read from the shared database. */
data class DayTotals(
    val receivedMinor: Long,
    val receivedCount: Int,
    val sentMinor: Long,
    val sentCount: Int,
) {
    val count get() = receivedCount + sentCount
    val netMinor get() = receivedMinor - sentMinor
}

/** Title and lines of the summary notification, in the app's language. */
data class SummaryText(val title: String, val short: String, val long: String, val date: String)

/**
 * Shortly after midnight, posts a notification with the previous day's
 * received, sent and net totals.
 *
 * Android 11 and older (or when exact alarms are allowed anyway) get an
 * exact alarm; newer versions an inexact one, which needs no special
 * permission but may come late while the phone sleeps. As a backup the
 * notification listener calls [checkDue] for every notification it sees,
 * so the summary also comes as soon as anything arrives after midnight.
 * Alarms are cleared by a reboot, an app update or a force-stop, so
 * [schedule] runs again on boot, when the listener connects and whenever
 * the app is opened. Each day is summarised at most once.
 */
object DailySummary {
    private const val TAG = "DailySummary"
    const val CHANNEL_ID = "daily_summary"
    private const val NOTIFICATION_ID = 7001
    private const val REQUEST_ALARM = 7001
    private const val PREFS = "daily_summary"
    private const val KEY_LAST_DAY = "last_day"

    /** Extra on the tap intent: start of the summarised day (ms). */
    const val EXTRA_HISTORY_DAY = "open_history_day_ms"

    /** Minutes after midnight when the summary is due. */
    private const val FIRE_MINUTE = 5

    /** Until this hour a missed summary (phone off at midnight) is still shown. */
    private const val LATE_LIMIT_HOUR = 12

    /** Schedules the next summary, or cancels it when the user turned it off. */
    fun schedule(context: Context) {
        val app = context.applicationContext
        AppExecutors.background.execute {
            try {
                scheduleNow(app)
            } catch (e: Exception) {
                Log.w(TAG, "schedule failed", e)
            }
        }
    }

    private fun scheduleNow(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pending = alarmIntent(context)
        if (!TransactionRepository(context).loadSettings().dailySummaryEnabled) {
            alarms.cancel(pending)
            return
        }
        val now = System.currentTimeMillis()
        val fireAt = nextFireTime(now, lastDay(context))
        val exact = Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()
        if (exact) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, fireAt, pending)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, fireAt, pending)
        }
        Log.i(TAG, "next summary at $fireAt (exact=$exact)")
    }

    /** Day key of the last [checkDue] that found nothing to do (in memory). */
    @Volatile
    private var checkedDay: String? = null

    /**
     * Backup for a late or lost alarm, called for every notification the
     * listener sees: posts yesterday's summary if it is due (after 00:05,
     * before noon) and was not shown yet. Cheap when there is nothing to do.
     */
    fun checkDue(context: Context) {
        val now = System.currentTimeMillis()
        val today = startOfDay(now)
        val todayKey = dayKey(today)
        if (checkedDay == todayKey) return
        val cal = Calendar.getInstance().apply { timeInMillis = now }
        val minutes = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        if (minutes < FIRE_MINUTE) return
        val yesterday = (today.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, -1) }
        if (lastDay(context) == dayKey(yesterday) || cal.get(Calendar.HOUR_OF_DAY) >= LATE_LIMIT_HOUR) {
            checkedDay = todayKey
            return
        }
        checkedDay = todayKey
        val app = context.applicationContext
        AppExecutors.background.execute { run(app) }
    }

    /**
     * Debug builds only (Settings button): posts yesterday's summary right
     * away, whatever was shown before. Returns false when notifications are
     * not allowed.
     */
    fun postTest(context: Context): Boolean {
        val settings = TransactionRepository(context).loadSettings()
        val yesterday = startOfDay(System.currentTimeMillis()).apply { add(Calendar.DAY_OF_MONTH, -1) }
        val start = yesterday.timeInMillis
        val end = (yesterday.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, 1) }.timeInMillis
        return post(context, start, totals(context, start, end), settings.appLanguageUrdu)
    }

    /**
     * Today at 00:05, or a minute from now when that time has passed but
     * yesterday's summary was not shown yet (before noon); otherwise
     * tomorrow at 00:05.
     */
    fun nextFireTime(nowMs: Long, lastDayKey: String?): Long {
        val today = startOfDay(nowMs)
        val todayFire = today.clone() as Calendar
        todayFire.add(Calendar.MINUTE, FIRE_MINUTE)
        val yesterday = (today.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, -1) }
        val hour = Calendar.getInstance().apply { timeInMillis = nowMs }.get(Calendar.HOUR_OF_DAY)
        if (lastDayKey != dayKey(yesterday) && hour < LATE_LIMIT_HOUR) {
            return maxOf(todayFire.timeInMillis, nowMs + 60_000L)
        }
        todayFire.add(Calendar.DAY_OF_MONTH, 1)
        return todayFire.timeInMillis
    }

    private val runLock = Any()

    /** Called by the alarm: summarises yesterday once, then schedules the next. */
    fun run(context: Context) = synchronized(runLock) {
        try {
            val repo = TransactionRepository(context)
            val settings = repo.loadSettings()
            val yesterday = startOfDay(System.currentTimeMillis()).apply { add(Calendar.DAY_OF_MONTH, -1) }
            val key = dayKey(yesterday)
            if (settings.dailySummaryEnabled && lastDay(context) != key) {
                val start = yesterday.timeInMillis
                val end = (yesterday.clone() as Calendar).apply { add(Calendar.DAY_OF_MONTH, 1) }.timeInMillis
                val totals = totals(context, start, end)
                // "No transactions" only once the app has recorded something,
                // not to a new user on their first day.
                if (totals.count > 0 || anyBefore(context, end)) {
                    post(context, start, totals, settings.appLanguageUrdu)
                }
                context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                    .edit().putString(KEY_LAST_DAY, key).apply()
            }
        } catch (e: Exception) {
            Log.w(TAG, "summary failed", e)
        } finally {
            scheduleNow(context)
        }
    }

    fun totals(context: Context, startMs: Long, endMs: Long): DayTotals {
        var rMinor = 0L
        var rCount = 0
        var sMinor = 0L
        var sCount = 0
        MoneyReaderDatabase.get(context).rawQuery(
            "SELECT type, COUNT(*), COALESCE(SUM(amount_minor), 0) FROM transactions " +
                "WHERE timestamp_ms >= ? AND timestamp_ms < ? GROUP BY type",
            arrayOf(startMs.toString(), endMs.toString()),
        ).use { c ->
            while (c.moveToNext()) {
                when (c.getString(0)) {
                    "received" -> { rCount = c.getInt(1); rMinor = c.getLong(2) }
                    "sent" -> { sCount = c.getInt(1); sMinor = c.getLong(2) }
                }
            }
        }
        return DayTotals(rMinor, rCount, sMinor, sCount)
    }

    private fun anyBefore(context: Context, endMs: Long): Boolean =
        MoneyReaderDatabase.get(context).rawQuery(
            "SELECT 1 FROM transactions WHERE timestamp_ms < ? LIMIT 1",
            arrayOf(endMs.toString()),
        ).use { it.moveToFirst() }

    fun text(dayStartMs: Long, t: DayTotals, urdu: Boolean): SummaryText {
        fun pkr(minor: Long) = "PKR " + AmountUtils.formatAmountMinor(minor)
        val net = (if (t.netMinor < 0) "−" else "") + pkr(kotlin.math.abs(t.netMinor))
        if (t.count == 0) {
            return if (urdu) {
                SummaryText(
                    title = "کل کا خلاصہ",
                    short = "کل کوئی لین دین نہیں ہوا",
                    long = "کل کوئی رقم موصول ہوئی نہ بھیجی گئی۔",
                    date = SimpleDateFormat("EEEE، d MMMM", Locale("ur", "PK")).format(dayStartMs),
                )
            } else {
                SummaryText(
                    title = "Yesterday's summary",
                    short = "No transactions yesterday",
                    long = "No money was received or sent yesterday.",
                    date = SimpleDateFormat("EEE, d MMM", Locale.ENGLISH).format(dayStartMs),
                )
            }
        }
        return if (urdu) {
            val date = SimpleDateFormat("EEEE، d MMMM", Locale("ur", "PK")).format(dayStartMs)
            SummaryText(
                title = "کل کا خلاصہ",
                short = "موصول ${pkr(t.receivedMinor)} · بھیجی گئی ${pkr(t.sentMinor)}",
                long = "موصول: ${pkr(t.receivedMinor)} (${t.receivedCount} لین دین)\n" +
                    "بھیجی گئی: ${pkr(t.sentMinor)} (${t.sentCount} لین دین)\n" +
                    "خالص: $net",
                date = date,
            )
        } else {
            fun n(c: Int) = if (c == 1) "1 transaction" else "$c transactions"
            val date = SimpleDateFormat("EEE, d MMM", Locale.ENGLISH).format(dayStartMs)
            SummaryText(
                title = "Yesterday's summary",
                short = "Received ${pkr(t.receivedMinor)} · Sent ${pkr(t.sentMinor)}",
                long = "Received: ${pkr(t.receivedMinor)} (${n(t.receivedCount)})\n" +
                    "Sent: ${pkr(t.sentMinor)} (${n(t.sentCount)})\n" +
                    "Net: $net",
                date = date,
            )
        }
    }

    private fun post(context: Context, dayStartMs: Long, totals: DayTotals, urdu: Boolean): Boolean {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            Log.i(TAG, "notifications not allowed; summary skipped")
            return false
        }
        val text = text(dayStartMs, totals, urdu)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    if (urdu) "روزانہ خلاصہ" else "Daily summary",
                    NotificationManager.IMPORTANCE_DEFAULT,
                ).apply {
                    description = if (urdu) "ہر رات پچھلے دن کی رقم کا خلاصہ" else "Yesterday's totals, every night after midnight"
                    setSound(null, null)
                },
            )
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).setDefaults(0)
        }
        val open = Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra(EXTRA_HISTORY_DAY, dayStartMs)
        val tap = PendingIntent.getActivity(
            context,
            NOTIFICATION_ID,
            open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val notification = builder
            .setSmallIcon(R.drawable.ic_stat_summary)
            .setContentTitle(text.title)
            .setContentText(text.short)
            .setSubText(text.date)
            .setStyle(Notification.BigTextStyle().bigText(text.long))
            .setContentIntent(tap)
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .build()
        manager.notify(NOTIFICATION_ID, notification)
        Log.i(TAG, "summary posted for $dayStartMs")
        return true
    }

    private fun alarmIntent(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context,
        REQUEST_ALARM,
        Intent(context, DailySummaryReceiver::class.java),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    private fun lastDay(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_LAST_DAY, null)

    private fun startOfDay(ms: Long): Calendar = Calendar.getInstance().apply {
        timeInMillis = ms
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }

    private fun dayKey(c: Calendar) =
        "%04d-%02d-%02d".format(c.get(Calendar.YEAR), c.get(Calendar.MONTH) + 1, c.get(Calendar.DAY_OF_MONTH))
}

/** Woken by the alarm shortly after midnight. */
class DailySummaryReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val app = context.applicationContext
        val done = goAsync()
        AppExecutors.background.execute {
            try {
                DailySummary.run(app)
            } finally {
                done.finish()
            }
        }
    }
}
