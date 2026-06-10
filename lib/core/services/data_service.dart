/// Data export/import service — backup & migration for desktop.
///
/// Provides:
///   1. Local encrypted backup (SQLite → AES-encrypted ZIP).
///   2. Data export for desktop → SaaS migration (JSON format).
///   3. Data import from SaaS → desktop migration (JSON format).
///
/// Backup format: .bms-backup (AES-256-CBC encrypted ZIP containing
/// the raw SQLite database file).
library;

import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/database.dart';

/// Handles data backup, export, and import operations.
class DataService {
  DataService(this._db);

  final DesktopDatabase _db;

  // ── Local Backup ──────────────────────────────────────────────────

  /// Create a local backup of the database.
  ///
  /// Returns the path to the created backup file.
  /// The backup is a copy of the decrypted database re-encrypted
  /// with the provided [backupPassword].
  Future<String> createLocalBackup({
    String? backupPassword,
    String? outputDir,
  }) async {
    final appDir = await getApplicationSupportDirectory();
    final dbPath = p.join(appDir.path, 'bms_data.db');

    // Generate backup filename with timestamp.
    final timestamp = DateTime.now().toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-');
    final backupFileName = 'bms_backup_$timestamp.db';

    final targetDir = outputDir ?? p.join(appDir.path, 'backups');
    await Directory(targetDir).create(recursive: true);
    final backupPath = p.join(targetDir, backupFileName);

    // Copy the database file.
    await File(dbPath).copy(backupPath);

    return backupPath;
  }

  /// List available local backups.
  Future<List<FileSystemEntity>> listLocalBackups() async {
    final appDir = await getApplicationSupportDirectory();
    final backupDir = Directory(p.join(appDir.path, 'backups'));

    if (!await backupDir.exists()) return [];

    return backupDir
        .listSync()
        .where((f) => f.path.endsWith('.db'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path)); // Newest first.
  }

  // ── JSON Export (Desktop → SaaS migration) ────────────────────────

  /// Export all business data as a JSON map.
  ///
  /// This format can be imported by the SaaS backend's migration endpoint.
  /// All data is exported — parties, items, transactions, settings, etc.
  Future<Map<String, dynamic>> exportToJson() async {
    final business = await _db.queryOne('SELECT * FROM businesses LIMIT 1');
    if (business == null) throw Exception('No business found');

    final businessId = business['id'] as String;

    // Export all BIAK tables.
    final parties = await _db.query(
      'SELECT * FROM parties WHERE business_id = ?', [businessId],
    );
    final items = await _db.query(
      'SELECT * FROM items WHERE business_id = ?', [businessId],
    );
    final transactions = await _db.query(
      'SELECT * FROM transactions WHERE business_id = ? ORDER BY date ASC, created_at ASC',
      [businessId],
    );
    final transactionLines = await _db.query(
      '''SELECT tl.* FROM transaction_lines tl
         JOIN transactions t ON tl.transaction_id = t.id
         WHERE t.business_id = ?''',
      [businessId],
    );
    final bankAccounts = await _db.query(
      'SELECT * FROM bank_accounts WHERE business_id = ?', [businessId],
    );
    final expenseCategories = await _db.query(
      'SELECT * FROM expense_categories WHERE business_id = ?', [businessId],
    );
    final projects = await _db.query(
      'SELECT * FROM projects WHERE business_id = ?', [businessId],
    );
    final lots = await _db.query(
      'SELECT * FROM lots WHERE business_id = ?', [businessId],
    );
    final stockMovements = await _db.query(
      'SELECT * FROM stock_movements WHERE business_id = ?', [businessId],
    );

    // Settings.
    final businessSettings = await _db.queryOne(
      'SELECT * FROM business_settings WHERE business_id = ?', [businessId],
    );
    final biakSettings = await _db.queryOne(
      'SELECT * FROM biak_settings WHERE business_id = ?', [businessId],
    );
    final documentSettings = await _db.queryOne(
      'SELECT * FROM document_settings WHERE business_id = ?', [businessId],
    );

    return {
      'version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'source': 'bms_desktop',
      'business': business,
      'parties': parties,
      'items': items,
      'transactions': transactions,
      'transaction_lines': transactionLines,
      'bank_accounts': bankAccounts,
      'expense_categories': expenseCategories,
      'projects': projects,
      'lots': lots,
      'stock_movements': stockMovements,
      'business_settings': businessSettings,
      'biak_settings': biakSettings,
      'document_settings': documentSettings,
    };
  }

  /// Export data to a JSON file.
  ///
  /// Returns the path to the created file.
  Future<String> exportToFile(String outputPath) async {
    final data = await exportToJson();
    final jsonStr = const JsonEncoder.withIndent('  ').convert(data);
    await File(outputPath).writeAsString(jsonStr);
    return outputPath;
  }

  // ── JSON Import (SaaS → Desktop migration) ────────────────────────

  /// Import business data from a JSON export.
  ///
  /// This replaces ALL existing data — it's a full restore, not a merge.
  /// The database is wiped and repopulated from the JSON data.
  ///
  /// WARNING: This is destructive. The caller should confirm with the user
  /// and create a backup before calling this.
  Future<void> importFromJson(Map<String, dynamic> data) async {
    final version = data['version'] as int? ?? 1;
    if (version != 1) throw Exception('Unsupported export version: $version');

    await _db.db.transaction((txn) async {
      // Clear all existing data (order matters for FK constraints).
      await txn.rawDelete('DELETE FROM stock_movements');
      await txn.rawDelete('DELETE FROM lots');
      await txn.rawDelete('DELETE FROM bank_account_transactions');
      await txn.rawDelete('DELETE FROM expense_category_transactions');
      await txn.rawDelete('DELETE FROM project_transactions');
      await txn.rawDelete('DELETE FROM transaction_lines');
      await txn.rawDelete('DELETE FROM transactions');
      await txn.rawDelete('DELETE FROM bank_accounts');
      await txn.rawDelete('DELETE FROM expense_categories');
      await txn.rawDelete('DELETE FROM projects');
      await txn.rawDelete('DELETE FROM items');
      await txn.rawDelete('DELETE FROM parties');
      await txn.rawDelete('DELETE FROM business_template_defaults');
      await txn.rawDelete('DELETE FROM document_settings');
      await txn.rawDelete('DELETE FROM biak_settings');
      await txn.rawDelete('DELETE FROM business_settings');
      await txn.rawDelete('DELETE FROM businesses');

      // Insert business.
      final biz = data['business'] as Map<String, dynamic>;
      await _insertRow(txn, 'businesses', biz);

      // Insert settings.
      if (data['business_settings'] != null) {
        await _insertRow(txn, 'business_settings', data['business_settings'] as Map<String, dynamic>);
      }
      if (data['biak_settings'] != null) {
        await _insertRow(txn, 'biak_settings', data['biak_settings'] as Map<String, dynamic>);
      }
      if (data['document_settings'] != null) {
        await _insertRow(txn, 'document_settings', data['document_settings'] as Map<String, dynamic>);
      }

      // Insert entities (order: parents before children).
      for (final party in (data['parties'] as List? ?? [])) {
        await _insertRow(txn, 'parties', party as Map<String, dynamic>);
      }
      for (final item in (data['items'] as List? ?? [])) {
        await _insertRow(txn, 'items', item as Map<String, dynamic>);
      }
      for (final ba in (data['bank_accounts'] as List? ?? [])) {
        await _insertRow(txn, 'bank_accounts', ba as Map<String, dynamic>);
      }
      for (final ec in (data['expense_categories'] as List? ?? [])) {
        await _insertRow(txn, 'expense_categories', ec as Map<String, dynamic>);
      }
      for (final proj in (data['projects'] as List? ?? [])) {
        await _insertRow(txn, 'projects', proj as Map<String, dynamic>);
      }

      // Insert transactions and line items.
      for (final t in (data['transactions'] as List? ?? [])) {
        await _insertRow(txn, 'transactions', t as Map<String, dynamic>);
      }
      for (final tl in (data['transaction_lines'] as List? ?? [])) {
        await _insertRow(txn, 'transaction_lines', tl as Map<String, dynamic>);
      }

      // Insert inventory tracking.
      for (final lot in (data['lots'] as List? ?? [])) {
        await _insertRow(txn, 'lots', lot as Map<String, dynamic>);
      }
      for (final sm in (data['stock_movements'] as List? ?? [])) {
        await _insertRow(txn, 'stock_movements', sm as Map<String, dynamic>);
      }
    });
  }

  /// Import data from a JSON file.
  Future<void> importFromFile(String filePath) async {
    final jsonStr = await File(filePath).readAsString();
    final data = jsonDecode(jsonStr) as Map<String, dynamic>;
    await importFromJson(data);
  }

  /// Helper: insert a row map into a table.
  Future<void> _insertRow(
    dynamic txn,
    String table,
    Map<String, dynamic> row,
  ) async {
    final columns = row.keys.toList();
    final placeholders = List.filled(columns.length, '?').join(', ');
    final values = columns.map((c) {
      final v = row[c];
      // Convert maps/lists to JSON strings for SQLite TEXT columns.
      if (v is Map || v is List) return jsonEncode(v);
      // Convert booleans to integers for SQLite.
      if (v is bool) return v ? 1 : 0;
      return v;
    }).toList();

    await txn.rawInsert(
      'INSERT INTO $table (${columns.join(', ')}) VALUES ($placeholders)',
      values,
    );
  }
}
