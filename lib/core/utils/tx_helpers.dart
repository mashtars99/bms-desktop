/// Transaction type constants and helpers for BMS Desktop.
///
/// Ported from backend: src/app/utils/tx_helpers.py
/// These constants define transaction categories, prefix mappings,
/// and type groupings used throughout the application.
library;

/// All 18 transaction types supported by BMS BIAK.
class TransactionTypes {
  TransactionTypes._();

  static const String saleOnCredit = 'sale_on_credit';
  static const String saleOnCash = 'sale_on_cash';
  static const String purchaseOnCredit = 'purchase_on_credit';
  static const String purchaseOnCash = 'purchase_on_cash';
  static const String saleReturn = 'sale_return';
  static const String purchaseReturn = 'purchase_return';
  static const String quickSale = 'quick_sale';
  static const String quickSaleReturn = 'quick_sale_return';
  static const String paymentReceived = 'payment_received';
  static const String paymentSent = 'payment_sent';
  static const String expense = 'expense';
  static const String capitalAddition = 'capital_addition';
  static const String capitalWithdrawal = 'capital_withdrawal';
  static const String cashDeposit = 'cash_deposit';
  static const String cashWithdrawal = 'cash_withdrawal';
  static const String bankTransfer = 'bank_transfer';
  static const String quantityAdjustment = 'quantity_adjustment';
  static const String opening = 'opening';

  /// All valid transaction type strings.
  static const Set<String> all = {
    saleOnCredit, saleOnCash,
    purchaseOnCredit, purchaseOnCash,
    saleReturn, purchaseReturn,
    quickSale, quickSaleReturn,
    paymentReceived, paymentSent,
    expense,
    capitalAddition, capitalWithdrawal,
    cashDeposit, cashWithdrawal,
    bankTransfer,
    quantityAdjustment,
    opening,
  };

  /// Transaction types that require a `paid_via` field in details.
  static const Set<String> paidViaTypes = {
    saleOnCash, quickSale, paymentReceived, capitalAddition,
    purchaseOnCash, quickSaleReturn, paymentSent, capitalWithdrawal, expense,
  };

  /// Transaction types that require a party.
  static const Set<String> partyRequiredTypes = {
    saleOnCredit, saleOnCash,
    purchaseOnCredit,
    paymentReceived, paymentSent,
    saleReturn, purchaseReturn,
  };

  /// Transaction types that have trade line items (sales, purchases, returns).
  static const Set<String> lineItemTypes = {
    saleOnCredit, saleOnCash,
    purchaseOnCredit, purchaseOnCash,
    saleReturn, purchaseReturn,
    quickSale, quickSaleReturn,
  };

  /// Transaction types that represent sales (stock out).
  static const Set<String> saleTypes = {
    saleOnCredit, saleOnCash, quickSale,
  };

  /// Transaction types that represent purchases (stock in).
  static const Set<String> purchaseTypes = {
    purchaseOnCredit, purchaseOnCash,
  };

  /// Map of transaction type → document_settings column name for prefix lookup.
  /// `null` means the type uses a hardcoded default prefix.
  static const Map<String, String?> typePrefixMap = {
    saleOnCredit: 'invoice_prefix',
    saleOnCash: 'sales_receipt_prefix',
    purchaseOnCredit: 'bill_prefix',
    purchaseOnCash: 'purchase_receipt_prefix',
    saleReturn: 'sales_return_prefix',
    purchaseReturn: 'purchase_return_prefix',
    paymentReceived: 'receipt_prefix',
    paymentSent: 'payment_voucher_prefix',
    expense: null,
    capitalAddition: null,
    capitalWithdrawal: null,
    cashDeposit: null,
    cashWithdrawal: null,
    bankTransfer: null,
    quantityAdjustment: null,
    opening: null,
    quickSale: null,
    quickSaleReturn: null,
  };

  /// Default prefixes for types without a dedicated document_settings column.
  static const Map<String, String> defaultPrefixes = {
    saleOnCredit: 'INV-',
    saleOnCash: 'SR-',
    purchaseOnCredit: 'BILL-',
    purchaseOnCash: 'PR-',
    saleReturn: 'SRET-',
    purchaseReturn: 'PRET-',
    paymentReceived: 'REC-',
    paymentSent: 'PV-',
    expense: 'EXP-',
    capitalAddition: 'CAP-',
    capitalWithdrawal: 'CDR-',
    cashDeposit: 'DEP-',
    cashWithdrawal: 'CWD-',
    bankTransfer: 'BT-',
    quantityAdjustment: 'ADJ-',
    opening: 'OPN-',
    quickSale: 'QS-',
    quickSaleReturn: 'QSR-',
  };
}

/// Checks whether a transaction affects a bank account.
/// Used to determine if bank denormalization rows need to be created.
bool doesAffectBank(Map<String, dynamic> txn) {
  final txType = txn['transaction_type'] as String;

  // These types always affect a bank account.
  if (txType == TransactionTypes.cashDeposit ||
      txType == TransactionTypes.cashWithdrawal ||
      txType == TransactionTypes.bankTransfer) {
    return true;
  }

  // Types with a `paid_via` field — check if paid via bank.
  final details = txn['details'] as Map<String, dynamic>? ?? {};
  if (TransactionTypes.paidViaTypes.contains(txType)) {
    final paidVia = details['paid_via'] as Map<String, dynamic>?;
    if (paidVia != null && paidVia['type'] == 'bank') {
      return true;
    }
  }

  // Opening transactions for bank accounts.
  if (txType == TransactionTypes.opening) {
    final openingDetails = details['opening'] as Map<String, dynamic>?;
    if (openingDetails?['sub_type'] == 'bank_account_opening') {
      return true;
    }
  }

  return false;
}
