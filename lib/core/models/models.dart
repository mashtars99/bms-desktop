/// Supporting models: BankAccount, ExpenseCategory, Lot, StockMovement.
///
/// All monetary fields use [Decimal] for precision.
/// Desktop version — excludes online-only models (AppNotification,
/// LiveShare, Membership).
library;

export 'business.dart';
export 'document_template.dart';
export 'item.dart';
export 'party.dart';
export 'project.dart';
export 'transaction.dart';

import 'package:decimal/decimal.dart';
import 'package:equatable/equatable.dart';

import '../utils/decimal_helpers.dart';

// ── BankAccount ─────────────────────────────────────────────────────
/// Spec reference: §7.5 (bank_accounts table).
class BankAccount extends Equatable {
  const BankAccount({
    required this.id,
    required this.businessId,
    required this.name,
    required this.bankName,
    required this.currency,
    this.accountNumber,
    this.iban,
    required this.isActive,
    this.accountType,
    this.currentBalance,
  });

  final String id, businessId, name, bankName, currency;
  final String? accountNumber, iban, accountType;
  final Decimal? currentBalance;
  final bool isActive;

  factory BankAccount.fromJson(Map<String, dynamic> j) => BankAccount(
    id: j['id'] as String,
    businessId: j['business_id'] as String,
    name: j['name'] as String,
    bankName: j['bank_name'] as String,
    currency: j['currency'] as String? ?? 'PKR',
    accountNumber: j['account_number'] as String?,
    iban: j['iban'] as String?,
    accountType: j['account_type'] as String?,
    currentBalance: j['current_balance'] != null
        ? toDecimal(j['current_balance'])
        : null,
    isActive: (j['is_active'] is bool)
        ? j['is_active'] as bool
        : (j['is_active'] as int?) == 1,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'business_id': businessId,
    'name': name,
    'bank_name': bankName,
    'currency': currency,
    'account_number': accountNumber,
    'iban': iban,
    'account_type': accountType,
    'current_balance': currentBalance?.toString(),
    'is_active': isActive,
  };

  @override
  List<Object?> get props => [
    id, businessId, name, bankName, currency,
    accountNumber, iban, accountType, currentBalance, isActive,
  ];
}

// ── ExpenseCategory ─────────────────────────────────────────────────
/// Spec reference: §7.7 (expense_categories table).
class ExpenseCategory extends Equatable {
  const ExpenseCategory({
    required this.id,
    required this.businessId,
    required this.name,
    this.description,
    required this.isActive,
  });

  final String id, businessId, name;
  final String? description;
  final bool isActive;

  factory ExpenseCategory.fromJson(Map<String, dynamic> j) => ExpenseCategory(
    id: j['id'] as String,
    businessId: j['business_id'] as String,
    name: j['name'] as String,
    description: j['description'] as String?,
    isActive: (j['is_active'] is bool)
        ? j['is_active'] as bool
        : (j['is_active'] as int?) == 1,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'business_id': businessId,
    'name': name,
    'description': description,
    'is_active': isActive,
  };

  @override
  List<Object?> get props => [id, businessId, name, description, isActive];
}

// ── Lot ─────────────────────────────────────────────────────────────
/// Inventory lot for FIFO/Specific ID costing.
/// Spec reference: §7.10 (lots table).
class Lot extends Equatable {
  const Lot({
    required this.id,
    required this.itemId,
    this.lotNumber,
    this.serialNumber,
    required this.quantity,
    required this.quantityRemaining,
    required this.unitCost,
    required this.date,
  });

  final String id, itemId;
  final String? lotNumber, serialNumber;
  final Decimal quantity, quantityRemaining, unitCost;
  final DateTime date;

  factory Lot.fromJson(Map<String, dynamic> j) => Lot(
    id: j['id'] as String,
    itemId: j['item_id'] as String,
    lotNumber: j['lot_number'] as String?,
    serialNumber: j['serial_number'] as String?,
    quantity: toDecimal(j['quantity']),
    quantityRemaining: toDecimal(j['quantity_remaining']),
    unitCost: toDecimal(j['unit_cost']),
    date: DateTime.parse(j['date'] as String),
  );

  @override
  List<Object?> get props => [id, quantityRemaining];
}

// ── StockMovement ───────────────────────────────────────────────────
/// Records inventory movement history.
/// Spec reference: §7.11 (stock_movements table).
class StockMovement extends Equatable {
  const StockMovement({
    required this.id,
    required this.itemId,
    required this.movementType,
    required this.date,
    required this.quantityIn,
    required this.quantityOut,
    required this.unitCost,
    required this.runningQuantity,
    required this.runningValue,
  });

  final String id, itemId, movementType;
  final DateTime date;
  final Decimal quantityIn, quantityOut, unitCost, runningQuantity, runningValue;

  factory StockMovement.fromJson(Map<String, dynamic> j) => StockMovement(
    id: j['id'] as String,
    itemId: j['item_id'] as String,
    movementType: j['movement_type'] as String,
    date: DateTime.parse(j['date'] as String),
    quantityIn: toDecimal(j['quantity_in']),
    quantityOut: toDecimal(j['quantity_out']),
    unitCost: toDecimal(j['unit_cost']),
    runningQuantity: toDecimal(j['running_quantity']),
    runningValue: toDecimal(j['running_value']),
  );

  @override
  List<Object?> get props => [id, movementType];
}
