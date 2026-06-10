/// Item model — inventory items, non-inventory items, and services.
///
/// All monetary fields use [Decimal] for precision.
/// Spec reference: §7.2 (items table).
library;

import 'package:decimal/decimal.dart';
import 'package:equatable/equatable.dart';

import '../utils/decimal_helpers.dart';

class Item extends Equatable {
  const Item({
    required this.id,
    required this.businessId,
    required this.name,
    this.sku,
    this.barcode,
    required this.itemType,
    this.unitOfMeasure,
    required this.purchasePrice,
    required this.salePrice,
    required this.taxRate,
    this.inventoryMethod,
    this.lowStockAlert,
    this.purchaseDescription,
    this.saleDescription,
    required this.isActive,
    this.averageCost,
    this.quantity,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String businessId;
  final String name;
  final String? sku;
  final String? barcode;

  /// 'inventory_item', 'non_inventory_item', or 'service'.
  final String itemType;
  final String? unitOfMeasure;
  final Decimal purchasePrice;
  final Decimal salePrice;

  /// Default tax rate for this item (percentage).
  final Decimal taxRate;

  /// 'fifo', 'weighted_average', or 'specific_id' — only for inventory items.
  final String? inventoryMethod;
  final int? lowStockAlert;
  final String? purchaseDescription;
  final String? saleDescription;
  final bool isActive;

  /// Computed weighted average cost (populated by backend).
  final Decimal? averageCost;

  /// Current stock quantity (populated by backend for inventory items).
  final Decimal? quantity;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Whether this item tracks inventory.
  bool get isInventoryItem => itemType == 'inventory_item';

  factory Item.fromJson(Map<String, dynamic> json) => Item(
    id: json['id'] as String,
    businessId: json['business_id'] as String,
    name: json['name'] as String,
    sku: json['sku'] as String?,
    barcode: json['barcode'] as String?,
    itemType: json['item_type'] as String,
    unitOfMeasure: json['unit_of_measure'] as String?,
    purchasePrice: toDecimal(json['purchase_price']),
    salePrice: toDecimal(json['sale_price']),
    taxRate: toDecimal(json['tax_rate']),
    inventoryMethod: json['inventory_method'] as String?,
    lowStockAlert: json['low_stock_alert'] as int?,
    purchaseDescription: json['purchase_description'] as String?,
    saleDescription: json['sale_description'] as String?,
    isActive: (json['is_active'] is bool)
        ? json['is_active'] as bool
        : ((json['is_active'] as int?) ?? 1) == 1,
    averageCost: json['average_cost'] != null
        ? toDecimal(json['average_cost'])
        : null,
    quantity: json['quantity'] != null ? toDecimal(json['quantity']) : null,
    createdAt: json['created_at'] != null
        ? DateTime.parse(json['created_at'] as String)
        : null,
    updatedAt: json['updated_at'] != null
        ? DateTime.parse(json['updated_at'] as String)
        : null,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'business_id': businessId,
    'name': name,
    'item_type': itemType,
    'unit_of_measure': unitOfMeasure,
    'purchase_price': purchasePrice.toString(),
    'sale_price': salePrice.toString(),
    'tax_rate': taxRate.toString(),
    'sku': sku,
    'barcode': barcode,
    'inventory_method': inventoryMethod,
    'low_stock_alert': lowStockAlert,
    'purchase_description': purchaseDescription,
    'sale_description': saleDescription,
    'is_active': isActive,
    'average_cost': averageCost?.toString(),
    'quantity': quantity?.toString(),
    'created_at': createdAt?.toIso8601String(),
    'updated_at': updatedAt?.toIso8601String(),
  };

  @override
  List<Object?> get props => [
    id,
    businessId,
    name,
    sku,
    barcode,
    itemType,
    unitOfMeasure,
    purchasePrice,
    salePrice,
    taxRate,
    inventoryMethod,
    lowStockAlert,
    purchaseDescription,
    saleDescription,
    isActive,
    averageCost,
    quantity,
    createdAt,
    updatedAt,
  ];
}
