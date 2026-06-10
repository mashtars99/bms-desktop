/// Party model — customer, vendor, or both.
///
/// Party roles are agnostic — `party_type` is for UI categorisation only (§4.3).
/// All monetary fields use [Decimal] for precision.
/// Spec reference: §7.1 (parties table).
library;

import 'package:decimal/decimal.dart';
import 'package:equatable/equatable.dart';

import '../utils/decimal_helpers.dart';

class Party extends Equatable {
  const Party({
    required this.id,
    required this.businessId,
    required this.name,
    required this.partyType,
    this.phone,
    this.address,
    this.notes,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
    // Computed fields from the backend
    this.currentBalance,
  });

  final String id;
  final String businessId;
  final String name;

  /// 'customer', 'vendor', or 'both' — UI categorisation only (§4.3).
  final String partyType;
  final String? phone;
  final String? address;
  final String? notes;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Current computed balance (populated by backend).
  final Decimal? currentBalance;

  factory Party.fromJson(Map<String, dynamic> json) => Party(
    id: json['id'] as String,
    businessId: json['business_id'] as String,
    name: json['name'] as String,
    partyType: json['party_type'] as String,
    phone: json['phone'] as String?,
    address: json['address'] as String?,
    notes: json['notes'] as String?,
    isActive: (json['is_active'] is bool)
        ? json['is_active'] as bool
        : ((json['is_active'] as int?) ?? 1) == 1,
    createdAt: json['created_at'] != null
        ? DateTime.parse(json['created_at'] as String)
        : null,
    updatedAt: json['updated_at'] != null
        ? DateTime.parse(json['updated_at'] as String)
        : null,
    currentBalance: json['current_balance'] != null
        ? toDecimal(json['current_balance'])
        : null,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'business_id': businessId,
    'name': name,
    'party_type': partyType,
    'phone': phone,
    'address': address,
    'notes': notes,
    'is_active': isActive,
    'created_at': createdAt?.toIso8601String(),
    'updated_at': updatedAt?.toIso8601String(),
    'current_balance': currentBalance?.toString(),
  };

  @override
  List<Object?> get props => [
    id,
    businessId,
    name,
    partyType,
    phone,
    address,
    notes,
    isActive,
    createdAt,
    updatedAt,
    currentBalance,
  ];
}
