/// Transaction Row Actions widget.
///
/// Renders Edit / PDF / Delete icon buttons for use inside
/// a DataRow cell in transaction tables across all sections.
/// PDF button is only enabled for supported document types:
///   - sale_on_credit (invoice)
///   - sale_on_cash (sales receipt)
///   - payment_received (payment receipt)
library;

import 'package:flutter/material.dart';

import 'action_menu.dart';

/// Transaction types that have PDF document support.
const _pdfSupportedTypes = {
  'sale_on_credit',
  'sale_on_cash',
  'payment_received',
};

class TransactionRowActions extends StatelessWidget {
  const TransactionRowActions({
    super.key,
    required this.transactionType,
    required this.onEdit,
    required this.onDelete,
    this.onViewPdf,
  });

  /// The transaction_type string from the API (e.g. 'sale_on_credit').
  final String transactionType;

  /// Called when the user taps the edit button.
  final VoidCallback onEdit;

  /// Called when the user taps the delete button.
  final VoidCallback onDelete;

  /// Called when the user taps the PDF button.
  /// Only invoked for PDF-supported transaction types.
  final VoidCallback? onViewPdf;

  /// Whether this transaction type supports PDF generation.
  bool get _supportsPdf => _pdfSupportedTypes.contains(transactionType);

  @override
  Widget build(BuildContext context) {
    return ActionMenu(
      items: [
        ActionMenuItem(label: 'Edit', icon: Icons.edit_outlined, onTap: onEdit),
        if (_supportsPdf)
          ActionMenuItem(
            label: 'View PDF',
            icon: Icons.picture_as_pdf_outlined,
            onTap: onViewPdf ?? () {},
          ),
        ActionMenuItem(
          label: 'Delete',
          icon: Icons.delete_outline,
          isDestructive: true,
          onTap: onDelete,
        ),
      ],
    );
  }
}
