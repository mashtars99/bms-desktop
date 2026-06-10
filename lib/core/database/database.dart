/// Desktop database wrapper — manages a SQLCipher-encrypted SQLite connection.
///
/// Provides a simplified query API similar to asyncpg's interface
/// (query, queryOne, execute, transaction) for easy porting of the
/// Python backend service logic to Dart.
///
/// Database location (platform-specific):
///   macOS:   ~/Library/Application Support/com.bms.bmsDesktop/bms_data.db
///   Windows: %APPDATA%/com.bms.bmsDesktop/bms_data.db
///   Linux:   ~/.local/share/com.bms.bmsDesktop/bms_data.db
library;

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'schema.dart';
import 'migrations.dart';

/// Singleton wrapper around a SQLCipher-encrypted SQLite database.
///
/// Usage:
///   final db = DesktopDatabase();
///   await db.initialize(encryptionKey);
///   final rows = await db.query('SELECT * FROM parties WHERE business_id = ?', [id]);
///   db.close();
class DesktopDatabase {
  Database? _db;

  /// Whether the database is currently open and ready for queries.
  bool get isOpen => _db != null;

  /// The underlying sqflite [Database]. Throws if not initialized.
  Database get db {
    if (_db == null) {
      throw StateError(
        'DesktopDatabase not initialized. Call initialize() first.',
      );
    }
    return _db!;
  }

  /// Initializes (or opens) the encrypted database.
  ///
  /// [encryptionKey] is the SQLCipher passphrase used to encrypt/decrypt
  /// the database file. Must be the same key on every open.
  ///
  /// On first run, creates all BIAK tables via [DesktopSchema.createAll].
  /// On subsequent runs, applies any pending migrations via [DesktopMigrations].
  Future<void> initialize(String encryptionKey) async {
    // Initialize FFI for desktop platforms.
    sqfliteFfiInit();

    // Use the FFI database factory for desktop.
    final databaseFactory = databaseFactoryFfi;

    // Determine the platform-appropriate app data directory.
    final appDir = await getApplicationSupportDirectory();
    final dbPath = p.join(appDir.path, 'bms_data.db');

    // Ensure the directory exists.
    await Directory(p.dirname(dbPath)).create(recursive: true);

    // Open the database with SQLCipher encryption.
    _db = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: DesktopMigrations.currentVersion,
        onConfigure: (db) async {
          // Set the SQLCipher encryption key BEFORE any sqflite queries run.
          await db.execute("PRAGMA key = '$encryptionKey'");
          // Enable WAL mode for better concurrent read performance.
          await db.execute('PRAGMA journal_mode = WAL');
          // Enable foreign key enforcement.
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          // Create all BIAK tables.
          await DesktopSchema.createAll(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          await DesktopMigrations.migrate(db, oldVersion, newVersion);
        },
      ),
    );
  }

  // ── Query API ─────────────────────────────────────────────────────

  /// Execute a SELECT query, returns a list of row maps.
  /// Mirrors asyncpg's `conn.fetch(sql, *params)`.
  Future<List<Map<String, dynamic>>> query(
    String sql, [
    List<dynamic>? params,
  ]) async {
    return db.rawQuery(sql, params);
  }

  /// Execute a SELECT query, returns the first row or null.
  /// Mirrors asyncpg's `conn.fetchrow(sql, *params)`.
  Future<Map<String, dynamic>?> queryOne(
    String sql, [
    List<dynamic>? params,
  ]) async {
    final results = await db.rawQuery(sql, params);
    return results.isEmpty ? null : results.first;
  }

  /// Execute a single scalar query (e.g. `SELECT COUNT(*)`).
  /// Returns the first column of the first row, or null.
  Future<dynamic> queryScalar(String sql, [List<dynamic>? params]) async {
    final row = await queryOne(sql, params);
    return row?.values.first;
  }

  /// Execute an INSERT/UPDATE/DELETE statement.
  /// Returns the number of rows affected.
  Future<int> execute(String sql, [List<dynamic>? params]) async {
    return db.rawUpdate(sql, params);
  }

  /// Insert a row into a table using a map of column → value.
  /// Returns the last inserted rowid.
  Future<int> insert(String table, Map<String, dynamic> values) async {
    return db.insert(table, values);
  }

  /// Run a block inside a SQLite transaction.
  ///
  /// All operations within [action] are executed atomically.
  /// If [action] throws, the transaction is rolled back.
  /// Mirrors `async with conn.transaction():` from asyncpg.
  Future<T> transaction<T>(Future<T> Function() action) async {
    late T result;
    await db.transaction((txn) async {
      result = await action();
    });
    return result;
  }

  /// Close the database connection.
  void close() {
    _db?.close();
    _db = null;
  }
}
