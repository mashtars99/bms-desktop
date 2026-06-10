/// Bill Form Screen — creates or edits a `purchase_on_credit` transaction.
///
/// Same composition as Invoice but with vendor-first party selection.
/// Spec reference: §15.1.4, §15.1.5 composition matrix.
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
import '../shared/dialogs/purchase_settings_dialog.dart';
import '../shared/models/purchase_settings.dart';
import '../shared/widgets/notes_and_terms_section.dart';
import '../shared/widgets/party_selector.dart';
import '../shared/widgets/project_selector.dart';
import '../shared/widgets/reference_field.dart';
import '../shared/widgets/toast.dart';
import '../../../core/utils/error_formatter.dart';
import '../shared/widgets/transaction_date_picker.dart';
import '../shared/widgets/totals_panel.dart';
import '../shared/widgets/transaction_form_shell.dart';

class BillFormScreen extends StatefulWidget {
  const BillFormScreen({
    super.key,
    required this.businessId,
    this.initialData,
    this.partyTypeFilter = 'vendor',
  });
  final String businessId;
  final String partyTypeFilter;
  final Transaction? initialData;

  @override
  State<BillFormScreen> createState() => _BillFormScreenState();
}

class _BillFormScreenState extends State<BillFormScreen> {
  bool _isLoading = true;
  bool _isSaving = false;

  // Form state
  String? _selectedPartyId;
  String? _selectedProjectId;
  DateTime _date = DateTime.now();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 30));
  String? _reference;
  String? _notes;
  String? _terms;
  Decimal _discountAmount = Decimal.zero;
  var lgController = LineItemGridController(
    itemFilter: (item) => item.itemType != 'service',
  );

  /// Purchase-specific settings (serial number toggle).
  PurchaseSettings _purchaseSettings = PurchaseSettings();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      // Load persisted purchase settings from local storage.
      _purchaseSettings = await PurchaseSettings.load();

      if (widget.initialData != null) {
        _setEditData();
      } else {
        lgController = LineItemGridController(
          itemFilter: (item) => item.itemType != 'service',
          isSaleDirection: false,
          showSerialNumber: _purchaseSettings.serialNumberEnabled,
          availableItems: context.read<ItemsCubit>().items,
          isPurchase: true,
        );
      }
    } catch (e) {
      debugPrint('Failed to load form data: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Pre-fill form fields from the existing transaction for editing.
  void _setEditData() {
    final tx = widget.initialData!;
    _selectedPartyId = tx.partyId;
    _selectedProjectId = tx.projectId;
    _date = tx.date;
    _dueDate = tx.dueDate ?? DateTime.now().add(const Duration(days: 30));
    _reference = tx.reference;
    _notes = tx.notes;
    _terms = tx.terms;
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
      isPurchase: true,
      isSaleDirection: false,
      showSerialNumber: _purchaseSettings.serialNumberEnabled,
      availableItems: context.read<ItemsCubit>().items,
    );
  }

  /// Open the purchase settings dialog and apply changes.
  Future<void> _openPurchaseSettings() async {
    final updated = await PurchaseSettingsDialog.show(
      context,
      _purchaseSettings,
    );
    if (updated == null) return; // User cancelled.

    setState(() {
      _purchaseSettings = updated;
      lgController.showSerialNumber = updated.serialNumberEnabled;
    });
    lgController.update();
    // Persist to local storage.
    await updated.save();
  }

  // ── Computed totals ─────────────────────────────────────────────
  Decimal get _subtotal => lgController.subtotal;
  Decimal get _taxAmount =>
      Decimal.zero; // TODO: wire from lgController when tax support added
  Decimal get _grandTotal => _subtotal - _discountAmount + _taxAmount;

  // ── Save ────────────────────────────────────────────────────────
  Future<void> _save({bool closeOnSave = true}) async {
    if (_selectedPartyId == null) {
      AppToast.showError(context, 'Please select a vendor');
      return;
    }
    final validLines = lgController.validLines;
    if (validLines.isEmpty) {
      AppToast.showError(context, 'Please add at least one line item');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final payload = {
        'transaction_type': 'purchase_on_credit',
        'date': _date.toIso8601String().split('T').first,
        'due_date': _dueDate.toIso8601String().split('T').first,
        'party_id': _selectedPartyId,
        'subtotal': _subtotal.toString(),
        'discount_amount': _discountAmount.toString(),
        'tax_amount': _taxAmount.toString(),
        'total_amount': _grandTotal.toString(),
        'notes': _notes,
        'terms': _terms,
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
          isEditing ? 'Bill updated' : 'Bill created successfully',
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
            _terms = null;
            _discountAmount = Decimal.zero;
            _date = DateTime.now();
            _dueDate = DateTime.now().add(const Duration(days: 30));
            lgController = LineItemGridController(
              itemFilter: (item) => item.itemType != 'service',
            );
          });
        }
      }
    } catch (e) {
      if (mounted)
        AppToast.showError(
          context,
          ErrorFormatter.format(e, 'Failed to save bill'),
        );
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
      title: widget.initialData != null ? 'Edit Bill' : 'New Bill (Purchase)',
      isSaving: _isSaving,
      appBarActions: [
        IconButton(
          icon: const Icon(Icons.settings, size: 22),
          tooltip: 'Purchase Settings',
          onPressed: _openPurchaseSettings,
        ),
      ],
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
              terms: _terms,
              onNotesChanged: (v) => _notes = v,
              onTermsChanged: (v) => _terms = v,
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
