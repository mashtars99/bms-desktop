/// Expense Form — creates an `expense` transaction.
///
/// Composes: ExpenseCategorySelector, PaymentMethodSelector, AmountField,
/// TransactionDatePicker, ReferenceField, NotesAndTermsSection.
///
/// Spec reference: §15.1.4
library;

import '../../../core/utils/service_locator.dart';

import '../../../core/models/models.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../../../core/services/expense_category_service.dart';
import '../../../core/utils/responsive_form_helpers.dart';

import '../../../core/services/transaction_service.dart';

import '../shared/widgets/amount_field.dart';
import '../shared/widgets/description_field.dart';
import '../shared/widgets/expense_category_selector.dart';
import '../shared/widgets/notes_and_terms_section.dart';
import '../shared/widgets/payment_method_selector.dart';
import '../shared/widgets/reference_field.dart';
import '../shared/widgets/toast.dart';
import '../../../core/utils/error_formatter.dart';
import '../shared/widgets/transaction_date_picker.dart';
import '../shared/widgets/transaction_form_shell.dart';

class ExpenseFormScreen extends StatefulWidget {
  const ExpenseFormScreen({
    super.key,
    required this.businessId,
    this.initialData,
  });
  final String businessId;
  final Transaction? initialData;
  @override
  State<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends State<ExpenseFormScreen> {
  bool get isEditing => widget.initialData != null;

  bool _isLoading = true, _isSaving = false;
  List<ExpenseCategory> _categories = [];
  String? _selectedCategoryId,
      _selectedBankAccountId,
      _reference,
      _notes,
      _description;
  DateTime _date = DateTime.now();
  String _paidVia = 'cash';
  Decimal _amount = Decimal.zero;

  @override
  void initState() {
    super.initState();
    _prefill();
    _loadData();
  }

  void _prefill() {
    if (!isEditing) return;
    final tx = widget.initialData!;
    _selectedCategoryId = tx.expenseCategoryId;
    _paidVia = tx.paidVia ?? 'cash';
    _selectedBankAccountId = tx.bankAccountId;
    _reference = tx.reference ?? tx.details?['reference']?.toString();
    _notes = tx.notes;
    _description = tx.details?['description']?.toString();
    _date = tx.date;
    _amount = tx.totalAmount;
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final f = await Future.wait([
        sl<ExpenseCategoryService>().listExpenseCategories(businessId: widget.businessId),
      ]);
      if (mounted) {
        setState(() {
          _categories = f[0].$1;
        });
      }
    } catch (e) {
      debugPrint('Load error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _save() async {
    if (_selectedCategoryId == null) {
      AppToast.showError(context, 'Please select a category');
      return;
    }
    if (_amount <= Decimal.zero) {
      AppToast.showError(context, 'Amount must be greater than 0');
      return;
    }
    if (_paidVia == 'bank_account' && _selectedBankAccountId == null) {
      AppToast.showError(context, 'Please select a bank account');
      return;
    }
    setState(() => _isSaving = true);
    try {
      final payload = {
        'transaction_type': 'expense',
        'date': _date.toIso8601String().split('T').first,
        'subtotal': _amount.toString(),
        'discount_amount': '0',
        'tax_amount': '0',
        'total_amount': _amount.toString(),
        'details': {
          'expense_category_id': _selectedCategoryId,
          'paid_via': {
            'type': _paidVia,
            if (_selectedBankAccountId != null)
              'bank_account_id': _selectedBankAccountId,
          },
          if (_description != null) 'description': _description,
          if (_reference != null) 'reference': _reference,
        },
        if (_notes != null) 'notes': _notes,
      };

      await sl<TransactionService>().createTransaction(
        businessId: widget.businessId,
        transactionType: payload['transaction_type'] as String,
        date: DateTime.parse(payload['date'] as String),
        totalAmount: Decimal.parse(payload['total_amount'] as String),
        partyId: payload['party_id'] as String?,
        notes: payload['notes'] as String?,
        terms: payload['terms'] as String?,
        details: payload['details'] as Map<String, dynamic>?,
        lineItems: (payload['lines'] as List<dynamic>?)
            ?.cast<Map<String, dynamic>>(),
        replaceTransactionId: isEditing ? widget.initialData!.id : null,
      );

      if (mounted) {
        AppToast.showSuccess(
          context,
          isEditing ? 'Expense updated' : 'Expense recorded',
        );
        TransactionFormShell.closeForm(context);
      }
    } catch (e) {
      if (mounted)
        AppToast.showError(context, ErrorFormatter.format(e, 'Failed'));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return TransactionFormShell(
      width: 600,
      title: isEditing ? 'Edit Expense' : 'Record Expense',
      isSaving: _isSaving,
      onSave: _save,
      headerSection: ExpenseCategorySelector(
        businessId: widget.businessId,
        onCategoryCreated: (c) => setState(() => _categories.add(c)),
        categories: _categories,
        selectedCategoryId: _selectedCategoryId,
        onChanged: (id) => setState(() => _selectedCategoryId = id),
        isRequired: true,
      ),
      bodySection: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          responsiveFieldRow(
            context: context,
            flexes: [2, 3],
            children: [
              AmountField(
                value: _amount,
                onChanged: (v) => setState(() => _amount = v),
                isRequired: true,
              ),
              PaymentMethodSelector(
                businessId: widget.businessId,
                paidVia: _paidVia,
                onPaidViaChanged: (v) => setState(() {
                  _paidVia = v;
                  _selectedBankAccountId = null;
                }),
                selectedBankAccountId: _selectedBankAccountId,
                onBankAccountChanged: (id) =>
                    setState(() => _selectedBankAccountId = id),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TransactionDatePicker(
            selectedDate: _date,
            onDateChanged: (v) => setState(() => _date = v),
          ),
          const SizedBox(height: 16),
          ReferenceField(value: _reference, onChanged: (v) => _reference = v),
          const SizedBox(height: 10),
          DescriptionField(
            value: _description,
            onChanged: (v) => _description = v,
            hintText: 'What was this expense for?',
          ),
        ],
      ),
      footerSection: NotesAndTermsSection(
        notes: _notes,
        onNotesChanged: (v) => _notes = v,
        showTerms: false,
      ),
    );
  }
}
