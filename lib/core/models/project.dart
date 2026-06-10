/// Project model.
///
/// Projects are linked to a specific party (customer/vendor) and can be used
/// to group transactions.
/// Spec reference: §7.1.3 (Project/Job support).
library;

import 'package:equatable/equatable.dart';

class Project extends Equatable {
  const Project({
    required this.id,
    required this.businessId,
    required this.name,
    this.description,
    this.partyId,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String businessId;
  final String name;
  final String? description;
  final String? partyId;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory Project.fromJson(Map<String, dynamic> json) => Project(
    id: json['id'] as String,
    businessId: json['business_id'] as String,
    name: json['name'] as String,
    description: json['description'] as String?,
    partyId: json['party_id'] as String?,
    isActive: (json['is_active'] is bool)
        ? json['is_active'] as bool
        : ((json['is_active'] as int?) ?? 1) == 1,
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
    'description': description,
    'party_id': partyId,
    'is_active': isActive,
    'created_at': createdAt?.toIso8601String(),
    'updated_at': updatedAt?.toIso8601String(),
  };

  @override
  List<Object?> get props => [
    id,
    businessId,
    name,
    description,
    partyId,
    isActive,
    createdAt,
    updatedAt,
  ];
}
