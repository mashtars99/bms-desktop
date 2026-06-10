library;
/// Expense Book section. Spec reference: §15.1.2.4
///
/// Reads from [ExpenseCategoriesCubit] provided at the BiakShell level.
/// When a category is selected, expense transactions for that category
/// are fetched from the API.
///
/// Mobile: list-only → detail push with card-based expense list.
/// Web/Tablet: side-by-side split view with PaginatedDataTable2.
import '../../../core/utils/service_locator.dart';

import 'package:bms_desktop/features/biak/shared/widgets/action_menu.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:data_table_2/data_table_2.dart';
import '../shared/widgets/styled_paginated_data_table.dart';

import '../../../core/models/models.dart';
import '../../../core/models/transaction.dart';
import '../../../core/services/transaction_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/decimal_helpers.dart';
import '../../../core/utils/responsive.dart';
import '../cubits/expense_categories_cubit.dart';
import '../cubits/expense_categories_state.dart';
import '../../../core/services/expense_category_service.dart';

import '../shared/dialogs/expense_category_form_dialog.dart';
import '../shared/helpers/transaction_edit_helper.dart';
import '../shared/widgets/master_detail_layout.dart';
import '../shared/widgets/search_bar_widget.dart';
import '../shared/widgets/toast.dart';

import '../shared/widgets/transaction_menu.dart';
import '../shared/widgets/transaction_row_actions.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key, required this.businessId});
  final String businessId;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  String _search = '';
  ExpenseCategory? _selected;

  /// Expense transaction data source, refreshed when a category is selected.
  _ExpenseDataSource? _expenseSource;
  bool _isLoadingExpenses = false;

  /// Raw expense rows for mobile card list.
  List<Transaction> _expenseRows = [];

  List<ExpenseCategory> _filter(List<ExpenseCategory> all) {
    if (_search.isEmpty) return all;
    return all
        .where((c) => c.name.toLowerCase().contains(_search.toLowerCase()))
        .toList();
  }

  /// Fetches expense transactions for the selected category from the API.
  Future<void> _loadExpenses(String categoryId) async {
    setState(() => _isLoadingExpenses = true);
    try {
      final itemsRaw = await sl<TransactionService>().getTransactions(
        widget.businessId,
      );
      if (mounted) {
        final items = itemsRaw.map((e) => Transaction.fromJson(e)).toList();
        setState(() {
          _expenseRows = items;
          _expenseSource = _ExpenseDataSource(
            rows: items,
            context: context,
            businessId: widget.businessId,
            onDeleted: () => _loadExpenses(categoryId),
          );
          _isLoadingExpenses = false;
        });
      }
    } catch (e) {
      debugPrint('Expense load error: $e');
      if (mounted) {
        setState(() {
          _expenseRows = [];
          _expenseSource = _ExpenseDataSource(
            rows: [],
            context: context,
            businessId: widget.businessId,
            onDeleted: () {},
          );
          _isLoadingExpenses = false;
        });
      }
    }
  }

  /// Selects a category and triggers expense transaction fetch.
  void _selectCategory(ExpenseCategory c) {
    setState(() => _selected = c);
    _loadExpenses(c.id);
  }

  /// Builds the "＋ New" dropdown with transaction types relevant to expenses.
  Widget _buildNewTransactionDropdown({bool asFab = false}) {
    return TransactionMenu(
      businessId: widget.businessId,
      asFab: asFab,
      items: [
        TransactionMenuItem(
          label: 'New Category',
          onTap: () async {
            final newCat = await ExpenseCategoryFormDialog.show(
              context,
              widget.businessId,
            );
            if (newCat != null) {
              context.read<ExpenseCategoriesCubit>().addCategory(newCat);
            }
          },
        ),
        TransactionMenuItem(label: '', isDivider: true),
        TransactionMenuItem(
          label: 'Record Expense',
          transactionType: 'expense',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);

    return BlocBuilder<ExpenseCategoriesCubit, ExpenseCategoriesState>(
      builder: (context, state) {
        final isLoading =
            state is ExpenseCategoriesLoading ||
            state is ExpenseCategoriesInitial;
        final categories = state is ExpenseCategoriesLoaded
            ? _filter(state.categories)
            : <ExpenseCategory>[];

        return MasterDetailLayout(
          
          // Mobile: show detail when a category is selected
          
          
          // FAB on mobile for primary action
          
          actions: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.refresh, size: 20),
                tooltip: 'Refresh Expenses',
                onPressed: () {
                  context.read<ExpenseCategoriesCubit>().load(
                    forceRefresh: true,
                  );
                  if (_selected != null) {
                    _loadExpenses(_selected!.id);
                  }
                },
              ),
              const SizedBox(width: 8),
              _buildNewTransactionDropdown(),
            ],
          ),
          listPanel: Column(
            children: [
              SearchBarWidget(
                
                onChanged: (v) => setState(() => _search = v),
              ),
              const Divider(height: 1),
              Expanded(
                child: isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : categories.isEmpty
                    ? const Center(
                        child: Text(
                          'No categories found',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      )
                    : ListView.builder(
                        itemCount: categories.length,
                        itemBuilder: (context, i) {
                          final c = categories[i];
                          return Container(
                            color: _selected?.id == c.id ? AppColors.primary : Colors.transparent,
                            child: ListTile(
                              dense: true,
                            title: Text(
                              c.name,
                              style: TextStyle(
                                fontSize: 14,
                                color: _selected?.id == c.id ? Colors.white : null,
                              ),
                            ),
                            subtitle: c.description != null
                                ? Text(
                                    c.description!,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: _selected?.id == c.id ? Colors.white70 : AppColors.textMuted,
                                    ),
                                  )
                                : null,
                            onTap: () => _selectCategory(c),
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
                    'Select an expense category',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                )
              : _buildDetailPanel(isMobile),
        );
      },
    );
  }

  /// Builds the detail panel — adapts expense display for mobile vs desktop.
  Widget _buildDetailPanel(bool isMobile) {
    return Padding(
      padding: EdgeInsets.all(isMobile ? 16 : 24),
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
                    ActionMenu(
                      items: [
                        ActionMenuItem(
                          label: 'Edit',
                          icon: Icons.edit_outlined,
                          onTap: () async {
                            final updated = await ExpenseCategoryFormDialog.show(
                              context,
                              widget.businessId,
                              existingCategory: _selected,
                            );
                            if (updated != null) {
                              if (context.mounted) {
                                context.read<ExpenseCategoriesCubit>().updateCategory(
                                  updated,
                                );
                              }
                              setState(() => _selected = updated);
                            }
                          },
                        ),
                        ActionMenuItem(
                          label: 'Delete',
                          icon: Icons.delete_outline,
                          isDestructive: true,
                          onTap: () {
                            _confirmCategoryDelete(_selected!.id);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                if (_selected!.description != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _selected!.description!,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 8),
          const Text(
            'Expenses',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          // Expense transactions — mobile: card list, desktop: data table
          Expanded(
            child: isMobile ? _buildMobileExpenses() : _buildDesktopExpenses(),
          ),
        ],
      ),
    );
  }

  /// Mobile: card-based expense list.
  Widget _buildMobileExpenses() {
    if (_isLoadingExpenses) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_expenseRows.isEmpty) {
      return const Center(
        child: Text(
          'No expenses found',
          style: TextStyle(color: AppColors.textMuted),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      itemCount: _expenseRows.length,
      itemBuilder: (context, i) {
        final r = _expenseRows[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _showExpenseActions(r),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        r.transactionNumber,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        r.date.toIso8601String().split('T').first,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  if (r.details?['description'] != null ||
                      (r.notes != null && r.notes!.isNotEmpty)) ...[
                    const SizedBox(height: 4),
                    Text(
                      r.details?['description']?.toString() ?? r.notes ?? '',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (r.paidVia != null)
                        Text(
                          'Paid via: ${r.paidVia}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      const Spacer(),
                      Text(
                        formatDecimal(r.totalAmount),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.error,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Shows actions bottom sheet for an expense on mobile.
  void _showExpenseActions(Transaction txn) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                
                onTap: () {
                  Navigator.pop(ctx);
                  TransactionEditHelper.editTransaction(
                    context: context,
                    businessId: widget.businessId,
                    transactionId: txn.id,
                    transactionType: 'expense',
                  );
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Delete',
                  style: TextStyle(color: AppColors.error),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmMobileDelete(txn.id);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Confirms deletion on mobile.
  void _confirmMobileDelete(String txnId) {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        
        content: const Text('Are you sure you want to delete this expense?'),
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
          widget.businessId,
          txnId,
        );
        if (context.mounted) {
          AppToast.showSuccess(context, 'Expense deleted');
          if (_selected != null) _loadExpenses(_selected!.id);
        }
      } catch (e) {
        if (context.mounted)
          AppToast.showError(context, e.toString());
      }
    });
  }

  /// Confirms category deletion.
  void _confirmCategoryDelete(String categoryId) {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        
        content: const Text(
          'Are you sure you want to delete this expense category? '
          'This action cannot be undone and will fail if there are expenses attached to it.',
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
        await sl<ExpenseCategoryService>().deleteExpenseCategory(
          widget.businessId,
          categoryId,
        );
        if (context.mounted) {
          AppToast.showSuccess(context, 'Category deleted');
          context.read<ExpenseCategoriesCubit>().removeCategory(categoryId);
          setState(() {
            if (_selected?.id == categoryId) {
              _selected = null;
              _expenseRows = [];
              _expenseSource = null;
            }
          });
        }
      } catch (e) {
        if (context.mounted) {
          AppToast.showError(context, e.toString());
        }
      }
    });
  }

  /// Desktop: paginated data table (original behavior).
  Widget _buildDesktopExpenses() {
    if (_isLoadingExpenses) {
      return const Center(child: CircularProgressIndicator());
    }
    return StyledPaginatedDataTable(
      minWidth: 600,
      wrapInCard: false,
      rowsPerPage: 20,
      empty: const Center(child: Text('No expenses found')),
      columns: const [
        DataColumn2(label: Text('Date'), size: ColumnSize.S),
        DataColumn2(label: Text('Txn #'), size: ColumnSize.M),
        DataColumn2(label: Text('Description'), size: ColumnSize.L),
        DataColumn2(label: Text('Paid Via'), size: ColumnSize.M),
        DataColumn2(label: Text('Amount'), numeric: true, size: ColumnSize.M),
        DataColumn2(label: Text('Actions'), fixedWidth: 80),
      ],
      source:
          _expenseSource ??
          _ExpenseDataSource(
            rows: [],
            context: context,
            businessId: widget.businessId,
            onDeleted: () {},
          ),
    );
  }
}

/// Data source for the expense transactions table with row actions.
class _ExpenseDataSource extends DataTableSource {
  _ExpenseDataSource({
    required List<Transaction> rows,
    required this.context,
    required this.businessId,
    required this.onDeleted,
  }) : _rows = rows;

  final List<Transaction> _rows;
  final BuildContext context;
  final String businessId;
  final VoidCallback onDeleted;

  @override
  DataRow? getRow(int index) {
    if (index >= _rows.length) return null;
    final r = _rows[index];
    final txnId = r.id;
    return DataRow(
      onSelectChanged: (_) {},
      cells: [
        DataCell(Text(r.date.toIso8601String().split('T').first)),
        DataCell(Text(r.transactionNumber)),
        DataCell(Text(r.details?['description']?.toString() ?? r.notes ?? '')),
        DataCell(Text(r.paidVia ?? '')),
        DataCell(Text(formatDecimal(r.totalAmount))),
        DataCell(
          TransactionRowActions(
            transactionType: 'expense',
            onEdit: () => TransactionEditHelper.editTransaction(
              context: context,
              businessId: businessId,
              transactionId: txnId,
              transactionType: 'expense',
            ),
            onDelete: () => _confirmDelete(txnId),
          ),
        ),
      ],
    );
  }

  void _confirmDelete(String txnId) {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        
        content: const Text('Are you sure you want to delete this expense?'),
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
          AppToast.showSuccess(context, 'Expense deleted');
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
