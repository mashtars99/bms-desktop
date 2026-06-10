/// Party service — CRUD + balance computation + statement generation.
///
/// Ported from backend: src/app/services/party_service.py
/// Uses local SQLite instead of PostgreSQL.
///
/// PARTY BALANCE RULES (from backend):
///   negative balance = business owes the party
///   positive balance = party owes the business
///
///   Increases balance (positive):
///     sale_on_credit, purchase_return, payment_sent, opening (if positive)
///   Decreases balance (negative):
///     purchase_on_credit, sale_return, payment_received, opening (if negative)
///   No effect on balance:
///     sale_on_cash, purchase_on_cash
library;

import 'package:uuid/uuid.dart';

import '../database/database.dart';
import '../database/type_converters.dart';
import '../models/party.dart';

/// Manages party CRUD and balance operations.
class PartyService {
  PartyService(this._db);

  final DesktopDatabase _db;
  static const _uuid = Uuid();

  /// Create a new party.
  ///
  /// Opening balance is handled separately via TransactionService.createOpening()
  /// after the party is created, mirroring the backend approach where the
  /// opening transaction is the canonical source of truth.
  Future<Party> createParty({
    required String businessId,
    required String name,
    required String partyType,
    String? phone,
    String? address,
    String? notes,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toIso8601String();

    await _db.execute(
      '''INSERT INTO parties
         (id, business_id, name, party_type, phone, address, notes, current_balance, created_at, updated_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, '0.00', ?, ?)''',
      [id, businessId, name, partyType, phone, address, notes, now, now],
    );

    return (await getParty(businessId, id))!;
  }

  /// List parties with optional filters and pagination.
  ///
  /// Mirrors the backend's filter logic:
  ///   - partyType 'customer' matches 'customer' or 'both'
  ///   - partyType 'vendor' matches 'vendor' or 'both'
  Future<(List<Party>, int)> listParties({
    required String businessId,
    String? partyType,
    String? search,
    bool? isActive,
    int page = 1,
    int perPage = 50,
  }) async {
    final conditions = ['business_id = ?'];
    final params = <dynamic>[businessId];

    if (partyType != null) {
      if (partyType == 'customer') {
        conditions.add("party_type IN ('customer', 'both')");
      } else if (partyType == 'vendor') {
        conditions.add("party_type IN ('vendor', 'both')");
      } else {
        conditions.add('party_type = ?');
        params.add(partyType);
      }
    }

    if (search != null && search.isNotEmpty) {
      conditions.add('name LIKE ?');
      params.add('%$search%');
    }

    if (isActive != null) {
      conditions.add('is_active = ?');
      params.add(boolToSql(isActive));
    }

    final where = conditions.join(' AND ');

    final total = await _db.queryScalar(
      'SELECT COUNT(*) FROM parties WHERE $where', params,
    ) as int;

    final offset = (page - 1) * perPage;
    final rows = await _db.query(
      'SELECT * FROM parties WHERE $where ORDER BY name ASC LIMIT ? OFFSET ?',
      [...params, perPage, offset],
    );

    return (rows.map(_rowToParty).toList(), total);
  }

  /// Get a single party by ID.
  Future<Party?> getParty(String businessId, String partyId) async {
    final row = await _db.queryOne(
      'SELECT * FROM parties WHERE id = ? AND business_id = ?',
      [partyId, businessId],
    );
    return row != null ? _rowToParty(row) : null;
  }

  /// Update allowed party fields.
  ///
  /// Mirrors backend's allowlist pattern to prevent injection.
  Future<Party?> updateParty({
    required String businessId,
    required String partyId,
    String? name,
    String? partyType,
    String? phone,
    String? address,
    String? notes,
    bool? isActive,
  }) async {
    final sets = <String>[];
    final params = <dynamic>[];

    if (name != null) { sets.add('name = ?'); params.add(name); }
    if (partyType != null) { sets.add('party_type = ?'); params.add(partyType); }
    if (phone != null) { sets.add('phone = ?'); params.add(phone); }
    if (address != null) { sets.add('address = ?'); params.add(address); }
    if (notes != null) { sets.add('notes = ?'); params.add(notes); }
    if (isActive != null) { sets.add('is_active = ?'); params.add(boolToSql(isActive)); }

    if (sets.isEmpty) return getParty(businessId, partyId);

    sets.add("updated_at = datetime('now')");
    params.addAll([partyId, businessId]);

    await _db.execute(
      'UPDATE parties SET ${sets.join(', ')} WHERE id = ? AND business_id = ?',
      params,
    );

    return getParty(businessId, partyId);
  }

  /// Delete a party (only if it has no transactions).
  ///
  /// Mirrors backend: soft-delete by deactivation is preferred,
  /// hard-delete only if no transactions reference this party.
  Future<void> deleteParty(String businessId, String partyId) async {
    final txCount = await _db.queryScalar(
      'SELECT COUNT(*) FROM transactions WHERE party_id = ? AND business_id = ?',
      [partyId, businessId],
    ) as int;

    if (txCount > 0) {
      throw Exception(
        'Cannot delete party with existing transactions. Deactivate instead.',
      );
    }

    await _db.execute(
      'DELETE FROM parties WHERE id = ? AND business_id = ?',
      [partyId, businessId],
    );
  }

  /// Get party statement — all transactions involving this party.
  ///
  /// Returns raw transaction rows sorted by date for statement display.
  Future<List<Map<String, dynamic>>> getStatement({
    required String businessId,
    required String partyId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final conditions = ['t.party_id = ?', 't.business_id = ?'];
    final params = <dynamic>[partyId, businessId];

    if (startDate != null) {
      conditions.add('t.date >= ?');
      params.add(dateToSql(startDate));
    }
    if (endDate != null) {
      conditions.add('t.date <= ?');
      params.add(dateToSql(endDate));
    }

    final where = conditions.join(' AND ');
    return _db.query(
      'SELECT t.* FROM transactions t WHERE $where ORDER BY t.date ASC, t.created_at ASC',
      params,
    );
  }

  /// Convert a raw SQLite row to a [Party] model.
  Party _rowToParty(Map<String, dynamic> row) => Party(
    id: row['id'] as String,
    businessId: row['business_id'] as String,
    name: row['name'] as String,
    partyType: row['party_type'] as String,
    phone: row['phone'] as String?,
    address: row['address'] as String?,
    notes: row['notes'] as String?,
    isActive: boolFromSql(row['is_active']),
    currentBalance: decimalFromSql(row['current_balance']),
    createdAt: dateTimeFromSql(row['created_at']),
    updatedAt: dateTimeFromSql(row['updated_at']),
  );
}
