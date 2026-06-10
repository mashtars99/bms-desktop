/// Transaction service — Create, list, get, delete for all 18 types.
///
/// This is the core of BIAK. Ported from backend:
///   src/app/services/transactions/transaction_service.py (1324 lines)
///
/// KEY DIFFERENCES from backend:
///   - No advisory locks needed (SQLite = single-writer by design).
///   - No cache_version bumping (no remote cache invalidation needed).
///   - `created_by` is always 'local_user' (no multi-user auth).
///   - details JSONB → stored as JSON TEXT in SQLite.
///
/// IMMUTABILITY RULE (§7.8):
///   Transactions are immutable after creation. "Edit" is implemented as
///   delete-then-recreate with the same transaction_number (replace flow).
///
/// PARTY BALANCE RULES:
///   Increases balance: sale_on_credit, purchase_return, payment_sent, opening(+)
///   Decreases balance: purchase_on_credit, sale_return, payment_received, opening(-)
///   No effect: sale_on_cash, purchase_on_cash, quick_sale, expenses, etc.
library;

import 'dart:convert';

import 'package:decimal/decimal.dart';
import 'package:uuid/uuid.dart';

import '../database/database.dart';
import '../database/type_converters.dart';
import '../utils/tx_helpers.dart';

/// Manages transaction creation, listing, deletion, and balance recalculation.
class TransactionService {
  TransactionService(this._db);

  final DesktopDatabase _db;
  static const _uuid = Uuid();

  // ── Transaction types that increase party balance (party owes us MORE) ──
  static const _partyIncrTypes = {
    TransactionTypes.saleOnCredit,
    TransactionTypes.purchaseReturn,
    TransactionTypes.paymentSent,
  };

  // ── Transaction types that decrease party balance (party owes us LESS) ──
  static const _partyDecrTypes = {
    TransactionTypes.purchaseOnCredit,
    TransactionTypes.saleReturn,
    TransactionTypes.paymentReceived,
  };

  // ═══════════════════════════════════════════════════════════════════
  // §7.3 — Create Transaction (unified handler)
  // ═══════════════════════════════════════════════════════════════════

  /// Create a transaction of any type.
  ///
  /// This is the single unified entry point for all 18 transaction types.
  /// It handles:
  ///   1. Transaction number generation.
  ///   2. Transaction row insertion.
  ///   3. Line items insertion (for trade types).
  ///   4. Denormalization (bank, expense, project links).
  ///   5. Balance recalculation (party + bank).
  ///   6. Inventory stock movements (stock in/out).
  ///
  /// [replaceTransactionId] implements the immutability edit flow:
  ///   delete old → create new with same number.
  Future<Map<String, dynamic>> createTransaction({
    required String businessId,
    required String transactionType,
    required DateTime date,
    required Decimal totalAmount,
    String? partyId,
    String? notes,
    String? terms,
    Map<String, dynamic>? details,
    List<Map<String, dynamic>>? lineItems,
    String? replaceTransactionId,
  }) async {
    // Validate: no future dates.
    final today = DateTime.now();
    if (date.isAfter(DateTime(today.year, today.month, today.day, 23, 59, 59))) {
      throw Exception('Transaction date cannot be in the future');
    }

    // Validate: party exists and is active (if provided).
    if (partyId != null) {
      final partyRow = await _db.queryOne(
        'SELECT is_active FROM parties WHERE id = ? AND business_id = ?',
        [partyId, businessId],
      );
      if (partyRow == null) throw Exception('Party not found');
      if (boolFromSql(partyRow['is_active']) == false) {
        throw Exception('Party is inactive');
      }
    }

    // ── Wrap everything in a transaction for atomicity ──────────
    late Map<String, dynamic> txn;

    await _db.db.transaction((sqliteTxn) async {
      // Handle replace flow: delete old transaction first.
      String txnNumber;
      if (replaceTransactionId != null) {
        final oldTxn = await sqliteTxn.rawQuery(
          'SELECT transaction_number, transaction_type FROM transactions WHERE id = ? AND business_id = ?',
          [replaceTransactionId, businessId],
        );
        if (oldTxn.isEmpty) throw Exception('Transaction to replace not found');

        // Reuse the number if same type, otherwise generate new.
        if (oldTxn.first['transaction_type'] == transactionType) {
          txnNumber = oldTxn.first['transaction_number'] as String;
        } else {
          txnNumber = await generateTransactionNumber(sqliteTxn, businessId, transactionType);
        }

        // Delete old transaction and reverse its side effects.
        await _deleteInternal(sqliteTxn, businessId, replaceTransactionId);
      } else {
        txnNumber = await generateTransactionNumber(sqliteTxn, businessId, transactionType);
      }

      // Insert the transaction row.
      final txnId = _uuid.v4();
      final now = DateTime.now().toIso8601String();
      final dateStr = dateToSql(date);
      final detailsJson = details != null ? jsonEncode(details) : null;

      await sqliteTxn.rawInsert(
        '''INSERT INTO transactions
           (id, business_id, transaction_type, transaction_number, date,
            party_id, subtotal, discount_amount, tax_amount, total_amount,
            notes, terms, details, created_by, created_at, updated_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, '0.00', '0.00', ?, ?, ?, ?, 'local_user', ?, ?)''',
        [
          txnId, businessId, transactionType, txnNumber, dateStr,
          partyId, decimalToSql(totalAmount), decimalToSql(totalAmount),
          notes, terms, detailsJson, now, now,
        ],
      );

      // Build the transaction map for downstream functions.
      txn = {
        'id': txnId,
        'business_id': businessId,
        'transaction_type': transactionType,
        'transaction_number': txnNumber,
        'date': dateStr,
        'party_id': partyId,
        'total_amount': decimalToSql(totalAmount),
        'details': detailsJson,
        'created_at': now,
      };

      // ── Insert line items (trade types only) ──────────────────
      if (lineItems != null && lineItems.isNotEmpty) {
        await _insertLineItems(sqliteTxn, businessId, txnId, transactionType, lineItems, date);
      }

      // ── Denormalization inserts ───────────────────────────────
      final detailsMap = details ?? {};
      await _insertBankDenorm(sqliteTxn, txn, detailsMap);
      await _insertExpenseDenorm(sqliteTxn, txn, detailsMap);
      await _insertProjectDenorm(sqliteTxn, txn, detailsMap);

      // ── Balance recalculation ─────────────────────────────────
      await _recalcPartyBalance(sqliteTxn, txn);
      await _recalcBankBalances(sqliteTxn, txn);
    });

    return txn;
  }

  // ═══════════════════════════════════════════════════════════════════
  // §7.3 — List Transactions
  // ═══════════════════════════════════════════════════════════════════

  /// List transactions with optional filters and pagination.
  Future<(List<Map<String, dynamic>>, int)> listTransactions({
    required String businessId,
    String? transactionType,
    String? partyId,
    DateTime? startDate,
    DateTime? endDate,
    String? search,
    int page = 1,
    int perPage = 50,
  }) async {
    final conditions = ['business_id = ?'];
    final params = <dynamic>[businessId];

    if (transactionType != null) {
      conditions.add('transaction_type = ?');
      params.add(transactionType);
    }
    if (partyId != null) {
      conditions.add('party_id = ?');
      params.add(partyId);
    }
    if (startDate != null) {
      conditions.add('date >= ?');
      params.add(dateToSql(startDate));
    }
    if (endDate != null) {
      conditions.add('date <= ?');
      params.add(dateToSql(endDate));
    }
    if (search != null && search.isNotEmpty) {
      conditions.add('(transaction_number LIKE ? OR notes LIKE ?)');
      params.addAll(['%$search%', '%$search%']);
    }

    final where = conditions.join(' AND ');

    final total = await _db.queryScalar(
      'SELECT COUNT(*) FROM transactions WHERE $where', params,
    ) as int;

    final offset = (page - 1) * perPage;
    final rows = await _db.query(
      '''SELECT t.*, p.name as party_name
         FROM transactions t
         LEFT JOIN parties p ON t.party_id = p.id
         WHERE ${conditions.map((c) => 't.$c'.replaceFirst('business_id', 't.business_id').replaceFirst('transaction_type', 't.transaction_type').replaceFirst('party_id', 't.party_id').replaceFirst('date', 't.date')).join(' AND ')}
         ORDER BY t.date DESC, t.created_at DESC
         LIMIT ? OFFSET ?''',
      [...params, perPage, offset],
    );

    return (rows, total);
  }

  /// Simplified list query without the complex join aliasing.
  Future<(List<Map<String, dynamic>>, int)> listTransactionsSimple({
    required String businessId,
    String? transactionType,
    String? partyId,
    DateTime? startDate,
    DateTime? endDate,
    int page = 1,
    int perPage = 50,
  }) async {
    final conditions = ['t.business_id = ?'];
    final params = <dynamic>[businessId];

    if (transactionType != null) {
      conditions.add('t.transaction_type = ?');
      params.add(transactionType);
    }
    if (partyId != null) {
      conditions.add('t.party_id = ?');
      params.add(partyId);
    }
    if (startDate != null) {
      conditions.add('t.date >= ?');
      params.add(dateToSql(startDate));
    }
    if (endDate != null) {
      conditions.add('t.date <= ?');
      params.add(dateToSql(endDate));
    }

    final where = conditions.join(' AND ');

    final total = await _db.queryScalar(
      'SELECT COUNT(*) FROM transactions t WHERE $where', params,
    ) as int;

    final offset = (page - 1) * perPage;
    final rows = await _db.query(
      '''SELECT t.*, p.name as party_name
         FROM transactions t
         LEFT JOIN parties p ON t.party_id = p.id
         WHERE $where
         ORDER BY t.date DESC, t.created_at DESC
         LIMIT ? OFFSET ?''',
      [...params, perPage, offset],
    );

    return (rows, total);
  }

  // ═══════════════════════════════════════════════════════════════════
  // §7.3 — Get Transaction (with line items)
  // ═══════════════════════════════════════════════════════════════════

  /// Get a single transaction with its line items.
  
  Future<List<Map<String, dynamic>>> getTransactions(String businessId, {List<String>? types}) async {
    final db = _db.db;
    var query = 'SELECT * FROM transactions WHERE business_id = ?';
    var args = [businessId];
    
    if (types != null && types.isNotEmpty) {
      final placeholders = List.filled(types.length, '?').join(',');
      query += ' AND transaction_type IN ($placeholders)';
      args.addAll(types);
    }
    
    query += ' ORDER BY date DESC';
    return await db.rawQuery(query, args);
  }

  Future<Map<String, dynamic>?> getTransaction(
    String businessId,
    String transactionId,
  ) async {
    final txn = await _db.queryOne(
      '''SELECT t.*, p.name as party_name
         FROM transactions t
         LEFT JOIN parties p ON t.party_id = p.id
         WHERE t.id = ? AND t.business_id = ?''',
      [transactionId, businessId],
    );

    if (txn == null) return null;

    // Fetch line items.
    final lines = await _db.query(
      '''SELECT tl.*, i.name as item_name, i.sku as item_sku
         FROM transaction_lines tl
         LEFT JOIN items i ON tl.item_id = i.id
         WHERE tl.transaction_id = ?
         ORDER BY tl.sort_order ASC''',
      [transactionId],
    );

    return {...txn, 'lines': lines};
  }

  // ═══════════════════════════════════════════════════════════════════
  // §7.8 — Delete Transaction (with reversal)
  // ═══════════════════════════════════════════════════════════════════

  /// Delete a transaction, reversing all side effects.
  ///
  /// Side effects reversed:
  ///   - Stock movements (inventory quantities restored).
  ///   - Party balance recalculated.
  ///   - Bank account balances recalculated.
  ///   - Denormalization rows (CASCADE deleted via FK).
  Future<void> deleteTransaction(String businessId, String transactionId) async {
    await _db.db.transaction((sqliteTxn) async {
      await _deleteInternal(sqliteTxn, businessId, transactionId);
    });
  }

  // ═══════════════════════════════════════════════════════════════════
  // Private Helpers
  // ═══════════════════════════════════════════════════════════════════

  /// Generate the next transaction number for a type.
  /// No advisory lock needed — SQLite is single-writer.
  Future<String> generateTransactionNumber(
    dynamic txn,
    String businessId,
    String transactionType,
  ) async {
    // Determine the prefix.
    String prefix = TransactionTypes.defaultPrefixes[transactionType] ?? 'TX-';

    final settingsColumn = TransactionTypes.typePrefixMap[transactionType];
    if (settingsColumn != null) {
      final settings = await txn.rawQuery(
        'SELECT * FROM document_settings WHERE business_id = ?',
        [businessId],
      );
      if (settings.isNotEmpty && settings.first[settingsColumn] != null) {
        prefix = settings.first[settingsColumn] as String;
      }
    }

    // Find the last number for this type.
    final existing = await txn.rawQuery(
      '''SELECT transaction_number FROM transactions
         WHERE business_id = ? AND transaction_type = ?
         ORDER BY created_at DESC LIMIT 1''',
      [businessId, transactionType],
    );

    int nextNum = 1;

    // Check invoice start number.
    if (transactionType == TransactionTypes.saleOnCredit) {
      final settings = await txn.rawQuery(
        'SELECT invoice_start_number FROM document_settings WHERE business_id = ?',
        [businessId],
      );
      if (settings.isNotEmpty) {
        nextNum = (settings.first['invoice_start_number'] as int?) ?? 1;
      }
    }

    if (existing.isNotEmpty) {
      final lastNumber = existing.first['transaction_number'] as String;
      final numericPart = lastNumber.replaceFirst(prefix, '');
      final parsed = int.tryParse(numericPart);
      if (parsed != null) nextNum = parsed + 1;
    }

    // Zero-pad to 5 digits (matches backend format).
    return '$prefix${nextNum.toString().padLeft(5, '0')}';
  }

  /// Internal delete — reverses side effects and removes the transaction.
  Future<void> _deleteInternal(
    dynamic txn,
    String businessId,
    String transactionId,
  ) async {
    final rows = await txn.rawQuery(
      'SELECT * FROM transactions WHERE id = ? AND business_id = ?',
      [transactionId, businessId],
    );
    if (rows.isEmpty) throw Exception('Transaction not found');

    final txnRow = rows.first as Map<String, dynamic>;

    // Reverse stock movements.
    await _reverseStockMovements(txn, transactionId);

    // Delete transaction lines.
    await txn.rawDelete(
      'DELETE FROM transaction_lines WHERE transaction_id = ?',
      [transactionId],
    );

    // Delete the transaction (CASCADE handles denorm tables).
    await txn.rawDelete(
      'DELETE FROM transactions WHERE id = ? AND business_id = ?',
      [transactionId, businessId],
    );

    // Recalculate affected balances.
    await _recalcPartyBalance(txn, txnRow, isDeleted: true);
    await _recalcBankBalances(txn, txnRow, isDeleted: true);
  }

  /// Insert line items and process inventory side effects.
  Future<void> _insertLineItems(
    dynamic txn,
    String businessId,
    String txnId,
    String transactionType,
    List<Map<String, dynamic>> lines,
    DateTime txnDate,
  ) async {
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final lineId = _uuid.v4();
      final itemId = line['item_id'] as String?;
      final quantity = decimalFromSql(line['quantity']);
      final unitPrice = decimalFromSql(line['unit_price']);
      final lineTotal = decimalFromSql(line['line_total']);
      var cogs = Decimal.zero;

      // ── Inventory side effects ────────────────────────────────
      if (itemId != null) {
        final itemRow = await txn.rawQuery(
          'SELECT item_type, is_active FROM items WHERE id = ?', [itemId],
        );
        if (itemRow.isEmpty) throw Exception('Item $itemId not found');
        if (boolFromSql(itemRow.first['is_active']) == false) {
          throw Exception('Item $itemId is inactive');
        }

        final itemType = itemRow.first['item_type'] as String;

        if (TransactionTypes.saleTypes.contains(transactionType)) {
          if (itemType == 'inventory_item') {
            cogs = await _createStockOut(
              txn, businessId, itemId, txnId, quantity, txnDate, 'sale',
              lotId: line['lot_id'] as String?,
            );
          }
        } else if (TransactionTypes.purchaseTypes.contains(transactionType)) {
          if (itemType == 'inventory_item') {
            await _createStockIn(
              txn, businessId, itemId, txnId, quantity, unitPrice, txnDate, 'purchase',
            );
          } else if (itemType == 'non_inventory_item') {
            cogs = lineTotal;
          }
        } else if (transactionType == TransactionTypes.saleReturn ||
                   transactionType == TransactionTypes.quickSaleReturn) {
          if (itemType == 'inventory_item') {
            cogs = -(await _calculateCogs(txn, itemId, quantity, unitPrice));
            await _createStockIn(
              txn, businessId, itemId, txnId, quantity, unitPrice, txnDate, 'sale_return',
            );
          }
        } else if (transactionType == TransactionTypes.purchaseReturn) {
          if (itemType == 'inventory_item') {
            await _createStockOut(
              txn, businessId, itemId, txnId, quantity, txnDate, 'purchase_return',
              lotId: line['lot_id'] as String?,
            );
          }
        }
      }

      // Insert the line item row.
      await txn.rawInsert(
        '''INSERT INTO transaction_lines
           (id, transaction_id, item_id, description, quantity, unit_of_measure,
            unit_price, discount_percent, discount_amount, tax_rate, tax_amount,
            line_total, cogs, lot_id, sort_order)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
        [
          lineId, txnId, itemId,
          line['description'] as String?,
          decimalToSql(quantity),
          (line['unit_of_measure'] as String?) ?? 'pcs',
          decimalToSql(unitPrice),
          decimalToSql(decimalFromSql(line['discount_percent'])),
          decimalToSql(decimalFromSql(line['discount_amount'])),
          decimalToSql(decimalFromSql(line['tax_rate'])),
          decimalToSql(decimalFromSql(line['tax_amount'])),
          decimalToSql(lineTotal),
          decimalToSql(cogs),
          line['lot_id'] as String?,
          i,
        ],
      );
    }
  }

  // ── Bank Denormalization ──────────────────────────────────────────

  /// Insert bank_account_transactions rows for types that affect banks.
  /// Mirrors backend's _insert_bank_denormalization exactly.
  Future<void> _insertBankDenorm(
    dynamic txn,
    Map<String, dynamic> txnRow,
    Map<String, dynamic> details,
  ) async {
    final type = txnRow['transaction_type'] as String;
    final txnId = txnRow['id'] as String;
    final businessId = txnRow['business_id'] as String;
    final txnDate = txnRow['date'] as String;
    final totalAmount = txnRow['total_amount'] as String;

    // Money IN types (positive signed_amount).
    if ({'payment_received', 'sale_on_cash', 'capital_addition', 'quick_sale'}.contains(type)) {
      final paidVia = details['paid_via'] as Map<String, dynamic>?;
      if (paidVia != null && paidVia['type'] == 'bank') {
        final baId = paidVia['bank_account_id'] as String?;
        if (baId != null) {
          await _verifyBankActive(txn, baId, businessId);
          await txn.rawInsert(
            '''INSERT INTO bank_account_transactions
               (id, bank_account_id, transaction_id, business_id, role, signed_amount, date)
               VALUES (?, ?, ?, ?, 'primary', ?, ?)''',
            [_uuid.v4(), baId, txnId, businessId, totalAmount, txnDate],
          );
        }
      }
    }
    // Money OUT types (negative signed_amount).
    else if ({'payment_sent', 'purchase_on_cash', 'expense', 'capital_withdrawal', 'quick_sale_return'}.contains(type)) {
      final paidVia = details['paid_via'] as Map<String, dynamic>?;
      if (paidVia != null && paidVia['type'] == 'bank') {
        final baId = paidVia['bank_account_id'] as String?;
        if (baId != null) {
          await _verifyBankActive(txn, baId, businessId);
          // Negate the amount for outflows.
          final negAmount = '-$totalAmount';
          await txn.rawInsert(
            '''INSERT INTO bank_account_transactions
               (id, bank_account_id, transaction_id, business_id, role, signed_amount, date)
               VALUES (?, ?, ?, ?, 'primary', ?, ?)''',
            [_uuid.v4(), baId, txnId, businessId, negAmount, txnDate],
          );
        }
      }
    }
    // Opening balance for bank accounts.
    else if (type == 'opening') {
      final opening = details['opening'] as Map<String, dynamic>?;
      if (opening != null && opening['sub_type'] == 'bank_account_opening') {
        final baId = opening['entity_id'] as String?;
        if (baId != null) {
          await _verifyBankActive(txn, baId, businessId);
          await txn.rawInsert(
            '''INSERT INTO bank_account_transactions
               (id, bank_account_id, transaction_id, business_id, role, signed_amount, date)
               VALUES (?, ?, ?, ?, 'primary', ?, ?)''',
            [_uuid.v4(), baId, txnId, businessId, totalAmount, txnDate],
          );
        }
      }
    }
    // Cash deposit → money INTO bank.
    else if (type == 'cash_deposit') {
      final cd = details['cash_deposit'] as Map<String, dynamic>?;
      final baId = cd?['bank_account_id'] as String?;
      if (baId != null) {
        await _verifyBankActive(txn, baId, businessId);
        await txn.rawInsert(
          '''INSERT INTO bank_account_transactions
             (id, bank_account_id, transaction_id, business_id, role, signed_amount, date)
             VALUES (?, ?, ?, ?, 'target', ?, ?)''',
          [_uuid.v4(), baId, txnId, businessId, totalAmount, txnDate],
        );
      }
    }
    // Cash withdrawal → money OUT of bank.
    else if (type == 'cash_withdrawal') {
      final cw = details['cash_withdrawal'] as Map<String, dynamic>?;
      final baId = cw?['bank_account_id'] as String?;
      if (baId != null) {
        await _verifyBankActive(txn, baId, businessId);
        final negAmount = '-$totalAmount';
        await txn.rawInsert(
          '''INSERT INTO bank_account_transactions
             (id, bank_account_id, transaction_id, business_id, role, signed_amount, date)
             VALUES (?, ?, ?, ?, 'source', ?, ?)''',
          [_uuid.v4(), baId, txnId, businessId, negAmount, txnDate],
        );
      }
    }
    // Bank transfer → source (out) + target (in).
    else if (type == 'bank_transfer') {
      final bt = details['bank_transfer'] as Map<String, dynamic>?;
      final fromAcc = bt?['from_account_id'] as String?;
      final toAcc = bt?['to_account_id'] as String?;

      if (fromAcc != null) {
        await _verifyBankActive(txn, fromAcc, businessId);
        final negAmount = '-$totalAmount';
        await txn.rawInsert(
          '''INSERT INTO bank_account_transactions
             (id, bank_account_id, transaction_id, business_id, role, signed_amount, date)
             VALUES (?, ?, ?, ?, 'source', ?, ?)''',
          [_uuid.v4(), fromAcc, txnId, businessId, negAmount, txnDate],
        );
      }
      if (toAcc != null) {
        await _verifyBankActive(txn, toAcc, businessId);
        await txn.rawInsert(
          '''INSERT INTO bank_account_transactions
             (id, bank_account_id, transaction_id, business_id, role, signed_amount, date)
             VALUES (?, ?, ?, ?, 'target', ?, ?)''',
          [_uuid.v4(), toAcc, txnId, businessId, totalAmount, txnDate],
        );
      }
    }
  }

  /// Insert expense_category_transactions row.
  Future<void> _insertExpenseDenorm(
    dynamic txn,
    Map<String, dynamic> txnRow,
    Map<String, dynamic> details,
  ) async {
    if (txnRow['transaction_type'] != 'expense') return;
    final catId = details['expense_category_id'] as String?;
    if (catId == null) return;

    // Verify category exists and is active.
    final catRow = await txn.rawQuery(
      'SELECT is_active FROM expense_categories WHERE id = ? AND business_id = ?',
      [catId, txnRow['business_id']],
    );
    if (catRow.isEmpty) throw Exception('Expense category $catId not found');
    if (boolFromSql(catRow.first['is_active']) == false) {
      throw Exception('Expense category $catId is inactive');
    }

    await txn.rawInsert(
      '''INSERT INTO expense_category_transactions
         (expense_category_id, transaction_id, business_id, date, total_amount)
         VALUES (?, ?, ?, ?, ?)''',
      [catId, txnRow['id'], txnRow['business_id'], txnRow['date'], txnRow['total_amount']],
    );
  }

  /// Insert project_transactions row.
  Future<void> _insertProjectDenorm(
    dynamic txn,
    Map<String, dynamic> txnRow,
    Map<String, dynamic> details,
  ) async {
    final projId = details['project_id'] as String?;
    if (projId == null) return;

    final projRow = await txn.rawQuery(
      'SELECT is_active FROM projects WHERE id = ? AND business_id = ?',
      [projId, txnRow['business_id']],
    );
    if (projRow.isEmpty) throw Exception('Project $projId not found');
    if (boolFromSql(projRow.first['is_active']) == false) {
      throw Exception('Project $projId is inactive');
    }

    await txn.rawInsert(
      '''INSERT INTO project_transactions
         (project_id, transaction_id, business_id, date, total_amount)
         VALUES (?, ?, ?, ?, ?)''',
      [projId, txnRow['id'], txnRow['business_id'], txnRow['date'], txnRow['total_amount']],
    );
  }

  // ── Balance Recalculation ─────────────────────────────────────────

  /// Recalculate party balance after a transaction mutation.
  ///
  /// Formula: SUM(total_amount for incr types) - SUM(total_amount for decr types)
  Future<void> _recalcPartyBalance(
    dynamic txn,
    Map<String, dynamic> txnRow, {
    bool isDeleted = false,
  }) async {
    final partyId = txnRow['party_id'] as String?;
    if (partyId == null) return;

    final type = txnRow['transaction_type'] as String;
    // Only recalculate if this transaction type affects party balance.
    if (!_partyIncrTypes.contains(type) &&
        !_partyDecrTypes.contains(type) &&
        type != TransactionTypes.opening) {
      return;
    }

    // Full recalculation from all remaining transactions for this party.
    final result = await txn.rawQuery(
      '''SELECT
           COALESCE(SUM(CASE
             WHEN transaction_type IN ('sale_on_credit', 'purchase_return', 'payment_sent') THEN CAST(total_amount AS REAL)
             WHEN transaction_type IN ('purchase_on_credit', 'sale_return', 'payment_received') THEN -CAST(total_amount AS REAL)
             WHEN transaction_type = 'opening' THEN CAST(total_amount AS REAL)
             ELSE 0
           END), 0) as balance
         FROM transactions
         WHERE party_id = ? AND business_id = ?''',
      [partyId, txnRow['business_id']],
    );

    final balance = result.first['balance'];
    final balanceStr = (balance is double)
        ? balance.toStringAsFixed(2)
        : balance.toString();

    await txn.rawUpdate(
      'UPDATE parties SET current_balance = ?, updated_at = datetime(\'now\') WHERE id = ?',
      [balanceStr, partyId],
    );
  }

  /// Recalculate bank account balances after a transaction mutation.
  Future<void> _recalcBankBalances(
    dynamic txn,
    Map<String, dynamic> txnRow, {
    bool isDeleted = false,
  }) async {
    // Find all bank accounts affected by this transaction.
    final affected = await txn.rawQuery(
      'SELECT DISTINCT bank_account_id FROM bank_account_transactions WHERE transaction_id = ?',
      [txnRow['id']],
    );

    for (final row in affected) {
      final baId = row['bank_account_id'] as String;

      // Recalculate from all remaining denorm rows.
      final result = await txn.rawQuery(
        'SELECT COALESCE(SUM(CAST(signed_amount AS REAL)), 0) as balance FROM bank_account_transactions WHERE bank_account_id = ?',
        [baId],
      );

      final balance = result.first['balance'];
      final balanceStr = (balance is double)
          ? balance.toStringAsFixed(2)
          : balance.toString();

      await txn.rawUpdate(
        'UPDATE bank_accounts SET current_balance = ?, updated_at = datetime(\'now\') WHERE id = ?',
        [balanceStr, baId],
      );
    }
  }

  // ── Inventory Helpers ─────────────────────────────────────────────

  /// Create a stock-in movement (purchase, return).
  Future<void> _createStockIn(
    dynamic txn,
    String businessId,
    String itemId,
    String txnId,
    Decimal quantity,
    Decimal unitCost,
    DateTime date,
    String movementType,
  ) async {
    final movId = _uuid.v4();
    final lotId = _uuid.v4();
    final dateStr = dateToSql(date);
    final now = DateTime.now().toIso8601String();

    // Create stock movement.
    await txn.rawInsert(
      '''INSERT INTO stock_movements
         (id, business_id, item_id, transaction_id, movement_type, date,
          quantity_in, quantity_out, unit_cost, lot_id, created_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, '0.0000', ?, ?, ?)''',
      [movId, businessId, itemId, txnId, movementType, dateStr,
       decimalToSql(quantity), decimalToSql(unitCost), lotId, now],
    );

    // Create a lot for FIFO tracking.
    await txn.rawInsert(
      '''INSERT INTO lots
         (id, business_id, item_id, quantity, quantity_remaining, unit_cost,
          date, transaction_id, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
      [lotId, businessId, itemId, decimalToSql(quantity), decimalToSql(quantity),
       decimalToSql(unitCost), dateStr, txnId, now, now],
    );

    // Update item quantity and weighted average cost.
    await _updateItemQuantityAndCost(txn, itemId, quantity, unitCost, isInflow: true);
  }

  /// Create a stock-out movement (sale, purchase return).
  /// Returns the COGS (cost of goods sold) for the items removed.
  Future<Decimal> _createStockOut(
    dynamic txn,
    String businessId,
    String itemId,
    String txnId,
    Decimal quantity,
    DateTime date,
    String movementType, {
    String? lotId,
  }) async {
    final dateStr = dateToSql(date);
    final now = DateTime.now().toIso8601String();

    // FIFO: consume lots oldest-first.
    var remaining = quantity;
    var totalCogs = Decimal.zero;

    if (lotId != null) {
      // Specific lot (specific ID method).
      final lot = await txn.rawQuery(
        'SELECT * FROM lots WHERE id = ? AND item_id = ?', [lotId, itemId],
      );
      if (lot.isEmpty) throw Exception('Lot $lotId not found');
      final lotQty = decimalFromSql(lot.first['quantity_remaining']);
      final lotCost = decimalFromSql(lot.first['unit_cost']);

      if (lotQty < quantity) throw Exception('Insufficient quantity in lot');

      final newRemaining = lotQty - quantity;
      await txn.rawUpdate(
        'UPDATE lots SET quantity_remaining = ?, updated_at = datetime(\'now\') WHERE id = ?',
        [decimalToSql(newRemaining), lotId],
      );

      totalCogs = Decimal.parse((quantity * lotCost).toStringAsFixed(4));
      remaining = Decimal.zero;
    } else {
      // FIFO: consume oldest lots first.
      final lots = await txn.rawQuery(
        '''SELECT * FROM lots
           WHERE item_id = ? AND CAST(quantity_remaining AS REAL) > 0
           ORDER BY date ASC, created_at ASC''',
        [itemId],
      );

      for (final lot in lots) {
        if (remaining <= Decimal.zero) break;

        final lotQty = decimalFromSql(lot['quantity_remaining']);
        final lotCost = decimalFromSql(lot['unit_cost']);
        final consumed = remaining < lotQty ? remaining : lotQty;

        final newRemaining = lotQty - consumed;
        await txn.rawUpdate(
          'UPDATE lots SET quantity_remaining = ?, updated_at = datetime(\'now\') WHERE id = ?',
          [decimalToSql(newRemaining), lot['id']],
        );

        totalCogs += Decimal.parse((consumed * lotCost).toStringAsFixed(4));
        remaining -= consumed;
      }
    }

    // If remaining > 0 and we ran out of lots, allow negative stock
    // but use the item's average_cost for COGS (same as backend fallback).
    if (remaining > Decimal.zero) {
      final itemRow = await txn.rawQuery(
        'SELECT average_cost FROM items WHERE id = ?', [itemId],
      );
      final avgCost = decimalFromSql(itemRow.first['average_cost']);
      totalCogs += Decimal.parse((remaining * avgCost).toStringAsFixed(4));
    }

    // Create stock movement.
    final movId = _uuid.v4();
    await txn.rawInsert(
      '''INSERT INTO stock_movements
         (id, business_id, item_id, transaction_id, movement_type, date,
          quantity_in, quantity_out, unit_cost, created_at)
         VALUES (?, ?, ?, ?, ?, ?, '0.0000', ?, ?, ?)''',
      [movId, businessId, itemId, txnId, movementType, dateStr,
       decimalToSql(quantity), decimalToSql(totalCogs), now],
    );

    // Update item quantity.
    await _updateItemQuantityAndCost(txn, itemId, quantity, totalCogs, isInflow: false);

    return totalCogs;
  }

  /// Calculate COGS for a quantity without creating a movement.
  /// Used for sale returns to determine reversal amount.
  Future<Decimal> _calculateCogs(
    dynamic txn,
    String itemId,
    Decimal quantity,
    Decimal fallbackUnitCost,
  ) async {
    final lots = await txn.rawQuery(
      '''SELECT * FROM lots
         WHERE item_id = ? AND CAST(quantity_remaining AS REAL) > 0
         ORDER BY date ASC, created_at ASC''',
      [itemId],
    );

    var remaining = quantity;
    var totalCogs = Decimal.zero;

    for (final lot in lots) {
      if (remaining <= Decimal.zero) break;
      final lotQty = decimalFromSql(lot['quantity_remaining']);
      final lotCost = decimalFromSql(lot['unit_cost']);
      final consumed = remaining < lotQty ? remaining : lotQty;
      totalCogs += Decimal.parse((consumed * lotCost).toStringAsFixed(4));
      remaining -= consumed;
    }

    // Fallback if no lots available.
    if (remaining > Decimal.zero) {
      totalCogs += Decimal.parse((remaining * fallbackUnitCost).toStringAsFixed(4));
    }

    return totalCogs;
  }

  /// Update item quantity and weighted average cost after a stock movement.
  Future<void> _updateItemQuantityAndCost(
    dynamic txn,
    String itemId,
    Decimal quantity,
    Decimal cost, {
    required bool isInflow,
  }) async {
    final itemRow = await txn.rawQuery(
      'SELECT quantity, average_cost FROM items WHERE id = ?', [itemId],
    );
    final currentQty = decimalFromSql(itemRow.first['quantity']);
    final currentAvgCost = decimalFromSql(itemRow.first['average_cost']);

    Decimal newQty;
    Decimal newAvgCost;

    if (isInflow) {
      newQty = currentQty + quantity;
      // Weighted average cost: (old_total_value + new_total_value) / new_total_qty
      if (newQty > Decimal.zero) {
        final oldValue = Decimal.parse((currentQty * currentAvgCost).toStringAsFixed(4));
        final newValue = Decimal.parse((quantity * cost).toStringAsFixed(4));
        // Division of Decimal returns Rational — convert via double for rounding.
        final avgDouble = (oldValue + newValue).toDouble() / newQty.toDouble();
        newAvgCost = Decimal.parse(avgDouble.toStringAsFixed(4));
      } else {
        newAvgCost = cost;
      }
    } else {
      newQty = currentQty - quantity;
      // Average cost doesn't change on outflow.
      newAvgCost = currentAvgCost;
    }

    await txn.rawUpdate(
      'UPDATE items SET quantity = ?, average_cost = ?, updated_at = datetime(\'now\') WHERE id = ?',
      [decimalToSql(newQty), decimalToSql(newAvgCost), itemId],
    );
  }

  /// Reverse stock movements for a deleted transaction.
  Future<void> _reverseStockMovements(dynamic txn, String transactionId) async {
    final movements = await txn.rawQuery(
      'SELECT * FROM stock_movements WHERE transaction_id = ?',
      [transactionId],
    );

    for (final mov in movements) {
      final itemId = mov['item_id'] as String;
      final qtyIn = decimalFromSql(mov['quantity_in']);
      final qtyOut = decimalFromSql(mov['quantity_out']);
      final unitCost = decimalFromSql(mov['unit_cost']);

      if (qtyIn > Decimal.zero) {
        // Was a stock-in → reverse by removing quantity.
        await _updateItemQuantityAndCost(txn, itemId, qtyIn, unitCost, isInflow: false);

        // Remove the lot created by this movement.
        if (mov['lot_id'] != null) {
          await txn.rawDelete('DELETE FROM lots WHERE id = ?', [mov['lot_id']]);
        }
      } else if (qtyOut > Decimal.zero) {
        // Was a stock-out → reverse by adding quantity back.
        await _updateItemQuantityAndCost(txn, itemId, qtyOut, unitCost, isInflow: true);

        // Restore lot quantities (best effort: re-add to oldest depleted lots).
        // This is a simplification — exact reversal would need audit trail.
      }
    }

    // Delete all stock movements for this transaction.
    await txn.rawDelete(
      'DELETE FROM stock_movements WHERE transaction_id = ?',
      [transactionId],
    );
  }

  /// Verify a bank account exists and is active.
  Future<void> _verifyBankActive(dynamic txn, String baId, String businessId) async {
    final row = await txn.rawQuery(
      'SELECT is_active FROM bank_accounts WHERE id = ? AND business_id = ?',
      [baId, businessId],
    );
    if (row.isEmpty) throw Exception('Bank account $baId not found');
    if (boolFromSql(row.first['is_active']) == false) {
      throw Exception('Bank account $baId is inactive');
    }
  }
}
