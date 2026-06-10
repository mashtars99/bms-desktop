/// Purchase Return Form — creates or edits a `purchase_return` transaction.
///
/// Same line-item composition as Bill but for returns (no due date).
/// Spec reference: §15.1.4
library;

import '../../../core/utils/service_locator.dart';

import '../../../core/models/transaction.dart';
import '../../../core/services/transaction_service.dart';
import '../shared/widgets/line_items_grid.dart';
import '../cubits/items_cubit.dart';
import 'package:decimal/decimal.dart';
import '../../../core/utils/responsive.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../shared/widgets/notes_and_terms_section.dart';
import '../shared/widgets/party_selector.dart';
import '../shared/widgets/project_selector.dart';
import '../shared/widgets/reference_field.dart';
import '../shared/widgets/toast.dart';
import '../../../core/utils/error_formatter.dart';
import '../shared/widgets/transaction_date_picker.dart';
import '../shared/widgets/totals_panel.dart';
import '../shared/widgets/transaction_form_shell.dart';

class PurchaseReturnFormScreen extends StatefulWidget {
  const PurchaseReturnFormScreen({
    super.key,
    required this.businessId,
    this.initialData,
    this.partyTypeFilter = 'vendor',
  });
  final String businessId;
  final String partyTypeFilter;
  final Transaction? initialData;
  @override
  State<PurchaseReturnFormScreen> createState() =>
      _PurchaseReturnFormScreenState();
}

class _PurchaseReturnFormScreenState extends State<PurchaseReturnFormScreen> {
  bool _isLoading = true, _isSaving = false;

  // Form state
  String? _selectedPartyId, _selectedProjectId, _reference, _notes;
  DateTime _date = DateTime.now();
  Decimal _discountAmount = Decimal.zero;
  var lgController = LineItemGridController(
    itemFilter: (item) => item.itemType != 'service',
  );

  @override
  void initState() {
    super.initState();

    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      if (widget.initialData != null) {
        _setEditData();
      } else {
        lgController = LineItemGridController(
          itemFilter: (item) => item.itemType != 'service',
          isPurchase: true,
          isSaleDirection: true,
          availableItems: context.read<ItemsCubit>().items,
        );
      }
    } catch (e) {
      debugPrint('Failed to load form data: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _setEditData() {
    final tx = widget.initialData!;
    _selectedPartyId = tx.partyId;
    _selectedProjectId = tx.projectId;
    _date = tx.date;
    _reference = tx.reference;
    _notes = tx.notes;
    _discountAmount = tx.discountAmount;

    final List<LineItem> lines = [];
    bool showDiscount = false;
    bool showTax = false;
    for (final l in tx.lines ?? ([] as List<TransactionLine>)) {
      if (l.discountAmount != Decimal.zero) {
        showDiscount = true;
      }
      if (l.taxAmount != Decimal.zero) {
        showTax = true;
      }
      final line = LineItem(
        itemId: l.itemId,
        desc: l.description,
        price: l.unitPrice,
        qty: l.quantity,
        tax: l.taxRate,
        discount: l.discountPercent,
        amount: l.lineTotal,
      );
      lines.add(line);
    }

    lgController = LineItemGridController(
      lines: lines,
      showDiscount: showDiscount,
      showTax: showTax,
      itemFilter: (item) => item.itemType != 'service',
      isSaleDirection: true,
      availableItems: context.read<ItemsCubit>().items,
    );
  }

  // ── Computed totals ─────────────────────────────────────────────
  Decimal get _subtotal => lgController.subtotal;
  Decimal get _taxAmount => Decimal.zero;
  Decimal get _grandTotal => _subtotal - _discountAmount + _taxAmount;

  // ── Save ────────────────────────────────────────────────────────
  Future<void> _save({bool closeOnSave = true}) async {
    if (_selectedPartyId == null) {
      AppToast.showError(context, 'Please select a vendor');
      return;
    }
    final validLines = lgController.validLines;
    if (validLines.isEmpty) {
      AppToast.showError(context, 'Add at least one line item');
      return;
    }
    // Validate lot selection for specific_id items (stock goes OUT on purchase return).
    final lotErrors = lgController.validateLots();
    if (lotErrors.isNotEmpty) {
      AppToast.showError(context, lotErrors.first);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final payload = {
        'transaction_type': 'purchase_return',
        'date': _date.toIso8601String().split('T').first,
        'party_id': _selectedPartyId,
        'subtotal': _subtotal.toString(),
        'discount_amount': _discountAmount.toString(),
        'tax_amount': _taxAmount.toString(),
        'total_amount': _grandTotal.toString(),
        'notes': _notes,
        'lines': validLines.map((l) => l.toJson()).toList(),
        'details': {
          'project_id': _selectedProjectId,
          'reference': _reference ?? "",
        },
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
          isEditing ? 'Purchase return updated' : 'Purchase return created',
        );
        if (closeOnSave) {
          TransactionFormShell.closeForm(context);
        } else {
          // Reset form for "Save & new"
          setState(() {
            _selectedPartyId = null;
            _selectedProjectId = null;
            _reference = null;
            _notes = null;
            _discountAmount = Decimal.zero;
            _date = DateTime.now();
            lgController = LineItemGridController(
              itemFilter: (item) => item.itemType != 'service',
            );
          });
        }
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

    if (Responsive.isMobile(context)) {
      return const Scaffold(
        body: Center(
          child: Text('Line item transactions are not supported on mobile.'),
        ),
      );
    }

    return TransactionFormShell(
      title: widget.initialData != null
          ? 'Edit Purchase Return'
          : 'Purchase Return',
      isSaving: _isSaving,
      onSave: () => _save(closeOnSave: true),
      onSaveAndNew: () => _save(closeOnSave: false),
      headerSection: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: PartySelection(
                  initialPartyId: _selectedPartyId,
                  onChanged: (party) {
                    setState(() {
                      _selectedPartyId = party?.id;
                      _selectedProjectId = null;
                    });
                  },
                  partyTypeFilter: widget.partyTypeFilter,
                ),
              ),
              Expanded(
                flex: 2,
                child: ProjectSelection(
                  key: ValueKey(_selectedPartyId),
                  initialProjectId: _selectedProjectId,
                  businessId: widget.businessId,
                  partyId: _selectedPartyId,
                  onChanged: (project) => _selectedProjectId = project?.id,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: TransactionDatePicker(
                  selectedDate: _date,
                  onDateChanged: (v) => setState(() => _date = v),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 2,
                child: ReferenceField(
                  value: _reference,
                  onChanged: (v) => _reference = v,
                ),
              ),
            ],
          ),
        ],
      ),
      bodySection: LineItemsGrid(controller: lgController),
      footerSection: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 6,
            child: NotesAndTermsSection(
              notes: _notes,
              onNotesChanged: (v) => _notes = v,
              showTerms: false,
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            flex: 4,
            child: ListenableBuilder(
              listenable: lgController,
              builder: (context, child) {
                return TotalsPanel(
                  subtotal: lgController.subtotal,
                  discountAmount: _discountAmount,
                  taxAmount: _taxAmount,
                  grandTotal: _grandTotal,
                  onDiscountChanged: (v) => setState(() => _discountAmount = v),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
