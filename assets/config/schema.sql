-- Schema used by the native Android pipeline (TransactionRepository.kt) when it
-- has to create the database before the Flutter UI ever ran. It must stay
-- identical in meaning to lib/data/app_database.dart; test/data/schema_parity_test.dart
-- verifies that. Statements are separated by ';' at line ends.
CREATE TABLE IF NOT EXISTS "transactions" ("id" INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, "counterparty" TEXT NULL, "amount_minor" INTEGER NOT NULL, "currency" TEXT NOT NULL DEFAULT 'PKR', "type" TEXT NOT NULL, "source_package" TEXT NOT NULL, "source_label" TEXT NOT NULL, "channel" TEXT NOT NULL, "timestamp_ms" INTEGER NOT NULL, "raw_text" TEXT NULL, "raw_hash" TEXT NOT NULL, "rule_id" TEXT NOT NULL, "announced" INTEGER NOT NULL DEFAULT 0 CHECK ("announced" IN (0, 1)));
CREATE TABLE IF NOT EXISTS "app_settings" ("key" TEXT NOT NULL, "value" TEXT NOT NULL, PRIMARY KEY ("key"));
CREATE TABLE IF NOT EXISTS "monitored_apps" ("package_name" TEXT NOT NULL, "label" TEXT NOT NULL, "enabled" INTEGER NOT NULL DEFAULT 1 CHECK ("enabled" IN (0, 1)), "builtin" INTEGER NOT NULL DEFAULT 0 CHECK ("builtin" IN (0, 1)), PRIMARY KEY ("package_name"));
CREATE INDEX IF NOT EXISTS "idx_transactions_timestamp" ON "transactions" ("timestamp_ms");
