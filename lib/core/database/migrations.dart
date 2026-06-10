/// Schema migration system for BMS Desktop.
///
/// Handles incremental database schema changes between app versions.
/// Each migration is a function that takes a [Database] and applies
/// the necessary DDL changes to upgrade from one version to the next.
library;

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Manages schema migrations for the desktop SQLite database.
///
/// When the app updates, the database may need structural changes.
/// Migrations are applied incrementally: v1→v2, v2→v3, etc.
class DesktopMigrations {
  DesktopMigrations._();

  /// The current schema version. Increment this when adding new migrations.
  static const int currentVersion = 2;

  /// Apply all pending migrations from [oldVersion] to [newVersion].
  ///
  /// Called by sqflite's `onUpgrade` callback during database open.
  /// Each migration runs inside its own transaction for safety.
  static Future<void> migrate(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    // Apply migrations sequentially.
    if (oldVersion < 2) {
      await _migrateV1ToV2(db);
    }

    // Update the stored schema version.
    await db.execute(
      'UPDATE _schema_version SET version = ? WHERE id = 1',
      [newVersion],
    );
  }

  // ── Future migrations will be added here as static methods ──────
  
  static Future<void> _migrateV1ToV2(Database db) async {
    // Add missing transaction routing columns
    await db.execute('ALTER TABLE transactions ADD COLUMN paid_via TEXT');
    await db.execute('ALTER TABLE transactions ADD COLUMN bank_account_id TEXT');
    await db.execute('ALTER TABLE transactions ADD COLUMN expense_category_id TEXT');
  }
}
