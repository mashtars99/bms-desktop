/// Business model for desktop — mirrors the local `businesses` table.
///
/// Desktop version excludes:
///   - ownerUserId (no multi-user)
///   - userRole / membership (single-user, full access)
///   - is_suspended (no server-side suspension)
library;

import 'package:equatable/equatable.dart';

import '../database/type_converters.dart';

class Business extends Equatable {
  const Business({
    required this.id,
    required this.name,
    this.category,
    this.businessType,
    this.logo,
    this.address,
    this.phone,
    this.email,
    required this.currency,
    required this.timezone,
    required this.isActive,
    this.createdAt,
  });

  final String id;
  final String name;
  final String? category;
  final String? businessType;
  final String? logo;
  final String? address;
  final String? phone;
  final String? email;
  final String currency;
  final String timezone;
  final bool isActive;
  final DateTime? createdAt;

  /// Create from a SQLite row map.
  /// Handles SQLite integer booleans (0/1).
  factory Business.fromJson(Map<String, dynamic> json) => Business(
    id: json['id'] as String,
    name: json['name'] as String,
    category: json['category'] as String?,
    businessType: json['business_type'] as String?,
    logo: json['logo'] as String?,
    address: json['address'] as String?,
    phone: json['phone'] as String?,
    email: json['email'] as String?,
    currency: (json['currency'] as String?) ?? 'PKR',
    timezone: (json['timezone'] as String?) ?? 'UTC',
    isActive: boolFromSql(json['is_active']),
    createdAt: dateTimeFromSql(json['created_at']),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    if (category != null) 'category': category,
    if (businessType != null) 'business_type': businessType,
    'currency': currency,
    'timezone': timezone,
    'is_active': isActive,
    if (logo != null) 'logo': logo,
    if (address != null) 'address': address,
    if (phone != null) 'phone': phone,
    if (email != null) 'email': email,
    if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
  };

  @override
  List<Object?> get props => [id, name, isActive];
}
