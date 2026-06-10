library;

import '../../../core/utils/service_locator.dart';

import '../../../core/models/transaction.dart';
import '../../../core/services/transaction_service.dart';
import '../../../core/utils/responsive_form_helpers.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../shared/widgets/amount_field.dart';
import '../shared/widgets/description_field.dart';
import '../shared/widgets/notes_and_terms_section.dart';
import '../shared/widgets/party_selector.dart';
import '../shared/widgets/project_selector.dart';
import '../shared/widgets/payment_method_selector.dart';
import '../shared/widgets/reference_field.dart';
import '../shared/widgets/toast.dart';
import '../../../core/utils/error_formatter.dart';
import '../shared/widgets/transaction_date_picker.dart';
import '../shared/widgets/transaction_form_shell.dart';

class PaymentFormScreen extends StatefulWidget {
  const PaymentFormScreen({
    super.key,
    required this.businessId,
    this.initialData,
    this.initialType = 'payment_received',
    this.partyTypeFilter = 'both',
  });
  final String businessId;
  final Transaction? initialData;
  final String initialType;
  final String partyTypeFilter;
  @override
  State<PaymentFormScreen> createState() => _PaymentFormScreenState();
}

class _PaymentFormScreenState extends State<PaymentFormScreen> {
  bool _isLoading = true, _isSaving = false;

  late String _transactionType;
  String? _selectedPartyId,
      _selectedProjectId,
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
    _transactionType = widget.initialType;
    _loadData();
  }

  void _setEditData() {
    final tx = widget.initialData!;
    _transactionType = tx.transactionType;
    _selectedPartyId = tx.partyId;
    _selectedProjectId = tx.projectId;
    _reference = tx.reference ?? tx.details?['reference']?.toString();
    _description = tx.details?['description']?.toString();
    _notes = tx.notes;
    _date = tx.date;
    _amount = tx.totalAmount;
    _paidVia = tx.paidVia ?? 'cash';
    _selectedBankAccountId = tx.bankAccountId;
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      if (isEditing) {
        _setEditData();
      }
    } catch (e) {
      debugPrint('Load error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _save() async {
    if (_selectedPartyId == null) {
      AppToast.showError(context, 'Please select a party');
      return;
    }
    if (_amount <= Decimal.zero) {
      AppToast.showError(context, 'Amount must be greater than 0');
      return;
    }
    if (_paidVia == 'bank' && _selectedBankAccountId == null) {
      AppToast.showError(context, 'Please select a bank account');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final payload = {
        'transaction_type': _transactionType,
        'date': _date.toIso8601String().split('T').first,
        'party_id': _selectedPartyId,
        'subtotal': _amount.toString(),
        'discount_amount': '0',
        'tax_amount': '0',
        'total_amount': _amount.toString(),
        'details': {
          'project_id': _selectedProjectId,
          'reference': _reference,
          'description': _description,
          'paid_via': {
            "type": _paidVia,
            "bank_account_id": _selectedBankAccountId,
          },
        },
        'notes': _notes,
      };

      final isEditing = widget.initialData != null;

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
          isEditing ? 'Payment updated' : 'Payment recorded successfully',
        );
        TransactionFormShell.closeForm(context);
      }
    } catch (e) {
      debugPrint('Save error: $e');
      if (mounted)
        AppToast.showError(context, ErrorFormatter.format(e, 'Failed'));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  bool get isEditing => widget.initialData != null;

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isReceived = _transactionType == 'payment_received';

    return TransactionFormShell(
      width: 600,
      title: isEditing
          ? (isReceived ? 'Edit Payment Received' : 'Edit Payment Sent')
          : (isReceived ? 'Payment Received' : 'Payment Sent'),
      isSaving: _isSaving,
      onSave: _save,
      headerSection: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Toggle button
          Center(
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'payment_received',
                  label: Text('Payment Received'),
                  icon: Icon(Icons.arrow_downward),
                ),
                ButtonSegment(
                  value: 'payment_sent',
                  label: Text('Payment Sent'),
                  icon: Icon(Icons.arrow_upward),
                ),
              ],
              selected: {_transactionType},
              onSelectionChanged: (Set<String> newSelection) {
                setState(() {
                  _transactionType = newSelection.first;
                });
              },
            ),
          ),
          const SizedBox(height: 16),
          responsiveFieldRow(
            context: context,
            flexes: [3, 2, 2],
            children: [
              PartySelection(
                label: "  ",
                initialPartyId: _selectedPartyId,
                onChanged: (party) {
                  setState(() {
                    _selectedPartyId = party?.id;
                    _selectedProjectId = null;
                  });
                },
                partyTypeFilter: widget.partyTypeFilter,
              ),
              ProjectSelection(
                key: ValueKey(_selectedPartyId),
                label: " ",
                initialProjectId: _selectedProjectId,
                businessId: widget.businessId,
                partyId: _selectedPartyId,
                onChanged: (project) => _selectedProjectId = project?.id,
              ),
            ],
          ),
        ],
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
          responsiveFieldRow(
            context: context,
            flexes: [1, 1],
            children: [
              TransactionDatePicker(
                selectedDate: _date,
                onDateChanged: (v) => setState(() => _date = v),
              ),
              ReferenceField(
                value: _reference,
                onChanged: (v) => _reference = v,
                hintText: 'Cheque #, Receipt #',
              ),
            ],
          ),
          const SizedBox(height: 10),
          DescriptionField(
            value: _description,
            onChanged: (v) => _description = v,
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
