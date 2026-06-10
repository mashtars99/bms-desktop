/// Hardcoded document templates — 5 per document type.
///
/// These are static constants used for template selection in BIAK settings.
/// The [id] is stored in the backend as the business's default.
/// Actual PDF rendering logic reads the style config from these constants.
library;

import 'package:flutter/material.dart';

/// Represents a document template for PDF generation.
class DocumentTemplate {
  const DocumentTemplate({
    required this.id,
    required this.name,
    required this.documentType,
    required this.tier,
    required this.description,
    required this.icon,
    required this.primaryColor,
  });

  /// Unique ID stored in backend, e.g. 'invoice_classic'
  final String id;

  /// Human-readable name, e.g. 'Classic'
  final String name;

  /// Document type: 'invoice', 'sales_receipt', 'payment_receipt'
  final String documentType;

  /// 'free' or 'premium'
  final String tier;

  /// Short description of the template style
  final String description;

  /// Icon to display in the template picker
  final IconData icon;

  /// Primary accent color for the template preview
  final Color primaryColor;

  /// Whether this template requires a pro subscription
  bool get isPremium => tier == 'premium';
}

// ── Invoice Templates ───────────────────────────────────────────────────

const invoiceTemplates = [
  DocumentTemplate(
    id: 'invoice_classic',
    name: 'Classic',
    documentType: 'invoice',
    tier: 'free',
    description: 'Clean black & white, traditional layout',
    icon: Icons.description_outlined,
    primaryColor: Color(0xFF1A1A1A),
  ),
  DocumentTemplate(
    id: 'invoice_modern',
    name: 'Modern',
    documentType: 'invoice',
    tier: 'free',
    description: 'Bold header bar with accent highlights',
    icon: Icons.auto_awesome_outlined,
    primaryColor: Color(0xFF3B82F6),
  ),
  DocumentTemplate(
    id: 'invoice_compact',
    name: 'Compact',
    documentType: 'invoice',
    tier: 'free',
    description: 'Dense layout, fits more items per page',
    icon: Icons.view_compact_outlined,
    primaryColor: Color(0xFF6B7280),
  ),
  DocumentTemplate(
    id: 'invoice_professional',
    name: 'Professional',
    documentType: 'invoice',
    tier: 'premium',
    description: 'Colored sidebar with structured sections',
    icon: Icons.workspace_premium_outlined,
    primaryColor: Color(0xFF059669),
  ),
  DocumentTemplate(
    id: 'invoice_elegant',
    name: 'Elegant',
    documentType: 'invoice',
    tier: 'premium',
    description: 'Refined typography with premium spacing',
    icon: Icons.diamond_outlined,
    primaryColor: Color(0xFF7C3AED),
  ),
];

// ── Sales Receipt Templates ─────────────────────────────────────────────

const salesReceiptTemplates = [
  DocumentTemplate(
    id: 'sales_receipt_classic',
    name: 'Classic',
    documentType: 'sales_receipt',
    tier: 'free',
    description: 'Clean black & white receipt layout',
    icon: Icons.description_outlined,
    primaryColor: Color(0xFF1A1A1A),
  ),
  DocumentTemplate(
    id: 'sales_receipt_modern',
    name: 'Modern',
    documentType: 'sales_receipt',
    tier: 'free',
    description: 'Bold header with accent color highlights',
    icon: Icons.auto_awesome_outlined,
    primaryColor: Color(0xFF3B82F6),
  ),
  DocumentTemplate(
    id: 'sales_receipt_compact',
    name: 'Compact',
    documentType: 'sales_receipt',
    tier: 'free',
    description: 'Minimal layout for quick receipts',
    icon: Icons.view_compact_outlined,
    primaryColor: Color(0xFF6B7280),
  ),
  DocumentTemplate(
    id: 'sales_receipt_professional',
    name: 'Professional',
    documentType: 'sales_receipt',
    tier: 'premium',
    description: 'Branded look with structured sections',
    icon: Icons.workspace_premium_outlined,
    primaryColor: Color(0xFF059669),
  ),
  DocumentTemplate(
    id: 'sales_receipt_elegant',
    name: 'Elegant',
    documentType: 'sales_receipt',
    tier: 'premium',
    description: 'Premium feel with refined typography',
    icon: Icons.diamond_outlined,
    primaryColor: Color(0xFF7C3AED),
  ),
];

// ── Payment Receipt Templates ───────────────────────────────────────────

const paymentReceiptTemplates = [
  DocumentTemplate(
    id: 'payment_receipt_classic',
    name: 'Classic',
    documentType: 'payment_receipt',
    tier: 'free',
    description: 'Simple payment acknowledgment layout',
    icon: Icons.description_outlined,
    primaryColor: Color(0xFF1A1A1A),
  ),
  DocumentTemplate(
    id: 'payment_receipt_modern',
    name: 'Modern',
    documentType: 'payment_receipt',
    tier: 'free',
    description: 'Clean design with accent highlights',
    icon: Icons.auto_awesome_outlined,
    primaryColor: Color(0xFF3B82F6),
  ),
  DocumentTemplate(
    id: 'payment_receipt_compact',
    name: 'Compact',
    documentType: 'payment_receipt',
    tier: 'free',
    description: 'Compact receipt for quick printing',
    icon: Icons.view_compact_outlined,
    primaryColor: Color(0xFF6B7280),
  ),
  DocumentTemplate(
    id: 'payment_receipt_professional',
    name: 'Professional',
    documentType: 'payment_receipt',
    tier: 'premium',
    description: 'Professional branded payment receipt',
    icon: Icons.workspace_premium_outlined,
    primaryColor: Color(0xFF059669),
  ),
  DocumentTemplate(
    id: 'payment_receipt_elegant',
    name: 'Elegant',
    documentType: 'payment_receipt',
    tier: 'premium',
    description: 'Elegant payment receipt with premium styling',
    icon: Icons.diamond_outlined,
    primaryColor: Color(0xFF7C3AED),
  ),
];

/// All templates indexed by document type for easy lookup.
const allTemplates = {
  'invoice': invoiceTemplates,
  'sales_receipt': salesReceiptTemplates,
  'payment_receipt': paymentReceiptTemplates,
};

/// Find a template by its ID across all document types.
DocumentTemplate? findTemplateById(String id) {
  for (final list in allTemplates.values) {
    for (final t in list) {
      if (t.id == id) return t;
    }
  }
  return null;
}
