package com.xhbtech.paymentalerts.data

import android.content.ContentValues
import android.content.Context
import com.xhbtech.paymentalerts.parser.TransactionType
import com.xhbtech.paymentalerts.pipeline.DuplicateCandidate

/** A transaction ready to be stored. Column names mirror lib/data/app_database.dart. */
data class NewTransaction(
    val counterparty: String?,
    val amountMinor: Long,
    val currency: String,
    val type: TransactionType,
    val sourcePackage: String,
    val sourceLabel: String,
    val channel: String,
    val timestampMs: Long,
    val rawText: String?,
    val rawHash: String,
    val ruleId: String,
    val announced: Boolean,
)

data class MonitoredApp(val packageName: String, val label: String)

/** Native access to the shared database, used by the background pipeline. */
class TransactionRepository(context: Context) {
    private val appContext = context.applicationContext
    private val db get() = MoneyReaderDatabase.get(appContext)

    fun loadSettings(): NativeSettings {
        val values = HashMap<String, String>()
        db.rawQuery("SELECT \"key\", \"value\" FROM app_settings", null).use { c ->
            while (c.moveToNext()) values[c.getString(0)] = c.getString(1)
        }
        return NativeSettings(values)
    }

    /** Enabled apps, or null when the user has never configured any (table empty). */
    fun loadMonitoredApps(): List<MonitoredApp>? {
        var total = 0
        val enabled = ArrayList<MonitoredApp>()
        db.rawQuery("SELECT package_name, label, enabled FROM monitored_apps", null).use { c ->
            while (c.moveToNext()) {
                total++
                if (c.getInt(2) != 0) enabled += MonitoredApp(c.getString(0), c.getString(1))
            }
        }
        return if (total == 0) null else enabled
    }

    fun recentCandidates(sinceMs: Long): List<DuplicateCandidate> {
        val result = ArrayList<DuplicateCandidate>()
        db.rawQuery(
            "SELECT type, amount_minor, counterparty, source_package, timestamp_ms, raw_hash " +
                "FROM transactions WHERE timestamp_ms >= ? ORDER BY timestamp_ms DESC LIMIT 500",
            arrayOf(sinceMs.toString()),
        ).use { c ->
            while (c.moveToNext()) {
                val type = TransactionType.fromWire(c.getString(0)) ?: continue
                result += DuplicateCandidate(
                    type = type,
                    amountMinor = c.getLong(1),
                    counterparty = if (c.isNull(2)) null else c.getString(2),
                    sourcePackage = c.getString(3),
                    timestampMs = c.getLong(4),
                    rawHash = c.getString(5),
                )
            }
        }
        return result
    }

    fun insert(tx: NewTransaction): Long {
        val values = ContentValues().apply {
            put("counterparty", tx.counterparty)
            put("amount_minor", tx.amountMinor)
            put("currency", tx.currency)
            put("type", tx.type.wireName)
            put("source_package", tx.sourcePackage)
            put("source_label", tx.sourceLabel)
            put("channel", tx.channel)
            put("timestamp_ms", tx.timestampMs)
            put("raw_text", tx.rawText)
            put("raw_hash", tx.rawHash)
            put("rule_id", tx.ruleId)
            put("announced", if (tx.announced) 1 else 0)
        }
        return db.insertOrThrow("transactions", null, values)
    }

    fun applyRetention(retentionDays: Int, nowMs: Long = System.currentTimeMillis()) {
        if (retentionDays <= 0) return
        val cutoff = nowMs - retentionDays * 24L * 60 * 60 * 1000
        db.delete("transactions", "timestamp_ms < ?", arrayOf(cutoff.toString()))
    }
}
