library;

import '../../cubits/bank_accounts_cubit.dart';
import '../../cubits/expense_categories_cubit.dart';
import '../../cubits/items_cubit.dart';
import '../../cubits/parties_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_mdi/flutter_mdi.dart';

import '../../../../core/models/transaction.dart';
import '../../../../core/services/transaction_service.dart';
import '../../../../core/utils/service_locator.dart';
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
import '../widgets/toast.dart';
import '../../../../core/utils/error_formatter.dart';

const _typeToLabel = {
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

String transactionTypeLabel(String type) =>
    _typeToLabel[type] ?? type.replaceAll('_', ' ');

class TransactionEditHelper {
  TransactionEditHelper._();

  static Future<void> editTransaction({
    required BuildContext context,
    required String businessId,
    required String transactionId,
    required String transactionType,
  }) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      await Future.delayed(const Duration(milliseconds: 250));

      final txnMap = await sl<TransactionService>().getTransaction(
        businessId,
        transactionId,
      );
      
      if (txnMap == null) {
        throw Exception("Transaction not found");
      }
      
      final txn = Transaction.fromJson(txnMap);

      if (!context.mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      final formScreen = _buildUnifiedFormScreen(
        transactionType,
        businessId,
        txn,
      );

      if (formScreen == null) {
        AppToast.showError(
          context,
          'Edit not supported for: ${transactionTypeLabel(transactionType)}',
        );
        return;
      }

      final partiesCubit = context.read<PartiesCubit>();
      final itemsCubit = context.read<ItemsCubit>();
      
      // Some cubits might not be in the tree if we didn't inject them in desktop yet,
      // but let's assume they are available.
      final bankAccountsCubit = context.read<BankAccountsCubit?>();
      final expenseCategoriesCubit = context.read<ExpenseCategoriesCubit?>();

      final mdiController = context.read<MdiWindowController>();

      final windowId = 'edit_${transactionType}_$transactionId';

      mdiController.open(
        WindowEntry(
          id: windowId,
          title: 'Edit ${transactionTypeLabel(transactionType)}',
          content: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: partiesCubit),
              BlocProvider.value(value: itemsCubit),
              if (bankAccountsCubit != null) BlocProvider.value(value: bankAccountsCubit),
              if (expenseCategoriesCubit != null) BlocProvider.value(value: expenseCategoriesCubit),
            ],
            child: formScreen,
          ),
          initialSize: _getInitialSize(context, transactionType),
        ),
      );
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        AppToast.showError(context, ErrorFormatter.format(e, 'Failed to load transaction'));
      }
    }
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

  static Widget? _buildUnifiedFormScreen(
    String type,
    String businessId,
    Transaction txn,
  ) {
    return switch (type) {
      'sale_on_credit' => InvoiceFormScreen(
        businessId: businessId,
        initialData: txn,
      ),
      'sale_on_cash' => SaleReceiptFormScreen(
        businessId: businessId,
        initialData: txn,
      ),
      'purchase_on_credit' => BillFormScreen(
        businessId: businessId,
        initialData: txn,
      ),
      'purchase_on_cash' => PurchaseReceiptFormScreen(
        businessId: businessId,
        initialData: txn,
      ),
      'sale_return' => SalesReturnFormScreen(
        businessId: businessId,
        initialData: txn,
      ),
      'purchase_return' => PurchaseReturnFormScreen(
        businessId: businessId,
        initialData: txn,
      ),
      'payment_received' => PaymentFormScreen(
        businessId: businessId,
        initialData: txn,
        initialType: 'payment_received',
      ),
      'payment_sent' => PaymentFormScreen(
        businessId: businessId,
        initialData: txn,
        initialType: 'payment_sent',
      ),
      'expense' => ExpenseFormScreen(businessId: businessId, initialData: txn),
      'capital' => CapitalFormScreen(businessId: businessId),
      'bank_transfer' => BankTransferFormScreen(businessId: businessId),
      'cash_deposit' => CashDepositFormScreen(businessId: businessId),
      'cash_withdrawal' => CashWithdrawalFormScreen(businessId: businessId),
      _ => null,
    };
  }
}
