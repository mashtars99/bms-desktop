library;

import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/utils/service_locator.dart';
import 'package:bms_desktop/features/biak/shared/widgets/cx_dropdown_button.dart';
import 'package:bms_desktop/features/biak/shared/widgets/field.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../../../../core/models/item.dart';
import '../../../../core/services/item_service.dart';
import '../../../../core/utils/responsive_form_helpers.dart';
import '../widgets/amount_field.dart';
import '../widgets/toast.dart';
import 'package:bms_desktop/core/utils/error_formatter.dart';

class ItemFormDialog extends StatefulWidget {
  const ItemFormDialog({
    super.key,
    required this.businessId,
    this.existingItem,
  });

  final String businessId;
  final Item? existingItem;

  static Future<Item?> show(
    BuildContext context,
    String businessId, {
    Item? existingItem,
  }) {
    return showDialog<Item>(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          ItemFormDialog(businessId: businessId, existingItem: existingItem),
    );
  }

  @override
  State<ItemFormDialog> createState() => _ItemFormDialogState();
}

class _ItemFormDialogState extends State<ItemFormDialog> {
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;

  late String _name;
  late String _itemType;
  String? _sku;
  String? _barcode;
  late Decimal _purchasePrice;
  late Decimal _salePrice;
  String? _purchaseDescription;
  String? _saleDescription;
  // late Decimal _taxRate;
  String? _unitOfMeasure;

  // Inventory fields
  String _inventoryMethod = "weighted_average";
  Decimal _openingQuantity = Decimal.zero;
  Decimal _openingUnitCost = Decimal.zero;

  @override
  void initState() {
    super.initState();
    if (widget.existingItem != null) {
      _name = widget.existingItem!.name;
      _itemType = widget.existingItem!.itemType;
      _sku = widget.existingItem!.sku;
      _barcode = widget.existingItem!.barcode;
      _purchasePrice = widget.existingItem!.purchasePrice;
      _salePrice = widget.existingItem!.salePrice;
      _purchaseDescription = widget.existingItem!.purchaseDescription;
      _saleDescription = widget.existingItem!.saleDescription;
      // Tax disabled — ignore existing tax rate.
      // _taxRate = widget.existingItem!.taxRate;
      // _taxRate = Decimal.zero;
      _unitOfMeasure = widget.existingItem!.unitOfMeasure;
      _inventoryMethod =
          widget.existingItem!.inventoryMethod ?? _inventoryMethod;
    } else {
      _name = '';
      _itemType = 'non_inventory_item';
      _purchasePrice = Decimal.zero;
      _salePrice = Decimal.zero;
      // _taxRate = Decimal.zero;
      _unitOfMeasure = 'pcs';
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    setState(() => _isSaving = true);
    try {
      final isInventory = _itemType == 'inventory_item';
      final isService = _itemType == 'service';
      final payload = {
        'name': _name,
        'item_type': _itemType,
        'sku': _sku?.trim().isEmpty == true ? null : _sku?.trim(),
        'barcode': _barcode?.trim().isEmpty == true ? null : _barcode?.trim(),
        'purchase_price': isService ? '0.00' : _purchasePrice.toString(),
        'sale_price': _salePrice.toString(),
        // Tax disabled — always send 0 until tax feature is implemented.
        'tax_rate': '0.00',
        'unit_of_measure': _unitOfMeasure?.trim().isEmpty == true
            ? null
            : _unitOfMeasure?.trim(),
        'purchase_description': isService ? null : _purchaseDescription,
        'sale_description': _saleDescription,
        'inventory_method': _inventoryMethod,
      };

      final cleanSku = _sku?.trim().isEmpty == true ? null : _sku?.trim();
      final cleanBarcode = _barcode?.trim().isEmpty == true ? null : _barcode?.trim();
      final cleanUnit = _unitOfMeasure?.trim().isEmpty == true ? null : _unitOfMeasure?.trim();
      final cleanPurchaseDesc = _purchaseDescription?.trim().isEmpty == true ? null : _purchaseDescription?.trim();
      final cleanSaleDesc = _saleDescription?.trim().isEmpty == true ? null : _saleDescription?.trim();

      Item savedItem;
      if (widget.existingItem != null) {
        // Update existing item via repository
        savedItem = (await sl<ItemService>().updateItem(
          businessId: widget.businessId,
          itemId: widget.existingItem!.id,
          name: _name,
          sku: cleanSku,
          barcode: cleanBarcode,
          unitOfMeasure: cleanUnit,
          purchasePrice: _purchasePrice,
          salePrice: _salePrice,
          purchaseDescription: cleanPurchaseDesc,
          saleDescription: cleanSaleDesc,
          taxRate: Decimal.zero,
          inventoryMethod: _itemType == 'inventory_item' ? _inventoryMethod : null,
        ))!;
        if (mounted) AppToast.showSuccess(context, 'Item updated successfully');
      } else {
        // Create new item via repository
        savedItem = await sl<ItemService>().createItem(
          businessId: widget.businessId,
          name: _name,
          sku: cleanSku,
          barcode: cleanBarcode,
          itemType: _itemType,
          unitOfMeasure: cleanUnit,
          purchasePrice: _purchasePrice,
          salePrice: _salePrice,
          purchaseDescription: cleanPurchaseDesc,
          saleDescription: cleanSaleDesc,
          taxRate: Decimal.zero,
          inventoryMethod: _itemType == 'inventory_item' ? _inventoryMethod : null,
          lowStockAlert: 0,
          openingQuantity: _itemType == 'inventory_item' ? _openingQuantity : null,
          openingUnitCost: _itemType == 'inventory_item' ? _openingUnitCost : null,
        );
        if (mounted) AppToast.showSuccess(context, 'Item created successfully');
      }

      if (mounted) Navigator.pop(context, savedItem);
    } catch (e, stack) {
      debugPrint('Item form save error: $e');
      debugPrint('Stack trace: $stack');
      if (mounted) AppToast.showError(context, ErrorFormatter.format(e, 'Failed to save item'));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existingItem != null;
    final isInventory = _itemType == 'inventory_item';
    final isService = _itemType == 'service';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 800),
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isEdit ? 'Edit Item' : 'New Item',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                // Row 1: Item Type + Item Name
                responsiveFieldRow(
                  context: context,
                  flexes: [1, 2],
                  children: [
                    CxDropdownButton<String>(
                      initialValue: _itemType,
                      label: "Item Type",
                      items: const [
                        DropdownMenuItem(
                          value: 'non_inventory_item',
                          child: Text('Non-Inventory Item'),
                        ),
                        DropdownMenuItem(
                          value: 'inventory_item',
                          child: Text('Inventory Item'),
                        ),
                        DropdownMenuItem(
                          value: 'service',
                          child: Text('Service'),
                        ),
                      ],
                      onChanged: isEdit
                          ? null
                          : (v) => setState(() => _itemType = v!),
                    ),
                    Field(
                      value: _name,
                      label: 'Item Name *',
                      placeholder: "item names",
                      validator: (v) =>
                          v == null || v.isEmpty ? 'Required' : null,
                      onSaved: (v) => _name = v!.trim(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Row 2: Barcode + SKU
                responsiveFieldRow(
                  context: context,
                  flexes: [1, 1],
                  children: [
                    Field(
                      value: _barcode,
                      label: 'Barcode',
                      placeholder: "barcode",
                      onSaved: (v) => _barcode = v?.trim(),
                    ),
                    Field(
                      value: _sku,
                      label: 'SKU',
                      placeholder: "sku",
                      onSaved: (v) => _sku = v?.trim(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Row 3: Purchase Price + Description | Sale Price + Description
                responsiveFieldRow(
                  context: context,
                  flexes: [1, 1],
                  children: [
                    if (!isService)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AmountField(
                            value: _purchasePrice,
                            onChanged: (v) => _purchasePrice = v,
                            label: 'Purchase Price *',
                            isRequired: true,
                          ),
                          const SizedBox(height: 8),
                          Field(
                            value: _purchaseDescription,
                            label: 'Purchase Description',
                            maxLines: 2,
                            placeholder: "purchase description",
                            onSaved: (v) => _purchaseDescription = v?.trim(),
                          ),
                        ],
                      ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AmountField(
                          value: _salePrice,
                          onChanged: (v) => _salePrice = v,
                          label: 'Sale Price *',
                          isRequired: true,
                        ),
                        const SizedBox(height: 8),
                        Field(
                          value: _saleDescription,
                          label: 'Sale Description',
                          maxLines: 2,
                          placeholder: "sale description",
                          onSaved: (v) => _saleDescription = v?.trim(),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Row 4: Unit of Measure (Tax Rate disabled)
                // TODO: Tax disabled — uncomment Tax Rate field when tax feature is implemented.
                // Row(
                //   crossAxisAlignment: CrossAxisAlignment.start,
                //   children: [
                //     Expanded(
                //       child: AmountField(
                //         value: _taxRate,
                //         onChanged: (v) => _taxRate = v,
                //         label: 'Tax Rate (%)',
                //       ),
                //     ),
                //     const SizedBox(width: 16),
                responsiveFieldRow(
                  context: context,
                  flexes: [1],
                  children: [
                    Field(
                      placeholder: "unit of measure",
                      value: _unitOfMeasure,
                      label: 'Unit of Measure',
                      onSaved: (v) => _unitOfMeasure = v?.trim(),
                    ),
                  ],
                ),
                if (isInventory) ...[
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 16),
                  const Text(
                    'Inventory Tracking',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: _inventoryMethod,
                    decoration: const InputDecoration(
                      labelText: 'Costing Method *',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'weighted_average',
                        child: Text('Weighted Average'),
                      ),
                      DropdownMenuItem(
                        value: 'fifo',
                        child: Text('FIFO (First In, First Out)'),
                      ),
                      DropdownMenuItem(
                        value: 'specific_id',
                        child: Text('Specific Identification'),
                      ),
                    ],
                    onChanged: isEdit
                        ? null
                        : (v) => setState(() => _inventoryMethod = v!),
                    onSaved: (v) => _inventoryMethod = v ?? _inventoryMethod,
                  ),
                  if (!isEdit) ...[
                    const SizedBox(height: 16),
                    responsiveFieldRow(
                      context: context,
                      flexes: [1, 1],
                      children: [
                        AmountField(
                          value: _openingQuantity,
                          onChanged: (v) => _openingQuantity = v,
                          label: 'Opening Quantity',
                        ),
                        AmountField(
                          value: _openingUnitCost,
                          onChanged: (v) => _openingUnitCost = v,
                          label: 'Unit Cost',
                        ),
                      ],
                    ),
                  ],
                ],
                const SizedBox(height: 32),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 16),
                    ElevatedButton(
                      onPressed: _isSaving ? null : _save,
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Save'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
