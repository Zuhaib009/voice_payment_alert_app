package com.xhbtech.paymentalerts.data

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.util.Log

/**
 * Process-wide handle to the SQLite file shared with the Flutter UI.
 *
 * Flutter reads the same file through Drift's sqflite executor, which also
 * uses the Android framework SQLite library, so there is exactly one SQLite
 * implementation in the process (two different builds touching one file can
 * corrupt it). WAL mode lets this writer and the UI reader run concurrently;
 * the framework's busy timeout handles the rare write/write overlap.
 */
object MoneyReaderDatabase {
    const val FILE_NAME = "money_reader.db"
    private const val TAG = "MoneyReaderDb"
    private const val SCHEMA_ASSET = "flutter_assets/assets/config/schema.sql"

    @Volatile
    private var database: SQLiteDatabase? = null

    fun get(context: Context): SQLiteDatabase {
        database?.takeIf { it.isOpen }?.let { return it }
        synchronized(this) {
            database?.takeIf { it.isOpen }?.let { return it }
            val file = context.getDatabasePath(FILE_NAME)
            file.parentFile?.mkdirs()
            val db = SQLiteDatabase.openDatabase(
                file.path,
                null,
                SQLiteDatabase.OPEN_READWRITE or
                    SQLiteDatabase.CREATE_IF_NECESSARY or
                    SQLiteDatabase.ENABLE_WRITE_AHEAD_LOGGING,
            )
            ensureSchema(context, db)
            database = db
            return db
        }
    }

    /**
     * Creates the tables if the background pipeline runs before the UI ever
     * did. Uses CREATE ... IF NOT EXISTS and leaves user_version untouched so
     * Drift's own migration logic stays in charge.
     */
    private fun ensureSchema(context: Context, db: SQLiteDatabase) {
        try {
            val sql = context.assets.open(SCHEMA_ASSET).bufferedReader().use { it.readText() }
            val statements = sql.lineSequence()
                .filterNot { it.trimStart().startsWith("--") }
                .joinToString("\n")
                .split(Regex(";\\s*(\\n|$)"))
                .map { it.trim() }
                .filter { it.isNotEmpty() }
            db.beginTransaction()
            try {
                statements.forEach(db::execSQL)
                db.setTransactionSuccessful()
            } finally {
                db.endTransaction()
            }
        } catch (e: Exception) {
            Log.e(TAG, "Could not ensure schema", e)
        }
    }
}
