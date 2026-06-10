library;

import '../../../core/utils/service_locator.dart';

import '../../../core/models/transaction.dart';
import '../../../core/services/transaction_service.dart';

import '../shared/widgets/line_items_grid.dart';
import '../cubits/items_cubit.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../shared/dialogs/discount_settings_dialog.dart';
import '../shared/models/discount_settings.dart';
import '../shared/widgets/notes_and_terms_section.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/utils/decimal_helpers.dart';

import '../shared/widgets/party_selector.dart';
import '../shared/widgets/project_selector.dart';
import '../shared/widgets/reference_field.dart';
import '../shared/widgets/toast.dart';
import '../../../core/utils/error_formatter.dart';
import '../shared/widgets/transaction_date_picker.dart';
import '../shared/widgets/totals_panel.dart';
import '../shared/widgets/transaction_form_shell.dart';

class InvoiceFormScreen extends StatefulWidget {
  const InvoiceFormScreen({
    super.key,
    required this.businessId,
    this.initialData,
    this.partyTypeFilter = 'customer',
  });
  final String businessId;
  final String partyTypeFilter;

  /// Pre-filled data for edit mode. Passed via GoRouter extras.
  final Transaction? initialData;

  @override
  State<InvoiceFormScreen> createState() => _InvoiceFormScreenState();
}

class _InvoiceFormScreenState extends State<InvoiceFormScreen> {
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

  /// Raw discount value entered by the user (interpretation depends on mode).
  Decimal _discountRawValue = Decimal.zero;

  var lgController = LineItemGridController();

  /// Discount preferences loaded from SharedPreferences.
  DiscountSettings _discountSettings = DiscountSettings();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      // Load persisted discount settings from local storage.
      _discountSettings = await DiscountSettings.load();

      if (widget.initialData != null) {
        _setEditData();
      } else {
        lgController = LineItemGridController(
          showDiscount: _discountSettings.lineDiscountEnabled,
          lineDiscountIsPercent: _discountSettings.lineDiscountIsPercent,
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
    _dueDate = tx.dueDate ?? DateTime.now();
    _reference = tx.reference;
    _notes = tx.notes;
    _terms = tx.terms;
    _discountRawValue = tx.discountAmount;

    final List<LineItem> lines = [];
    for (final l in tx.lines ?? ([] as List<TransactionLine>)) {
      final line = LineItem(
        itemId: l.itemId,
        desc: l.description,
        price: l.unitPrice,
        qty: l.quantity,
        // Load persisted line-level discount as percentage
        // (backend always stores percent).
        discount: l.discountPercent,
        amount: l.lineTotal,
      );
      lines.add(line);
    }

    // Detect if any line has a discount to auto-enable the column.
    final hasLineDiscount = lines.any((l) => l.discountRawValue > Decimal.zero);

    lgController = LineItemGridController(
      lines: lines,
      showDiscount: _discountSettings.lineDiscountEnabled || hasLineDiscount,
      lineDiscountIsPercent: _discountSettings.lineDiscountIsPercent,
      isSaleDirection: true,
      availableItems: context.read<ItemsCubit>().items,
    );
  }

  /// Open the discount settings dialog and apply changes.
  Future<void> _openDiscountSettings() async {
    final updated = await DiscountSettingsDialog.show(
      context,
      _discountSettings,
    );
    if (updated == null) return; // User cancelled.

    setState(() {
      _discountSettings = updated;
      lgController.discountShown = updated.lineDiscountEnabled;
      lgController.lineDiscountIsPercent = updated.lineDiscountIsPercent;
      // Reset document discount value when toggling off.
      if (!updated.docDiscountEnabled) {
        _discountRawValue = Decimal.zero;
      }
    });
    // Persist to local storage.
    await updated.save();
  }

  // ── Computed totals ─────────────────────────────────────────────

  /// Subtotal: sum of all line totals (computed with current discount mode).
  Decimal get _subtotal {
    final isPercent = _discountSettings.lineDiscountIsPercent;
    return lgController.lines.fold(
      Decimal.zero,
      (sum, item) => sum + item.lineTotalComputed(isPercentDiscount: isPercent),
    );
  }

  /// Document-level discount converted to absolute amount.
  Decimal get _docDiscountAmount {
    if (!_discountSettings.docDiscountEnabled) return Decimal.zero;
    if (_discountSettings.docDiscountIsPercent) {
      // Percent mode: _discountRawValue is a percentage of subtotal.
      return divideDecimal(_subtotal * _discountRawValue, Decimal.fromInt(100));
    } else {
      // Flat-amount mode: _discountRawValue is the absolute discount.
      return _discountRawValue;
    }
  }

  // Tax disabled — always zero.
  Decimal get _taxAmount => Decimal.zero;

  Decimal get _grandTotal => _subtotal - _docDiscountAmount + _taxAmount;

  // ── Save ────────────────────────────────────────────────────────
  Future<void> _save({bool closeOnSave = true}) async {
    if (_selectedPartyId == null) {
      AppToast.showError(context, 'Please select a customer');
      return;
    }
    final isPercent = _discountSettings.lineDiscountIsPercent;
    final validLines = lgController.validLines;
    if (validLines.isEmpty) {
      AppToast.showError(context, 'Please add at least one line item');
      return;
    }
    // Validate lot selection for specific_id items.
    final lotErrors = lgController.validateLots();
    if (lotErrors.isNotEmpty) {
      AppToast.showError(context, lotErrors.first);
      return;
    }

    setState(() => _isSaving = true);
    try {
      final payload = {
        'transaction_type': 'sale_on_credit',
        'date': _date.toIso8601String().split('T').first,
        'due_date': _dueDate.toIso8601String().split('T').first,
        'party_id': _selectedPartyId,
        // "project_id": _selectedProjectId,
        // "reference": _reference,
        'subtotal': _subtotal.toString(),
        // Backend expects absolute discount_amount.
        'discount_amount': _docDiscountAmount.toString(),
        'tax_amount': _taxAmount.toString(),
        'total_amount': _grandTotal.toString(),
        'notes': _notes,
        'terms': _terms,
        // Use toJsonWithMode to correctly convert line discounts.
        'lines': validLines
            .map((l) => l.toJsonWithMode(isPercentDiscount: isPercent))
            .toList(),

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
        AppToast.showSuccess(context, 'Invoice saved successfully');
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
            _discountRawValue = Decimal.zero;
            _date = DateTime.now();
            _dueDate = DateTime.now().add(const Duration(days: 30));
            lgController = LineItemGridController(
              showDiscount: _discountSettings.lineDiscountEnabled,
              lineDiscountIsPercent: _discountSettings.lineDiscountIsPercent,
            );
          });
        }
      }
    } catch (e) {
      if (mounted)
        AppToast.showError(
          context,
          ErrorFormatter.format(e, 'Failed to save invoice'),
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
      title: widget.initialData != null ? 'Edit Invoice' : 'New Invoice',
      isSaving: _isSaving,
      appBarActions: [
        IconButton(
          icon: const Icon(Icons.settings, size: 22),
          tooltip: 'Discount Settings',
          onPressed: _openDiscountSettings,
        ),
      ],
      onSave: () => _save(closeOnSave: true),
      onSaveAndNew: () => _save(closeOnSave: false),
      onSaveAndPrint: () {
        _save(closeOnSave: true);
        // TODO: show print dialog
      },
      headerSection: Column(
        children: [
          // Row 1: Party + Project + Settings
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
          SizedBox(height: 10),
          // Row 2: Date + Due Date + Reference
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
                  subtotal: _subtotal,
                  discountAmount: _discountRawValue,
                  taxAmount: _taxAmount,
                  grandTotal: _grandTotal,
                  showDiscount: _discountSettings.docDiscountEnabled,
                  discountIsPercent: _discountSettings.docDiscountIsPercent,
                  onDiscountChanged: (v) =>
                      setState(() => _discountRawValue = v),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
