/// Document settings service — invoice/bill numbering for desktop.
///
/// Manages document prefixes, start numbers, and auto-generation
/// of transaction numbers (e.g. INV-001, BILL-002).
library;

import '../database/database.dart';
import '../utils/tx_helpers.dart';

/// Manages document settings and transaction number generation.
class DocumentSettingsService {
  DocumentSettingsService(this._db);

  final DesktopDatabase _db;

  /// Get document settings for the business.
  Future<Map<String, dynamic>?> getDocumentSettings(String businessId) async {
    return _db.queryOne(
      'SELECT * FROM document_settings WHERE business_id = ?',
      [businessId],
    );
  }

  /// Update document settings.
  Future<void> updateDocumentSettings({
    required String businessId,
    String? invoicePrefix,
    int? invoiceStartNumber,
    String? billPrefix,
    String? salesReceiptPrefix,
    String? purchaseReceiptPrefix,
    String? salesReturnPrefix,
    String? purchaseReturnPrefix,
    String? receiptPrefix,
    String? paymentVoucherPrefix,
    String? defaultInvoiceTerms,
    String? defaultInvoiceNotes,
    int? defaultDueDays,
  }) async {
    final sets = <String>[];
    final params = <dynamic>[];

    if (invoicePrefix != null) { sets.add('invoice_prefix = ?'); params.add(invoicePrefix); }
    if (invoiceStartNumber != null) { sets.add('invoice_start_number = ?'); params.add(invoiceStartNumber); }
    if (billPrefix != null) { sets.add('bill_prefix = ?'); params.add(billPrefix); }
    if (salesReceiptPrefix != null) { sets.add('sales_receipt_prefix = ?'); params.add(salesReceiptPrefix); }
    if (purchaseReceiptPrefix != null) { sets.add('purchase_receipt_prefix = ?'); params.add(purchaseReceiptPrefix); }
    if (salesReturnPrefix != null) { sets.add('sales_return_prefix = ?'); params.add(salesReturnPrefix); }
    if (purchaseReturnPrefix != null) { sets.add('purchase_return_prefix = ?'); params.add(purchaseReturnPrefix); }
    if (receiptPrefix != null) { sets.add('receipt_prefix = ?'); params.add(receiptPrefix); }
    if (paymentVoucherPrefix != null) { sets.add('payment_voucher_prefix = ?'); params.add(paymentVoucherPrefix); }
    if (defaultInvoiceTerms != null) { sets.add('default_invoice_terms = ?'); params.add(defaultInvoiceTerms); }
    if (defaultInvoiceNotes != null) { sets.add('default_invoice_notes = ?'); params.add(defaultInvoiceNotes); }
    if (defaultDueDays != null) { sets.add('default_due_days = ?'); params.add(defaultDueDays); }

    if (sets.isEmpty) return;

    sets.add("updated_at = datetime('now')");
    params.add(businessId);

    await _db.execute(
      'UPDATE document_settings SET ${sets.join(', ')} WHERE business_id = ?',
      params,
    );
  }

  /// Generate the next transaction number for a given type.
  ///
  /// Algorithm (mirrors backend):
  ///   1. Look up the prefix from document_settings (or use default).
  ///   2. Find the MAX existing number for this type.
  ///   3. Increment by 1 and zero-pad to at least 3 digits.
  ///
  /// Example: INV-001, INV-002, INV-003...
  Future<String> getNextTransactionNumber({
    required String businessId,
    required String transactionType,
  }) async {
    // 1. Determine the prefix.
    String prefix = TransactionTypes.defaultPrefixes[transactionType] ?? 'TX-';

    // Check if a custom prefix is configured in document_settings.
    final settingsColumn = TransactionTypes.typePrefixMap[transactionType];
    if (settingsColumn != null) {
      final settings = await getDocumentSettings(businessId);
      if (settings != null && settings[settingsColumn] != null) {
        prefix = settings[settingsColumn] as String;
      }
    }

    // 2. Find the max existing number for this type.
    // Transaction numbers look like "INV-001", so we extract the numeric suffix.
    final existingRows = await _db.query(
      '''SELECT transaction_number FROM transactions
         WHERE business_id = ? AND transaction_type = ?
         ORDER BY created_at DESC LIMIT 1''',
      [businessId, transactionType],
    );

    int nextNum = 1;

    // For invoice type, check start number from settings.
    if (transactionType == TransactionTypes.saleOnCredit) {
      final settings = await getDocumentSettings(businessId);
      if (settings != null) {
        nextNum = (settings['invoice_start_number'] as int?) ?? 1;
      }
    }

    if (existingRows.isNotEmpty) {
      final lastNumber = existingRows.first['transaction_number'] as String;
      // Extract numeric suffix after the prefix.
      final numericPart = lastNumber.replaceFirst(prefix, '');
      final parsed = int.tryParse(numericPart);
      if (parsed != null) {
        nextNum = parsed + 1;
      }
    }

    // 3. Format with zero-padding (minimum 3 digits).
    final padded = nextNum.toString().padLeft(3, '0');
    return '$prefix$padded';
  }
}
