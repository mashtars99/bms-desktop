/// Item service — CRUD + inventory management for desktop.
///
/// Ported from backend: src/app/services/item_service.py
/// Handles inventory items, non-inventory items, and services.
library;

import 'package:decimal/decimal.dart';
import 'package:uuid/uuid.dart';

import 'dart:convert';
import '../database/database.dart';
import '../database/type_converters.dart';
import '../models/item.dart';
import 'transaction_service.dart';
import '../models/item.dart';

/// Manages item CRUD and inventory queries.
class ItemService {
  ItemService(this._db);

  final DesktopDatabase _db;
  static const _uuid = Uuid();

  /// Create a new item.
  Future<Item> createItem({
    required String businessId,
    required String name,
    required String itemType,
    String? sku,
    String? barcode,
    String? unitOfMeasure,
    Decimal? purchasePrice,
    Decimal? salePrice,
    Decimal? taxRate,
    String? inventoryMethod,
    int? lowStockAlert,
    String? purchaseDescription,
    String? saleDescription,
    Decimal? openingQuantity,
    Decimal? openingUnitCost,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now().toIso8601String();

    await _db.db.transaction((txn) async {
      await txn.rawInsert(
        '''INSERT INTO items
           (id, business_id, name, sku, barcode, item_type, unit_of_measure,
            purchase_price, sale_price, tax_rate, inventory_method,
            low_stock_alert, purchase_description, sale_description,
            is_active, average_cost, quantity, created_at, updated_at)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1, '0.00', '0.0000', ?, ?)''',
        [
          id, businessId, name, sku, barcode, itemType,
          unitOfMeasure ?? 'pcs',
          decimalToSql(purchasePrice ?? Decimal.zero),
          decimalToSql(salePrice ?? Decimal.zero),
          decimalToSql(taxRate ?? Decimal.zero),
          inventoryMethod,
          lowStockAlert, purchaseDescription, saleDescription,
          now, now,
        ],
      );

      // Handle opening inventory
      if (itemType == 'inventory_item' &&
          openingQuantity != null &&
          openingQuantity > Decimal.zero) {
        
        final cost = openingUnitCost ?? Decimal.zero;
        final totalAmount = openingQuantity * cost;
        final transactionService = TransactionService(_db);
        
        // 1. Generate opening transaction number
        final txnNumber = await transactionService.generateTransactionNumber(
          txn, businessId, 'opening',
        );

        // 2. Insert opening transaction
        final txnId = _uuid.v4();
        final detailsJson = jsonEncode({
          'opening': {
            'sub_type': 'item_opening',
            'entity_id': id,
          }
        });
        
        await txn.rawInsert(
          '''INSERT INTO transactions
             (id, business_id, transaction_type, transaction_number, date,
              subtotal, discount_amount, tax_amount, total_amount,
              details, created_by, created_at, updated_at)
             VALUES (?, ?, ?, ?, ?, ?, '0.00', '0.00', ?, ?, 'local_user', ?, ?)''',
          [
            txnId, businessId, 'opening', txnNumber, now.substring(0, 10),
            decimalToSql(totalAmount), decimalToSql(totalAmount),
            detailsJson, now, now,
          ],
        );

        // 3. Create lot for FIFO and Specific ID
        String? lotId;
        if (inventoryMethod == 'fifo' || inventoryMethod == 'specific_id') {
          lotId = _uuid.v4();
          await txn.rawInsert(
            '''INSERT INTO lots
               (id, business_id, item_id, transaction_id, lot_number,
                quantity, quantity_remaining, unit_cost, date, created_at)
               VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)''',
            [
              lotId, businessId, id, txnId, 'Opening',
              decimalToSql(openingQuantity), decimalToSql(openingQuantity),
              decimalToSql(cost), now.substring(0, 10), now,
            ]
          );
        }

        // 4. Insert stock movement
        final movId = _uuid.v4();
        await txn.rawInsert(
          '''INSERT INTO stock_movements
             (id, business_id, item_id, transaction_id, lot_id, movement_type,
              quantity_in, quantity_out, unit_cost, date, created_at)
             VALUES (?, ?, ?, ?, ?, ?, ?, '0.0000', ?, ?, ?)''',
          [
            movId, businessId, id, txnId, lotId, 'opening',
            decimalToSql(openingQuantity), decimalToSql(cost),
            now.substring(0, 10), now,
          ]
        );

        // 5. Update item balances
        await txn.rawUpdate(
          '''UPDATE items
             SET quantity = ?, average_cost = ?
             WHERE id = ? AND business_id = ?''',
          [
            decimalToSql(openingQuantity),
            decimalToSql(cost),
            id, businessId,
          ]
        );
      }
    });

    return (await getItem(businessId, id))!;
  }

  /// List items with optional filters and pagination.
  Future<(List<Item>, int)> listItems({
    required String businessId,
    String? itemType,
    String? search,
    bool? isActive,
    int page = 1,
    int perPage = 50,
  }) async {
    final conditions = ['business_id = ?'];
    final params = <dynamic>[businessId];

    if (itemType != null) {
      conditions.add('item_type = ?');
      params.add(itemType);
    }

    if (search != null && search.isNotEmpty) {
      conditions.add('(name LIKE ? OR sku LIKE ? OR barcode LIKE ?)');
      params.addAll(['%$search%', '%$search%', '%$search%']);
    }

    if (isActive != null) {
      conditions.add('is_active = ?');
      params.add(boolToSql(isActive));
    }

    final where = conditions.join(' AND ');

    final total = await _db.queryScalar(
      'SELECT COUNT(*) FROM items WHERE $where', params,
    ) as int;

    final offset = (page - 1) * perPage;
    final rows = await _db.query(
      'SELECT * FROM items WHERE $where ORDER BY name ASC LIMIT ? OFFSET ?',
      [...params, perPage, offset],
    );

    return (rows.map((r) => Item.fromJson(r)).toList(), total);
  }

  /// Get a single item by ID.
  Future<Item?> getItem(String businessId, String itemId) async {
    final row = await _db.queryOne(
      'SELECT * FROM items WHERE id = ? AND business_id = ?',
      [itemId, businessId],
    );
    return row != null ? Item.fromJson(row) : null;
  }

  /// Look up an item by barcode.
  Future<Item?> getItemByBarcode(String businessId, String barcode) async {
    final row = await _db.queryOne(
      'SELECT * FROM items WHERE barcode = ? AND business_id = ?',
      [barcode, businessId],
    );
    return row != null ? Item.fromJson(row) : null;
  }

  /// Update item fields.
  Future<Item?> updateItem({
    required String businessId,
    required String itemId,
    String? name,
    String? sku,
    String? barcode,
    String? unitOfMeasure,
    Decimal? purchasePrice,
    Decimal? salePrice,
    Decimal? taxRate,
    String? inventoryMethod,
    int? lowStockAlert,
    String? purchaseDescription,
    String? saleDescription,
    bool? isActive,
  }) async {
    final sets = <String>[];
    final params = <dynamic>[];

    if (name != null) { sets.add('name = ?'); params.add(name); }
    if (sku != null) { sets.add('sku = ?'); params.add(sku); }
    if (barcode != null) { sets.add('barcode = ?'); params.add(barcode); }
    if (unitOfMeasure != null) { sets.add('unit_of_measure = ?'); params.add(unitOfMeasure); }
    if (purchasePrice != null) { sets.add('purchase_price = ?'); params.add(decimalToSql(purchasePrice)); }
    if (salePrice != null) { sets.add('sale_price = ?'); params.add(decimalToSql(salePrice)); }
    if (taxRate != null) { sets.add('tax_rate = ?'); params.add(decimalToSql(taxRate)); }
    if (inventoryMethod != null) { sets.add('inventory_method = ?'); params.add(inventoryMethod); }
    if (lowStockAlert != null) { sets.add('low_stock_alert = ?'); params.add(lowStockAlert); }
    if (purchaseDescription != null) { sets.add('purchase_description = ?'); params.add(purchaseDescription); }
    if (saleDescription != null) { sets.add('sale_description = ?'); params.add(saleDescription); }
    if (isActive != null) { sets.add('is_active = ?'); params.add(boolToSql(isActive)); }

    if (sets.isEmpty) return getItem(businessId, itemId);

    sets.add("updated_at = datetime('now')");
    params.addAll([itemId, businessId]);

    await _db.execute(
      'UPDATE items SET ${sets.join(', ')} WHERE id = ? AND business_id = ?',
      params,
    );

    return getItem(businessId, itemId);
  }

  /// Delete an item (only if no transaction lines reference it).
  Future<void> deleteItem(String businessId, String itemId) async {
    final lineCount = await _db.queryScalar(
      'SELECT COUNT(*) FROM transaction_lines WHERE item_id = ?',
      [itemId],
    ) as int;

    if (lineCount > 0) {
      throw Exception(
        'Cannot delete item with existing transactions. Deactivate instead.',
      );
    }

    await _db.execute(
      'DELETE FROM items WHERE id = ? AND business_id = ?',
      [itemId, businessId],
    );
  }

  /// Get low stock items (inventory items with quantity below alert threshold).
  Future<List<Item>> getLowStockItems(String businessId) async {
    final rows = await _db.query(
      '''SELECT * FROM items
         WHERE business_id = ? AND item_type = 'inventory_item'
           AND is_active = 1 AND low_stock_alert IS NOT NULL
           AND CAST(quantity AS REAL) <= low_stock_alert
         ORDER BY name ASC''',
      [businessId],
    );
    return rows.map((r) => Item.fromJson(r)).toList();
  }

  /// Get item movements
  Future<List<Map<String, dynamic>>> getItemMovements(String businessId, String itemId) async {
    return _db.query(
      'SELECT * FROM stock_movements WHERE business_id = ? AND item_id = ? ORDER BY date DESC, created_at DESC',
      [businessId, itemId],
    );
  }

  /// Get item lots
  Future<List<Map<String, dynamic>>> getItemLots(String businessId, String itemId) async {
    return _db.query(
      'SELECT * FROM lots WHERE business_id = ? AND item_id = ? ORDER BY date DESC, created_at DESC',
      [businessId, itemId],
    );
  }
}
