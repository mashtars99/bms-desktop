import 'package:flutter/material.dart';
import 'package:flutter_mdi/flutter_mdi.dart';
import 'package:provider/provider.dart';

import '../../transactions/bank_transfer_form_screen.dart';
import '../../transactions/bill_form_screen.dart';
import '../../transactions/capital_form_screen.dart';
import '../../transactions/cash_deposit_form_screen.dart';
import '../../transactions/cash_withdrawal_form_screen.dart';
import '../../transactions/expense_form_screen.dart';
import '../../transactions/invoice_form_screen.dart';
import '../../transactions/payment_form_screen.dart';
import '../../transactions/purchase_receipt_form_screen.dart';
import '../../transactions/purchase_return_form_screen.dart';
import '../../transactions/sale_receipt_form_screen.dart';
import '../../transactions/sales_return_form_screen.dart';

class TransactionCreateHelper {
  TransactionCreateHelper._();

  static void openCreateForm({
    required BuildContext context,
    required String businessId,
    required String transactionType,
    String? partyTypeFilter,
  }) {
    final formScreen = _buildFormScreen(
      transactionType,
      businessId,
      partyTypeFilter,
    );
    if (formScreen == null) return;

    final mdiController = context.read<MdiWindowController>();

    final windowId = 'create_${transactionType}_${DateTime.now().millisecondsSinceEpoch}';

    mdiController.open(
      WindowEntry(
        id: windowId,
        title: 'New ${_typeToLabel[transactionType] ?? transactionType.replaceAll('_', ' ')}',
        content: formScreen,
        initialSize: _getInitialSize(context, transactionType),
      ),
    );
  }

  static Size _getInitialSize(BuildContext context, String type) {
    final hasLineItems = const {
      'sale_on_credit',
      'sale_on_cash',
      'purchase_on_credit',
      'purchase_on_cash',
      'sale_return',
      'purchase_return',
      'expense',
    }.contains(type);

    if (hasLineItems) {
      final screenSize = MediaQuery.sizeOf(context);
      return Size(screenSize.width * 0.8, screenSize.height * 0.7);
    }
    return const Size(800, 600);
  }

  static const _typeToLabel = {
    'sale_on_credit': 'Invoice',
    'sale_on_cash': 'Sale Receipt',
    'purchase_on_credit': 'Bill',
    'purchase_on_cash': 'Purchase Receipt',
    'sale_return': 'Sales Return',
    'purchase_return': 'Purchase Return',
    'payment_received': 'Payment Received',
    'payment_sent': 'Payment Sent',
    'expense': 'Expense',
    'capital_addition': 'Capital Addition',
    'capital_withdrawal': 'Capital Withdrawal',
    'bank_transfer': 'Bank Transfer',
    'cash_deposit': 'Cash Deposit',
    'cash_withdrawal': 'Cash Withdrawal',
    'quantity_adjustment': 'Inventory Adjustment',
    'opening': 'Opening Balance',
  };

  static Widget? _buildFormScreen(
    String type,
    String businessId,
    String? partyTypeFilter,
  ) {
    return switch (type) {
      'sale_on_credit' => InvoiceFormScreen(
        businessId: businessId,
      ),
      'sale_on_cash' => SaleReceiptFormScreen(
        businessId: businessId,
      ),
      'purchase_on_credit' => BillFormScreen(
        businessId: businessId,
      ),
      'purchase_on_cash' => PurchaseReceiptFormScreen(
        businessId: businessId,
      ),
      'sale_return' => SalesReturnFormScreen(
        businessId: businessId,
      ),
      'purchase_return' => PurchaseReturnFormScreen(
        businessId: businessId,
      ),
      'payment_received' => PaymentFormScreen(
        businessId: businessId,
      ),
      'payment_sent' => PaymentFormScreen(
        businessId: businessId,
      ),
      'expense' => ExpenseFormScreen(businessId: businessId),
      // 'capital_addition' => CapitalAdditionFormScreen(businessId: businessId),
      // 'capital_withdrawal' => CapitalWithdrawalFormScreen(
      //   businessId: businessId,
      // ),
      'capital' => CapitalFormScreen(businessId: businessId),
      'bank_transfer' => BankTransferFormScreen(businessId: businessId),
      'cash_deposit' => CashDepositFormScreen(businessId: businessId),
      'cash_withdrawal' => CashWithdrawalFormScreen(businessId: businessId),
      // 'quantity_adjustment' => InventoryAdjustmentFormScreen(
      //   businessId: businessId,
      // ),
      // 'quick_sale' => QuickScreen(businessId: businessId),
      // 'quick_sale_return' => QuickScreen(businessId: businessId),
      _ => null,
    };
  }
}
