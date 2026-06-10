import 'dart:async';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:data_table_2/data_table_2.dart';
import 'package:intl/intl.dart';

import '../../../core/models/item.dart';
import '../../../core/services/item_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/decimal_helpers.dart';
import '../../../core/utils/service_locator.dart';
import '../cubits/items_cubit.dart';
import '../cubits/items_state.dart';
import '../shared/dialogs/confirm_dialog.dart';
import '../shared/dialogs/item_form_dialog.dart';
import '../shared/widgets/master_detail_layout.dart';
import '../shared/widgets/search_bar_widget.dart';
import '../shared/widgets/styled_paginated_data_table.dart';
import '../shared/widgets/transaction_menu.dart';

class ItemsScreen extends StatefulWidget {
  const ItemsScreen({super.key, required this.businessId});
  final String businessId;

  @override
  State<ItemsScreen> createState() => _ItemsScreenState();
}

class _ItemsScreenState extends State<ItemsScreen> with SingleTickerProviderStateMixin {
  String _search = '';
  Item? _selected;

  TabController? _tabController;

  _MovementDataSource? _movementSource;
  _LotDataSource? _lotSource;
  bool _isLoadingDetail = false;
  bool _showAverageCost = false;

  List<Item> _filter(List<Item> all) {
    if (_search.isEmpty) return all;
    return all
        .where((it) => it.name.toLowerCase().contains(_search.toLowerCase()))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController!.addListener(() {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ItemsCubit>().load();
    });
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _movementRows = [];
  List<Map<String, dynamic>> _lotRows = [];

  Future<void> _loadItemDetail(Item item) async {
    if (!item.isInventoryItem) return;
    setState(() => _isLoadingDetail = true);
    try {
      final mRows = await sl<ItemService>().getItemMovements(widget.businessId, item.id);
      final lRows = await sl<ItemService>().getItemLots(widget.businessId, item.id);
      
      if (mounted) {
        setState(() {
          _movementRows = mRows;
          _lotRows = lRows;
          _movementSource = _MovementDataSource(
            mRows,
            context,
            widget.businessId,
          );
          _lotSource = _LotDataSource(
            lRows,
            context,
            widget.businessId,
            item.id,
          );
          _isLoadingDetail = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _movementRows = [];
          _lotRows = [];
          _movementSource = _MovementDataSource(
            [],
            context,
            widget.businessId,
          );
          _lotSource = _LotDataSource([], context, widget.businessId, item.id);
          _isLoadingDetail = false;
        });
      }
    }
  }

  void _selectItem(Item item) {
    setState(() {
      _selected = item;
      _movementSource = null;
      _lotSource = null;
    });
    _tabController?.index = 0;
    _loadItemDetail(item);
  }

  Widget _buildNewTransactionDropdown() {
    return TransactionMenu(
      businessId: widget.businessId,
      items: [
        TransactionMenuItem(
          label: 'New Item',
          onTap: () async {
            final newItem = await ItemFormDialog.show(
              context,
              widget.businessId,
            );
            if (newItem != null && mounted) {
              context.read<ItemsCubit>().addItem(newItem);
            }
          },
        ),
        TransactionMenuItem(label: '', isDivider: true),
        TransactionMenuItem(
          label: 'Inventory Adjustment',
          transactionType: 'quantity_adjustment',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ItemsCubit, ItemsState>(
      builder: (context, state) {
        final isLoading = state is ItemsLoading || state is ItemsInitial;
        final items = state is ItemsLoaded ? _filter(state.items) : <Item>[];

        return MasterDetailLayout(
          actions: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh Items',
                onPressed: () {
                  context.read<ItemsCubit>().load();
                },
              ),
              const SizedBox(width: 8),
              _buildNewTransactionDropdown(),
            ],
          ),
          listPanel: Column(
            children: [
              SearchBarWidget(
                hint: 'Search items...',
                onChanged: (v) => setState(() => _search = v),
              ),
              const Divider(height: 1),
              Expanded(
                child: isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : items.isEmpty
                    ? const Center(
                        child: Text(
                          'No items found',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      )
                    : ListView.builder(
                        itemCount: items.length,
                        itemBuilder: (context, i) {
                          final it = items[i];
                          return Container(
                            color: _selected?.id == it.id ? AppColors.primary : Colors.transparent,
                            child: ListTile(
                              dense: true,
                            title: Text(
                              it.name,
                              style: TextStyle(
                                fontSize: 14,
                                color: _selected?.id == it.id ? Colors.white : null,
                              ),
                            ),
                            subtitle: Text(
                              '${it.sku ?? ''} · ${it.itemType}',
                              style: TextStyle(
                                fontSize: 11,
                                color: _selected?.id == it.id ? Colors.white70 : AppColors.textMuted,
                              ),
                            ),
                            trailing: it.isInventoryItem
                                ? Text(
                                    it.quantity?.toStringAsFixed(0) ?? '0',
                                    style: TextStyle(
                                      color: _selected?.id == it.id ? Colors.white70 : AppColors.textSecondary,
                                    ),
                                  )
                                : null,
                            onTap: () => _selectItem(it),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
          detailPanel: _selected == null
              ? const Center(
                  child: Text(
                    'Select an item',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                )
              : _buildDetailPanel(),
        );
      },
    );
  }

  Widget _buildDetailPanel() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.borderLight),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _selected!.name,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit'),
                      onPressed: () async {
                        final updated = await ItemFormDialog.show(
                          context,
                          widget.businessId,
                          existingItem: _selected,
                        );
                        if (updated != null && mounted) {
                          context.read<ItemsCubit>().updateItem(updated);
                          setState(() => _selected = updated);
                        }
                      },
                    ),
                    const SizedBox(width: 8),

                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.error,
                      ),
                      tooltip: 'Delete Item',
                      onPressed: () => _confirmDelete(context, _selected!),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Type: ${_selected!.itemType}',
                            style: const TextStyle(color: AppColors.textMuted),
                          ),
                          Text(
                            'Method: ${_selected!.inventoryMethod ?? 'N/A'}',
                          ),
                          Text('SKU: ${_selected!.sku ?? 'N/A'}'),
                          Text(
                            'Purchase: ${NumberFormat('#,##0.00').format(_selected!.purchasePrice.toDouble())} | Sale: ${NumberFormat('#,##0.00').format(_selected!.salePrice.toDouble())}',
                          ),
                        ],
                      ),
                    ),
                    if (_selected!.isInventoryItem)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'Qty: ${_selected!.quantity?.toStringAsFixed(0) ?? '0'}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: AppColors.primary,
                            ),
                          ),

                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Weighted Average: '),
                              Text(
                                _showAverageCost
                                    ? NumberFormat('#,##0.00').format(
                                        _selected!.averageCost?.toDouble() ??
                                            0.0,
                                      )
                                    : '***',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 8),
                              InkWell(
                                onTap: () => setState(
                                  () => _showAverageCost = !_showAverageCost,
                                ),
                                child: Icon(
                                  _showAverageCost
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                  size: 16,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (_selected!.isInventoryItem) ...[
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  _buildTab('Movements', 0),
                  const SizedBox(width: 8),
                  _buildTab('Lots', 1),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _isLoadingDetail
                  ? const Center(child: CircularProgressIndicator())
                  : TabBarView(
                      controller: _tabController,
                      children: [
                        StyledPaginatedDataTable(
                          minWidth: 700,
                          wrapInCard: false,
                          rowsPerPage: 20,
                          empty: const Center(
                            child: Text('No movements found'),
                          ),
                          columns: const [
                            DataColumn2(label: Text('Date'), size: ColumnSize.S),
                            DataColumn2(label: Text('Type'), size: ColumnSize.L),
                            DataColumn2(label: Text('Qty In'), numeric: true, size: ColumnSize.S),
                            DataColumn2(label: Text('Qty Out'), numeric: true, size: ColumnSize.S),
                            DataColumn2(label: Text('Unit Cost'), numeric: true, size: ColumnSize.M),
                          ],
                          source: _movementSource ?? _MovementDataSource([], context, widget.businessId),
                        ),
                        StyledPaginatedDataTable(
                          minWidth: 700,
                          wrapInCard: false,
                          rowsPerPage: 20,
                          empty: const Center(
                            child: Text('No lots found'),
                          ),
                          columns: const [
                            DataColumn2(label: Text('Date'), size: ColumnSize.S),
                            DataColumn2(label: Text('Lot #'), size: ColumnSize.M),
                            DataColumn2(label: Text('Qty Received'), numeric: true, size: ColumnSize.M),
                            DataColumn2(label: Text('Qty Remaining'), numeric: true, size: ColumnSize.M),
                            DataColumn2(label: Text('Unit Cost'), numeric: true, size: ColumnSize.M),
                          ],
                          source: _lotSource ?? _LotDataSource([], context, widget.businessId, _selected!.id),
                        ),
                      ],
                    ),
            ),
          ],
          if (!_selected!.isInventoryItem) ...[
            const SizedBox(height: 24),
            const Expanded(
              child: Center(
                child: Text(
                  'No inventory tracking for this item type',
                  style: TextStyle(color: AppColors.textMuted),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, Item item) async {
    final confirm = await showConfirmDialog(
      context,
      title: 'Delete Item',
      message: 'Are you sure you want to delete ${item.name}? This action cannot be undone.',
    );

    if (!confirm) return;

    try {
      await sl<ItemService>().deleteItem(widget.businessId, item.id);
      if (mounted) {
        context.read<ItemsCubit>().removeItem(item.id);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Item deleted successfully')));
        setState(() => _selected = null);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to delete item: $e')));
      }
    }
  }

  Widget _buildTab(String label, int index) {
    final isSelected = _tabController?.index == index;

    return InkWell(
      onTap: () {
        _tabController?.animateTo(index);
      },
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: isSelected ? AppColors.primary : AppColors.border,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _MovementDataSource extends DataTableSource {
  _MovementDataSource(this._rows, this.context, this.businessId);

  final List<Map<String, dynamic>> _rows;
  final BuildContext context;
  final String businessId;

  Decimal _parseDecimal(dynamic value) {
    if (value == null) return Decimal.zero;
    if (value is num) return Decimal.parse(value.toString());
    return Decimal.tryParse(value.toString()) ?? Decimal.zero;
  }

  @override
  DataRow? getRow(int index) {
    if (index >= _rows.length) return null;
    final r = _rows[index];
    final type = r['movement_type']?.toString() ?? '';
    final formattedType = type.replaceAll('_', ' ').replaceFirstMapped(
          RegExp(r'^[a-z]'),
          (m) => m.group(0)!.toUpperCase(),
        );

    return DataRow(
      cells: [
        DataCell(Text((r['date']?.toString() ?? '').split('T').first)),
        DataCell(Text(formattedType)),
        DataCell(Text(formatDecimal(_parseDecimal(r['quantity_in'])))),
        DataCell(Text(formatDecimal(_parseDecimal(r['quantity_out'])))),
        DataCell(Text(formatDecimal(_parseDecimal(r['unit_cost'])))),
      ],
    );
  }

  @override
  bool get isRowCountApproximate => false;
  @override
  int get rowCount => _rows.length;
  @override
  int get selectedRowCount => 0;
}

class _LotDataSource extends DataTableSource {
  _LotDataSource(this._rows, this.context, this.businessId, this.itemId);

  final List<Map<String, dynamic>> _rows;
  final BuildContext context;
  final String businessId;
  final String itemId;

  Decimal _parseDecimal(dynamic value) {
    if (value == null) return Decimal.zero;
    if (value is num) return Decimal.parse(value.toString());
    return Decimal.tryParse(value.toString()) ?? Decimal.zero;
  }

  @override
  DataRow? getRow(int index) {
    if (index >= _rows.length) return null;
    final r = _rows[index];

    return DataRow(
      cells: [
        DataCell(Text((r['date']?.toString() ?? '').split('T').first)),
        DataCell(Text(r['lot_number'] ?? r['serial_number'] ?? '—')),
        DataCell(Text(formatDecimal(_parseDecimal(r['quantity']), decimals: 0))),
        DataCell(Text(formatDecimal(_parseDecimal(r['quantity_remaining']), decimals: 0))),
        DataCell(Text(formatDecimal(_parseDecimal(r['unit_cost'])))),
      ],
    );
  }

  @override
  bool get isRowCountApproximate => false;
  @override
  int get rowCount => _rows.length;
  @override
  int get selectedRowCount => 0;
}
