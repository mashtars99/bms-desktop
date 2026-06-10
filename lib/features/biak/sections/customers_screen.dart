import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:data_table_2/data_table_2.dart';

import '../../../core/models/party.dart';
import '../../../core/services/party_service.dart';
import '../../../core/services/transaction_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/service_locator.dart';
import '../cubits/parties_cubit.dart';
import '../cubits/parties_state.dart';
import '../shared/dialogs/confirm_dialog.dart';
import '../shared/dialogs/party_form_dialog.dart';
import '../shared/helpers/transaction_edit_helper.dart';
import '../shared/widgets/amount_text.dart';
import '../shared/widgets/master_detail_layout.dart';
import '../shared/widgets/search_bar_widget.dart';
import '../shared/widgets/styled_paginated_data_table.dart';
import '../shared/widgets/transaction_menu.dart';
import '../shared/widgets/transaction_row_actions.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key, required this.businessId});
  final String businessId;

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  String _search = '';
  String? _selectedId;

  _PartyStatementDataSource? _statementSource;
  bool _isLoadingStatement = false;

  List<Party> _filterCustomers(List<Party> all) {
    final customers = all
        .where((p) => ["customer", "both"].contains(p.partyType))
        .toList();
    if (_search.isEmpty) return customers;
    return customers
        .where((p) => p.name.toLowerCase().contains(_search.toLowerCase()))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<PartiesCubit>().load();
    });
  }

  Future<void> _loadStatement(String partyId) async {
    setState(() => _isLoadingStatement = true);
    try {
      final items = await sl<PartyService>().getStatement(
        businessId: widget.businessId,
        partyId: partyId,
      );
      if (mounted) {
        setState(() {
          _statementSource = _PartyStatementDataSource(
            rows: items,
            context: context,
            businessId: widget.businessId,
            onDeleted: () {
              _loadStatement(partyId);
              context.read<PartiesCubit>().load();
            },
          );
          _isLoadingStatement = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statementSource = null;
          _isLoadingStatement = false;
        });
      }
    }
  }

  void _selectCustomer(Party p) {
    setState(() => _selectedId = p.id);
    _loadStatement(p.id);
  }

  Future<void> _deleteParty(Party party) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Confirm',
      message: 'Are you sure you want to delete ${party.name}? This cannot be undone.',
    );

    if (!confirmed) return;

    try {
      await sl<PartyService>().deleteParty(widget.businessId, party.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Customer deleted')));
        context.read<PartiesCubit>().removeParty(party.id);
        setState(() {
          _selectedId = null;
          _statementSource = null;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Cannot delete: $e')));
      }
    }
  }

  Widget _buildNewTransactionDropdown() {
    return TransactionMenu(
      businessId: widget.businessId,
      items: [
        TransactionMenuItem(
          label: 'New Customer',
          onTap: () async {
            final newParty = await showPartyFormDialog(
              context,
              businessId: widget.businessId,
              defaultType: 'customer',
            );
            if (newParty != null && mounted) {
              context.read<PartiesCubit>().addParty(newParty);
            }
          },
        ),
        TransactionMenuItem(label: '', isDivider: true),
        TransactionMenuItem(
          label: 'Invoice',
          transactionType: 'sale_on_credit',
          requiresDesktop: true,
          partyTypeFilter: 'customer',
        ),
        TransactionMenuItem(
          label: 'Sales Receipt',
          transactionType: 'sale_on_cash',
          requiresDesktop: true,
          partyTypeFilter: 'customer',
        ),
        TransactionMenuItem(
          label: 'Sales Return',
          transactionType: 'sale_return',
          requiresDesktop: true,
          partyTypeFilter: 'customer',
        ),
        TransactionMenuItem(label: '', isDivider: true),
        TransactionMenuItem(
          label: 'Bill',
          transactionType: 'purchase_on_credit',
          partyTypeFilter: 'customer',
        ),
        TransactionMenuItem(
          label: 'Purchase Receipt',
          transactionType: 'purchase_on_cash',
          partyTypeFilter: 'customer',
        ),
        TransactionMenuItem(
          label: 'Purchase Return',
          transactionType: 'purchase_return',
          partyTypeFilter: 'customer',
        ),
        TransactionMenuItem(label: '', isDivider: true),
        TransactionMenuItem(
          label: 'Payment',
          transactionType: 'payment_received',
          partyTypeFilter: 'customer',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PartiesCubit, PartiesState>(
      builder: (context, state) {
        final isLoading = state is PartiesLoading || state is PartiesInitial;
        final parties = state is PartiesLoaded ? _filterCustomers(state.parties) : <Party>[];
        final selected = parties.where((p) => p.id == _selectedId).firstOrNull;

        return MasterDetailLayout(
          actions: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh Customers',
                onPressed: () {
                  context.read<PartiesCubit>().load();
                },
              ),
              const SizedBox(width: 8),
              _buildNewTransactionDropdown(),
            ],
          ),
          listPanel: Column(
            children: [
              SearchBarWidget(
                hint: 'Search customers...',
                onChanged: (v) => setState(() => _search = v),
              ),
              const Divider(height: 1),
              Expanded(
                child: isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : parties.isEmpty
                        ? const Center(
                            child: Text(
                              'No customers found',
                              style: TextStyle(color: AppColors.textMuted),
                            ),
                          )
                        : ListView.builder(
                            itemCount: parties.length,
                            itemBuilder: (context, i) {
                              final p = parties[i];
                              final isSelected = _selectedId == p.id;
                              return Container(
                                color: isSelected ? AppColors.primary : Colors.transparent,
                                child: ListTile(
                                  dense: true,
                                  title: Text(
                                    p.name,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: isSelected ? Colors.white : null,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'Balance: ${p.currentBalance?.toStringAsFixed(2) ?? '0.00'}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: isSelected ? Colors.white70 : AppColors.textMuted,
                                    ),
                                  ),
                                  onTap: () => _selectCustomer(p),
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
          detailPanel: selected == null
              ? const Center(
                  child: Text(
                    'Select a customer to view details',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                )
              : _buildDetailPanel(selected),
        );
      },
    );
  }

  Widget _buildDetailPanel(Party selected) {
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
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selected.name,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Type: ${selected.partyType}',
                        style: const TextStyle(color: AppColors.textMuted),
                      ),
                      if (selected.phone != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Phone: ${selected.phone}',
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                      ],
                      if (selected.address != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Address: ${selected.address}',
                          style: const TextStyle(color: AppColors.textSecondary),
                        ),
                      ],
                      const SizedBox(height: 16),
                      AmountText(
                        amount: selected.currentBalance ?? Decimal.zero,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.end,
                      children: [
                        OutlinedButton.icon(
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Edit'),
                          onPressed: () async {
                            final updated = await showPartyFormDialog(
                              context,
                              businessId: widget.businessId,
                              existing: selected,
                              defaultType: 'customer',
                            );
                            if (updated != null && mounted) {
                              context.read<PartiesCubit>().updateParty(updated);
                              setState(() => _selectedId = updated.id);
                            }
                          },
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(
                            Icons.delete_outline,
                            size: 16,
                            color: AppColors.error,
                          ),
                          label: const Text(
                            'Delete',
                            style: TextStyle(color: AppColors.error),
                          ),
                          onPressed: () => _deleteParty(selected),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: AppColors.error.withValues(alpha: 0.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(child: _buildDesktopStatement(selected)),
        ],
      ),
    );
  }

  Widget _buildDesktopStatement(Party selectedParty) {
    if (_isLoadingStatement) {
      return const Center(child: CircularProgressIndicator());
    }

    return StyledPaginatedDataTable(
      minWidth: 800,
      wrapInCard: false,
      rowsPerPage: 20,
      empty: const Center(child: Text('No transactions found')),
      columns: const [
        DataColumn2(label: Text('Date'), size: ColumnSize.S),
        DataColumn2(label: Text('Txn #'), size: ColumnSize.M),
        DataColumn2(label: Text('Type'), size: ColumnSize.L),
        DataColumn2(label: Text('Debit'), numeric: true, size: ColumnSize.M),
        DataColumn2(label: Text('Credit'), numeric: true, size: ColumnSize.M),
        DataColumn2(label: Text('Balance'), numeric: true, size: ColumnSize.M),
        DataColumn2(label: Text('Actions'), fixedWidth: 100),
      ],
      source: _statementSource ??
          _PartyStatementDataSource(
            rows: [],
            context: context,
            businessId: widget.businessId,
            onDeleted: () {},
          ),
    );
  }
}

class _PartyStatementDataSource extends DataTableSource {
  _PartyStatementDataSource({
    required List<Map<String, dynamic>> rows,
    required this.context,
    required this.businessId,
    required this.onDeleted,
  }) : _rows = rows;

  final List<Map<String, dynamic>> _rows;
  final BuildContext context;
  final String businessId;
  final VoidCallback onDeleted;

  String _formatType(String type) {
    return type.replaceAll('_', ' ').replaceFirstMapped(
          RegExp(r'^[a-z]'),
          (m) => m.group(0)!.toUpperCase(),
        );
  }

  Decimal _parseDecimal(dynamic value) {
    if (value == null) return Decimal.zero;
    if (value is num) return Decimal.parse(value.toString());
    return Decimal.tryParse(value.toString()) ?? Decimal.zero;
  }

  @override
  DataRow? getRow(int index) {
    if (index >= _rows.length) return null;
    final r = _rows[index];
    final txnId = r['id']?.toString() ?? '';
    final txnType = r['transaction_type']?.toString() ?? '';
    return DataRow(
      onSelectChanged: (_) {},
      cells: [
        DataCell(Text((r['date']?.toString() ?? '').split('T').first)),
        DataCell(Text(r['transaction_number']?.toString() ?? '')),
        DataCell(Text(_formatType(txnType))),
        DataCell(AmountText(amount: _parseDecimal(r['debit']))),
        DataCell(AmountText(amount: _parseDecimal(r['credit']))),
        DataCell(AmountText(amount: _parseDecimal(r['balance']))),
        DataCell(
          TransactionRowActions(
            transactionType: txnType,
            onEdit: () => TransactionEditHelper.editTransaction(
              context: context,
              businessId: businessId,
              transactionType: txnType,
              transactionId: txnId,
            ),
            onViewPdf: () {
              // PDF Preview not yet ported to desktop
            },
            onDelete: () => _confirmDelete(txnId, txnType),
          ),
        ),
      ],
    );
  }

  void _confirmDelete(String txnId, String txnType) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Confirm',
      message: 'Are you sure you want to delete this ${_formatType(txnType)} transaction? This cannot be undone.',
    );
    if (!confirmed) return;
    try {
      await sl<TransactionService>().deleteTransaction(businessId, txnId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Transaction deleted')));
        onDeleted();
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to delete: $e')));
      }
    }
  }

  @override
  bool get isRowCountApproximate => false;

  @override
  int get rowCount => _rows.length;

  @override
  int get selectedRowCount => 0;
}
