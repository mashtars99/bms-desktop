/// Expense category service — simple CRUD for desktop.
///
/// Ported from backend: src/app/services/expense_category_service.py
library;

import 'package:uuid/uuid.dart';

import '../database/database.dart';
import '../database/type_converters.dart';
import '../models/models.dart';

/// Manages expense category CRUD.
class ExpenseCategoryService {
  ExpenseCategoryService(this._db);

  final DesktopDatabase _db;
  static const _uuid = Uuid();

  /// Create a new expense category.
  Future<ExpenseCategory> createExpenseCategory({
    required String businessId,
    required String name,
    String? description,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toIso8601String();

    await _db.execute(
      '''INSERT INTO expense_categories
         (id, business_id, name, description, is_active, created_at, updated_at)
         VALUES (?, ?, ?, ?, 1, ?, ?)''',
      [id, businessId, name, description, now, now],
    );

    return (await getExpenseCategory(businessId, id))!;
  }

  /// List expense categories with optional filters.
  Future<(List<ExpenseCategory>, int)> listExpenseCategories({
    required String businessId,
    bool? isActive,
    String? search,
    int page = 1,
    int perPage = 50,
  }) async {
    final conditions = ['business_id = ?'];
    final params = <dynamic>[businessId];

    if (isActive != null) {
      conditions.add('is_active = ?');
      params.add(boolToSql(isActive));
    }

    if (search != null && search.isNotEmpty) {
      conditions.add('name LIKE ?');
      params.add('%$search%');
    }

    final where = conditions.join(' AND ');

    final total = await _db.queryScalar(
      'SELECT COUNT(*) FROM expense_categories WHERE $where', params,
    ) as int;

    final offset = (page - 1) * perPage;
    final rows = await _db.query(
      'SELECT * FROM expense_categories WHERE $where ORDER BY name ASC LIMIT ? OFFSET ?',
      [...params, perPage, offset],
    );

    return (rows.map(_rowToCategory).toList(), total);
  }

  /// Get a single expense category by ID.
  Future<ExpenseCategory?> getExpenseCategory(
    String businessId,
    String categoryId,
  ) async {
    final row = await _db.queryOne(
      'SELECT * FROM expense_categories WHERE id = ? AND business_id = ?',
      [categoryId, businessId],
    );
    return row != null ? _rowToCategory(row) : null;
  }

  /// Update expense category fields.
  Future<ExpenseCategory?> updateExpenseCategory({
    required String businessId,
    required String categoryId,
    String? name,
    String? description,
    bool? isActive,
  }) async {
    final sets = <String>[];
    final params = <dynamic>[];

    if (name != null) { sets.add('name = ?'); params.add(name); }
    if (description != null) { sets.add('description = ?'); params.add(description); }
    if (isActive != null) { sets.add('is_active = ?'); params.add(boolToSql(isActive)); }

    if (sets.isEmpty) return getExpenseCategory(businessId, categoryId);

    sets.add("updated_at = datetime('now')");
    params.addAll([categoryId, businessId]);

    await _db.execute(
      'UPDATE expense_categories SET ${sets.join(', ')} WHERE id = ? AND business_id = ?',
      params,
    );

    return getExpenseCategory(businessId, categoryId);
  }

  /// Delete an expense category (only if no transactions reference it).
  Future<void> deleteExpenseCategory(String businessId, String categoryId) async {
    final txCount = await _db.queryScalar(
      'SELECT COUNT(*) FROM expense_category_transactions WHERE expense_category_id = ?',
      [categoryId],
    ) as int;

    if (txCount > 0) {
      throw Exception(
        'Cannot delete expense category with existing transactions. Deactivate instead.',
      );
    }

    await _db.execute(
      'DELETE FROM expense_categories WHERE id = ? AND business_id = ?',
      [categoryId, businessId],
    );
  }

  /// Convert a raw SQLite row to an [ExpenseCategory] model.
  ExpenseCategory _rowToCategory(Map<String, dynamic> row) => ExpenseCategory(
    id: row['id'] as String,
    businessId: row['business_id'] as String,
    name: row['name'] as String,
    description: row['description'] as String?,
    isActive: boolFromSql(row['is_active']),
  );
}
