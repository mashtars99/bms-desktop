/// Cash & Capital section — merged view. Spec reference: §15.1.2.6 + §15.1.2.7
///
/// Single-panel view (no master-detail split) showing combined cash book
/// and capital summary with action buttons and a transactions table.
/// Uses [CashCapitalCubit] to fetch data from both endpoints.
library;

import '../../../core/utils/service_locator.dart';
import 'package:flutter/material.dart';
import '../shared/widgets/mobile_transaction_card_list.dart';
import '../../../core/services/cash_capital_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:data_table_2/data_table_2.dart';
import '../shared/widgets/styled_paginated_data_table.dart';

import '../../../core/services/transaction_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../cubits/cash_capital_cubit.dart';
import '../cubits/cash_capital_state.dart';
import '../shared/dialogs/pdf_preview_dialog.dart';
import '../shared/helpers/transaction_edit_helper.dart';
import '../shared/widgets/toast.dart';

import '../shared/widgets/transaction_menu.dart';
import '../shared/widgets/transaction_row_actions.dart';

class CashCapitalScreen extends StatefulWidget {
  const CashCapitalScreen({super.key, required this.businessId});
  final String businessId;

  @override
  State<CashCapitalScreen> createState() => _CashCapitalScreenState();
}

class _CashCapitalScreenState extends State<CashCapitalScreen>
    with SingleTickerProviderStateMixin {
  late final CashCapitalCubit _cubit;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _cubit = CashCapitalCubit(businessId: widget.businessId)..load();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _cubit.close();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // final isMobile = Responsive.isMobile(context);
    return BlocBuilder<CashCapitalCubit, CashCapitalState>(
      bloc: _cubit,
      builder: (context, state) {
        return Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              // ── Top bar with title + action buttons ──
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Cash & Capital',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh),
                      tooltip: 'Refresh Cash & Capital',
                      onPressed: () {
                        _cubit.load();
                        AppToast.showSuccess(
                          context,
                          'Refreshing cash & capital',
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    TransactionMenu(
                      businessId: widget.businessId,
                      items: [
                        TransactionMenuItem(
                          label: 'Capital Addition',
                          transactionType: 'capital_addition',
                        ),
                        TransactionMenuItem(
                          label: 'Capital Withdrawal',
                          transactionType: 'capital_withdrawal',
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // ── Body content ──
              Expanded(
                child: state is CashCapitalLoading
                    ? const Center(child: CircularProgressIndicator())
                    : state is CashCapitalError
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline,
                              size: 48,
                              color: AppColors.error,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Failed to load data',
                              style: TextStyle(
                                color: AppColors.error,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextButton(
                              onPressed: () => _cubit.load(),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : state is CashCapitalLoaded
                    ? _buildLoaded(state)
                    : const Center(child: CircularProgressIndicator()),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLoaded(CashCapitalLoaded state) {
    final isMobile = Responsive.isMobile(context);
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Summary cards — wrap on mobile, row on desktop ──
          isMobile
              ? Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _MobileSummaryCard(
                      title: 'Cash Balance',
                      value: state.currentCashBalance,
                      icon: Icons.payments_outlined,
                      color: AppColors.primary,
                    ),
                    _MobileSummaryCard(
                      title: 'Cash In',
                      value: state.totalCashIn,
                      icon: Icons.arrow_downward,
                      color: AppColors.success,
                    ),
                    _MobileSummaryCard(
                      title: 'Cash Out',
                      value: state.totalCashOut,
                      icon: Icons.arrow_upward,
                      color: AppColors.error,
                    ),
                    _MobileSummaryCard(
                      title: 'Net Equity',
                      value: state.netEquity,
                      icon: Icons.savings_outlined,
                      color: AppColors.warning,
                    ),
                  ],
                )
              : Row(
                  children: [
                    _SummaryCard(
                      title: 'Cash Balance',
                      value: state.currentCashBalance,
                      icon: Icons.payments_outlined,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 16),
                    _SummaryCard(
                      title: 'Cash In',
                      value: state.totalCashIn,
                      icon: Icons.arrow_downward,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 16),
                    _SummaryCard(
                      title: 'Cash Out',
                      value: state.totalCashOut,
                      icon: Icons.arrow_upward,
                      color: AppColors.error,
                    ),
                    const SizedBox(width: 16),
                    _SummaryCard(
                      title: 'Net Equity',
                      value: state.netEquity,
                      icon: Icons.savings_outlined,
                      color: AppColors.warning,
                    ),
                  ],
                ),
          const SizedBox(height: 24),

          // ── Tabs: Cash Transactions | Capital Transactions ──
          Align(
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                _buildTab('Cash Transactions', 0),
                const SizedBox(width: 8),
                _buildTab('Capital Transactions', 1),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // ── Cash transactions tab — mobile card list or desktop table ──
                    StyledPaginatedDataTable(
                        minWidth: 800,
                        wrapInCard: false,
                        rowsPerPage: 20,
                        empty: const Center(
                          child: Text('No cash transactions found'),
                        ),
                        columns: const [
                          DataColumn2(label: Text('Date'), size: ColumnSize.S),
                          DataColumn2(
                            label: Text('Transaction #'),
                            size: ColumnSize.M,
                          ),
                          DataColumn2(label: Text('Type'), size: ColumnSize.L),
                          DataColumn2(
                            label: Text('Cash In'),
                            numeric: true,
                            size: ColumnSize.M,
                          ),
                          DataColumn2(
                            label: Text('Cash Out'),
                            numeric: true,
                            size: ColumnSize.M,
                          ),
                          DataColumn2(
                            label: Text('Balance'),
                            numeric: true,
                            size: ColumnSize.M,
                          ),
                          DataColumn2(
                            label: Text('Actions'),
                            fixedWidth: 80,
                          ),
                        ],
                        source: _CashLedgerDataSource(
                          rows: state.cashEntries,
                          context: context,
                          businessId: widget.businessId,
                          onDeleted: () => _cubit.load(),
                        ),
                      ),
                // ── Capital transactions tab — mobile card list or desktop table ──
                Column(
                  children: [
                    Expanded(
                      child: StyledPaginatedDataTable(
                              minWidth: 800,
                              wrapInCard: false,
                              rowsPerPage: 20,
                              empty: const Center(
                                child: Text('No capital transactions found'),
                              ),
                              columns: const [
                                DataColumn2(
                                  label: Text('Date'),
                                  size: ColumnSize.S,
                                ),
                                DataColumn2(
                                  label: Text('Transaction #'),
                                  size: ColumnSize.M,
                                ),
                                DataColumn2(
                                  label: Text('Type'),
                                  size: ColumnSize.L,
                                ),
                                DataColumn2(
                                  label: Text('Amount'),
                                  numeric: true,
                                  size: ColumnSize.M,
                                ),
                                DataColumn2(
                                  label: Text('Payment Via'),
                                  size: ColumnSize.M,
                                ),
                                DataColumn2(
                                  label: Text('Running Equity'),
                                  numeric: true,
                                  size: ColumnSize.M,
                                ),
                                DataColumn2(
                                  label: Text('Actions'),
                                  fixedWidth: 80,
                                ),
                              ],
                              source: _CapitalLedgerDataSource(
                                rows: state.capitalEntries,
                                context: context,
                                businessId: widget.businessId,
                                onDeleted: () => _cubit.load(),
                              ),
                            ),
                    ),
                    if (state.hasMoreCapital)
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: FilledButton.tonal(
                          onPressed: () => _cubit.loadMoreCapital(),
                          child: const Text('Load More Capital Entries'),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTab(String label, int index) {
    final isSelected = _tabController.index == index;

    return InkWell(
      onTap: () {
        _tabController.animateTo(index);
      },
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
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

// ─── Summary Card Widget ────────────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mobile-optimized summary card with fixed width (for Wrap layout).
class _MobileSummaryCard extends StatelessWidget {
  const _MobileSummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    // Calculate half-width minus spacing
    final cardWidth = (MediaQuery.of(context).size.width - 48 - 12) / 2;
    return SizedBox(
      width: cardWidth,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(icon, size: 16, color: color),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Data Sources ────────────────────────────────────────────────────────────

/// Formats a transaction type string for display.
String _formatType(String type) {
  return type
      .replaceAll('_', ' ')
      .replaceFirstMapped(RegExp(r'^[a-z]'), (m) => m.group(0)!.toUpperCase());
}

/// Safely formats a numeric value as a 2-decimal string.
String _fmt(dynamic val) {
  if (val == null) return '0.00';
  if (val is num) return val.toStringAsFixed(2);
  final parsed = double.tryParse(val.toString());
  return parsed?.toStringAsFixed(2) ?? '0.00';
}

/// Data source for cash book transactions with row actions.
class _CashLedgerDataSource extends DataTableSource {
  _CashLedgerDataSource({
    required List<Map<String, dynamic>> rows,
    required this.context,
    required this.businessId,
    required this.onDeleted,
  }) : _rows = rows;

  final List<Map<String, dynamic>> _rows;
  final BuildContext context;
  final String businessId;
  final VoidCallback onDeleted;

  @override
  DataRow? getRow(int index) {
    if (index >= _rows.length) return null;
    final r = _rows[index];
    final txnType = r['transaction_type']?.toString() ?? '';
    final txnId = r['transaction_id']?.toString() ?? r['id']?.toString() ?? '';
    return DataRow(
      onSelectChanged: (_) {},
      cells: [
        DataCell(Text(r['date']?.toString() ?? '')),
        DataCell(Text(r['transaction_number']?.toString() ?? '')),
        DataCell(Text(_formatType(txnType))),
        DataCell(Text(_fmt(r['amount_in']))),
        DataCell(Text(_fmt(r['amount_out']))),
        DataCell(Text(_fmt(r['balance']))),
        DataCell(
          TransactionRowActions(
            transactionType: txnType,
            onEdit: () => TransactionEditHelper.editTransaction(
              context: context,
              businessId: businessId,
              transactionId: txnId,
              transactionType: txnType,
            ),
            onViewPdf: () => PdfPreviewDialog.show(
              context,
              businessId: businessId,
              transactionId: txnId,
              transactionType: txnType,
            ),
            onDelete: () => _confirmDelete(txnId, txnType),
          ),
        ),
      ],
    );
  }

  void _confirmDelete(String txnId, String txnType) {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        
        content: Text(
          'Are you sure you want to delete this ${_formatType(txnType)} transaction?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ).then((confirmed) async {
      if (confirmed != true) return;
      try {
        await sl<TransactionService>().deleteTransaction(
          businessId,
          txnId,
        );
        if (context.mounted) {
          AppToast.showSuccess(context, 'Transaction deleted');
          onDeleted();
        }
      } catch (e) {
        if (context.mounted)
          AppToast.showError(context, e.toString());
      }
    });
  }

  @override
  bool get isRowCountApproximate => false;
  @override
  int get rowCount => _rows.length;
  @override
  int get selectedRowCount => 0;
}

/// Data source for capital transactions with row actions.
class _CapitalLedgerDataSource extends DataTableSource {
  _CapitalLedgerDataSource({
    required List<Map<String, dynamic>> rows,
    required this.context,
    required this.businessId,
    required this.onDeleted,
  }) : _rows = rows;

  final List<Map<String, dynamic>> _rows;
  final BuildContext context;
  final String businessId;
  final VoidCallback onDeleted;

  @override
  DataRow? getRow(int index) {
    if (index >= _rows.length) return null;
    final r = _rows[index];
    final txnType = r['transaction_type']?.toString() ?? '';
    final txnId = r['transaction_id']?.toString() ?? r['id']?.toString() ?? '';
    final isAddition = txnType == 'capital_addition';
    return DataRow(
      onSelectChanged: (_) {},
      cells: [
        DataCell(Text(r['date']?.toString() ?? '')),
        DataCell(Text(r['transaction_number']?.toString() ?? '')),
        DataCell(Text(isAddition ? 'Addition' : 'Withdrawal')),
        DataCell(Text(_fmt(r['total_amount']))),
        DataCell(Text(_formatType(r['paid_via']?.toString() ?? 'cash'))),
        DataCell(Text(_fmt(r['running_equity']))),
        DataCell(
          TransactionRowActions(
            transactionType: txnType,
            onEdit: () => TransactionEditHelper.editTransaction(
              context: context,
              businessId: businessId,
              transactionId: txnId,
              transactionType: txnType,
            ),
            onDelete: () => _confirmDelete(txnId, txnType),
          ),
        ),
      ],
    );
  }

  void _confirmDelete(String txnId, String txnType) {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        
        content: Text(
          'Are you sure you want to delete this ${_formatType(txnType)} transaction?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ).then((confirmed) async {
      if (confirmed != true) return;
      try {
        await sl<TransactionService>().deleteTransaction(
          businessId,
          txnId,
        );
        if (context.mounted) {
          AppToast.showSuccess(context, 'Transaction deleted');
          onDeleted();
        }
      } catch (e) {
        if (context.mounted)
          AppToast.showError(context, e.toString());
      }
    });
  }

  @override
  bool get isRowCountApproximate => false;
  @override
  int get rowCount => _rows.length;
  @override
  int get selectedRowCount => 0;
}
