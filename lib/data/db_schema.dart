/// Names shared with the native Android side (TransactionRepository.kt).
///
/// On Android the Kotlin background pipeline writes into the same SQLite file
/// that Drift reads. Both sides go through the Android framework SQLite
/// library (Drift uses the sqflite executor), so the file is never opened by
/// two different SQLite builds in one process.
abstract final class DbSchema {
  static const String fileName = 'money_reader.db';
  static const int version = 1;

  static const String transactions = 'transactions';
  static const String settings = 'app_settings';
  static const String monitoredApps = 'monitored_apps';
}
