/// Bank account service — CRUD + balance + statement for desktop.
///
/// Ported from backend: src/app/services/bank_account_service.py
/// Balance is stored directly on the bank_accounts row and updated
/// via denormalization in bank_account_transactions.
library;

import 'package:uuid/uuid.dart';

import '../database/database.dart';
import '../database/type_converters.dart';
import '../models/models.dart';

/// Manages bank account CRUD and statement queries.
class BankAccountService {
  BankAccountService(this._db);

  final DesktopDatabase _db;
  static const _uuid = Uuid();

  /// Create a new bank account.
  Future<BankAccount> createBankAccount({
    required String businessId,
    required String name,
    required String bankName,
    String? accountNumber,
    String? iban,
    String? accountType,
    String currency = 'PKR',
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toIso8601String();

    await _db.execute(
      '''INSERT INTO bank_accounts
         (id, business_id, name, bank_name, account_number, iban,
          is_active, current_balance, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, 1, '0.00', ?, ?)''',
      [id, businessId, name, bankName, accountNumber, iban, now, now],
    );

    return (await getBankAccount(businessId, id))!;
  }

  /// List bank accounts with optional filters.
  Future<(List<BankAccount>, int)> listBankAccounts({
    required String businessId,
    bool? isActive,
    int page = 1,
    int perPage = 50,
  }) async {
    final conditions = ['business_id = ?'];
    final params = <dynamic>[businessId];

    if (isActive != null) {
      conditions.add('is_active = ?');
      params.add(boolToSql(isActive));
    }

    final where = conditions.join(' AND ');

    final total = await _db.queryScalar(
      'SELECT COUNT(*) FROM bank_accounts WHERE $where', params,
    ) as int;

    final offset = (page - 1) * perPage;
    final rows = await _db.query(
      'SELECT * FROM bank_accounts WHERE $where ORDER BY name ASC LIMIT ? OFFSET ?',
      [...params, perPage, offset],
    );

    return (rows.map(_rowToBankAccount).toList(), total);
  }

  /// Get a single bank account by ID.
  Future<BankAccount?> getBankAccount(String businessId, String accountId) async {
    final row = await _db.queryOne(
      'SELECT * FROM bank_accounts WHERE id = ? AND business_id = ?',
      [accountId, businessId],
    );
    return row != null ? _rowToBankAccount(row) : null;
  }

  /// Update bank account fields.
  Future<BankAccount?> updateBankAccount({
    required String businessId,
    required String accountId,
    String? name,
    String? bankName,
    String? accountNumber,
    String? iban,
    bool? isActive,
  }) async {
    final sets = <String>[];
    final params = <dynamic>[];

    if (name != null) { sets.add('name = ?'); params.add(name); }
    if (bankName != null) { sets.add('bank_name = ?'); params.add(bankName); }
    if (accountNumber != null) { sets.add('account_number = ?'); params.add(accountNumber); }
    if (iban != null) { sets.add('iban = ?'); params.add(iban); }
    if (isActive != null) { sets.add('is_active = ?'); params.add(boolToSql(isActive)); }

    if (sets.isEmpty) return getBankAccount(businessId, accountId);

    sets.add("updated_at = datetime('now')");
    params.addAll([accountId, businessId]);

    await _db.execute(
      'UPDATE bank_accounts SET ${sets.join(', ')} WHERE id = ? AND business_id = ?',
      params,
    );

    return getBankAccount(businessId, accountId);
  }

  /// Delete a bank account (only if no transactions reference it).
  Future<void> deleteBankAccount(String businessId, String accountId) async {
    final txCount = await _db.queryScalar(
      'SELECT COUNT(*) FROM bank_account_transactions WHERE bank_account_id = ?',
      [accountId],
    ) as int;

    if (txCount > 0) {
      throw Exception(
        'Cannot delete bank account with existing transactions. Deactivate instead.',
      );
    }

    await _db.execute(
      'DELETE FROM bank_accounts WHERE id = ? AND business_id = ?',
      [accountId, businessId],
    );
  }

  /// Get bank account statement — transactions via denormalization table.
  ///
  /// Returns transaction rows joined with the bank_account_transactions
  /// link table to include signed amounts and roles.
  Future<List<Map<String, dynamic>>> getBankStatement({
    required String businessId,
    required String accountId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final conditions = [
      'bat.bank_account_id = ?',
      'bat.business_id = ?',
    ];
    final params = <dynamic>[accountId, businessId];

    if (startDate != null) {
      conditions.add('bat.date >= ?');
      params.add(dateToSql(startDate));
    }
    if (endDate != null) {
      conditions.add('bat.date <= ?');
      params.add(dateToSql(endDate));
    }

    final where = conditions.join(' AND ');
    return _db.query(
      '''SELECT t.*, bat.signed_amount, bat.role
         FROM bank_account_transactions bat
         JOIN transactions t ON t.id = bat.transaction_id
         WHERE $where
         ORDER BY bat.date ASC, t.created_at ASC''',
      params,
    );
  }

  /// Convert a raw SQLite row to a [BankAccount] model.
  BankAccount _rowToBankAccount(Map<String, dynamic> row) => BankAccount(
    id: row['id'] as String,
    businessId: row['business_id'] as String,
    name: row['name'] as String,
    bankName: row['bank_name'] as String,
    currency: (row['currency'] as String?) ?? 'PKR',
    accountNumber: row['account_number'] as String?,
    iban: row['iban'] as String?,
    isActive: boolFromSql(row['is_active']),
    currentBalance: decimalFromSql(row['current_balance']),
  );
}
