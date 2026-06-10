/// Purchase Receipt Form — creates or edits a `purchase_on_cash` transaction.
/// Spec reference: §15.1.4
library;

import '../../../core/utils/service_locator.dart';

import '../../../core/models/transaction.dart';
import '../../../core/services/transaction_service.dart';
import '../shared/widgets/line_items_grid.dart';
import '../cubits/items_cubit.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../shared/dialogs/purchase_settings_dialog.dart';
import '../shared/models/purchase_settings.dart';
import '../shared/widgets/notes_and_terms_section.dart';
import '../shared/widgets/party_selector.dart';
import '../../../core/utils/responsive.dart';

import '../shared/widgets/reference_field.dart';
import '../shared/widgets/toast.dart';
import '../../../core/utils/error_formatter.dart';
import '../shared/widgets/transaction_date_picker.dart';
import '../shared/widgets/totals_panel.dart';
import '../shared/widgets/transaction_form_shell.dart';
import '../shared/widgets/payment_method_selector.dart';

class PurchaseReceiptFormScreen extends StatefulWidget {
  const PurchaseReceiptFormScreen({
    super.key,
    required this.businessId,
    this.initialData,
    this.partyTypeFilter = 'vendor',
  });
  final String businessId;
  final String partyTypeFilter;
  final Transaction? initialData;
  @override
  State<PurchaseReceiptFormScreen> createState() => _State();
}

class _State extends State<PurchaseReceiptFormScreen> {
  bool _isLoading = true, _isSaving = false;

  // Form state
  String? _partyId, _bankId, _reference, _notes;
  DateTime _date = DateTime.now();
  String _paidVia = 'cash';
  Decimal _discountAmount = Decimal.zero;
  var lgController = LineItemGridController(
    itemFilter: (item) => item.itemType != 'service',
    isPurchase: true,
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
          isPurchase: true,
          isSaleDirection: false,
          showSerialNumber: _purchaseSettings.serialNumberEnabled,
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
    _partyId = tx.partyId;
    _bankId = tx.bankAccountId;
    _date = tx.date;
    _reference = tx.reference;
    _notes = tx.notes;
    _paidVia = tx.paidVia ?? 'cash';
    _discountAmount = tx.discountAmount;

    final List<LineItem> lines = [];
    bool showDiscount = false;
    // Tax disabled — always false until tax feature is implemented.
    // bool showTax = false;
    for (final l in tx.lines ?? ([] as List<TransactionLine>)) {
      if (l.discountAmount != Decimal.zero) {
        showDiscount = true;
      }
      // Tax disabled — skip tax detection.
      // if (l.taxAmount != Decimal.zero) {
      //   showTax = true;
      // }
      final line = LineItem(
        itemId: l.itemId,
        desc: l.description,
        price: l.unitPrice,
        qty: l.quantity,
        // Tax disabled — don't pre-fill tax rate.
        // tax: l.taxRate,
        discount: l.discountPercent,
        amount: l.lineTotal,
      );
      lines.add(line);
    }

    lgController = LineItemGridController(
      lines: lines,
      showDiscount: showDiscount,
      // Tax disabled — always false.
      showTax: false,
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
    if (updated == null) return;

    setState(() {
      _purchaseSettings = updated;
      lgController.showSerialNumber = updated.serialNumberEnabled;
    });
    lgController.update();
    await updated.save();
  }

  // ── Computed totals ─────────────────────────────────────────────
  Decimal get _subtotal => lgController.subtotal;
  Decimal get _taxAmount => Decimal.zero;
  Decimal get _grandTotal => _subtotal - _discountAmount + _taxAmount;

  // ── Save ────────────────────────────────────────────────────────
  Future<void> _save({bool closeOnSave = true}) async {
    final validLines = lgController.validLines;
    if (validLines.isEmpty) {
      AppToast.showError(context, 'Add at least one line item');
      return;
    }
    if (_paidVia == 'bank_account' && _bankId == null) {
      AppToast.showError(context, 'Select a bank account');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final payload = {
        'transaction_type': 'purchase_on_cash',
        'date': _date.toIso8601String().split('T').first,
        'party_id': _partyId,
        'subtotal': _subtotal.toString(),
        'discount_amount': _discountAmount.toString(),
        'tax_amount': _taxAmount.toString(),
        'total_amount': _grandTotal.toString(),
        'notes': _notes,
        'lines': validLines.map((l) => l.toJson()).toList(),
        'details': {
          'reference': _reference ?? "",
          'paid_via': {'type': _paidVia, 'bank_account_id': _bankId},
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
          isEditing ? 'Purchase receipt updated' : 'Purchase receipt created',
        );
        if (closeOnSave) {
          TransactionFormShell.closeForm(context);
        } else {
          // Reset form for "Save & new"
          setState(() {
            _partyId = null;
            _bankId = null;
            _reference = null;
            _notes = null;
            _discountAmount = Decimal.zero;
            _date = DateTime.now();
            _paidVia = 'cash';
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
          ? 'Edit Purchase Receipt'
          : 'Purchase Receipt',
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
                  label: "Vendor",
                  initialPartyId: _partyId,
                  onChanged: (party) => setState(() => _partyId = party?.id),
                  partyTypeFilter: widget.partyTypeFilter,
                ),
              ),
              const SizedBox(width: 16),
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
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: PaymentMethodSelector(
                  businessId: widget.businessId,
                  paidVia: _paidVia,
                  onPaidViaChanged: (v) => setState(() {
                    _paidVia = v;
                    _bankId = null;
                  }),
                  selectedBankAccountId: _bankId,
                  onBankAccountChanged: (id) => setState(() => _bankId = id),
                ),
              ),
              const Spacer(flex: 4),
            ],
          ),
        ],
      ),
      bodySection: LineItemsGrid(controller: lgController),
      footerSection: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 3,
            child: NotesAndTermsSection(
              notes: _notes,
              onNotesChanged: (v) => _notes = v,
              showTerms: false,
            ),
          ),
          const SizedBox(width: 24),
          Expanded(
            flex: 2,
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
