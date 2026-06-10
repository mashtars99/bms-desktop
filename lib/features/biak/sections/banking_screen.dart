/// Banking section. Spec reference: §15.1.2.5
///
/// Reads from [BankAccountsCubit] for the account list and
/// [BankStatementCubit] for the selected account's ledger.
///
/// Mobile: list-only → detail push with card-based statement.
/// Web/Tablet: side-by-side split view with PaginatedDataTable2.
library;

import '../../../core/utils/service_locator.dart';
import 'package:bms_desktop/features/biak/shared/widgets/action_menu.dart';
import 'package:flutter/material.dart';
import '../shared/widgets/mobile_transaction_card_list.dart';
import '../../../core/services/bank_account_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:data_table_2/data_table_2.dart';
import '../shared/widgets/styled_paginated_data_table.dart';

import '../../../core/models/models.dart';
import '../../../core/services/transaction_service.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/decimal_helpers.dart';
import '../../../core/utils/responsive.dart';
import '../cubits/bank_accounts_cubit.dart';
import '../cubits/bank_accounts_state.dart';
import '../cubits/bank_statement_cubit.dart';
import '../cubits/bank_statement_state.dart';
import '../shared/dialogs/bank_account_form_dialog.dart';
import '../shared/dialogs/pdf_preview_dialog.dart';
import '../shared/helpers/transaction_edit_helper.dart';
import '../shared/widgets/master_detail_layout.dart';
import '../shared/widgets/search_bar_widget.dart';
import '../shared/widgets/toast.dart';

import '../shared/widgets/transaction_menu.dart';
import '../shared/widgets/transaction_row_actions.dart';

class BankingScreen extends StatefulWidget {
  const BankingScreen({super.key, required this.businessId});
  final String businessId;

  @override
  State<BankingScreen> createState() => _BankingScreenState();
}

class _BankingScreenState extends State<BankingScreen> {
  String _search = '';
  BankAccount? _selected;

  /// Cubit for the selected account's statement — created lazily.
  late final BankStatementCubit _statementCubit;

  @override
  void initState() {
    super.initState();
    _statementCubit = BankStatementCubit(businessId: widget.businessId);
  }

  @override
  void dispose() {
    _statementCubit.close();
    super.dispose();
  }

  List<BankAccount> _filter(List<BankAccount> all) {
    if (_search.isEmpty) return all;
    return all
        .where(
          (a) =>
              a.name.toLowerCase().contains(_search.toLowerCase()) ||
              a.bankName.toLowerCase().contains(_search.toLowerCase()),
        )
        .toList();
  }

  /// Called when a bank account is selected — triggers statement fetch.
  void _selectAccount(BankAccount account) {
    setState(() => _selected = account);
    _statementCubit.loadStatement(account.id);
  }

  /// Builds the "＋ New" dropdown with transaction types relevant to banking.
  Widget _buildNewTransactionDropdown({bool asFab = false}) {
    return TransactionMenu(
      businessId: widget.businessId,
      asFab: asFab,
      items: [
        TransactionMenuItem(
          label: 'New Bank Account',
          onTap: () async {
            final newAcc = await BankAccountFormDialog.show(
              context,
              widget.businessId,
            );
            if (newAcc != null) {
              context.read<BankAccountsCubit>().addAccount(newAcc);
            }
          },
        ),
        TransactionMenuItem(label: '', isDivider: true),
        TransactionMenuItem(
          label: 'Bank Transfer',
          transactionType: 'bank_transfer',
        ),
        TransactionMenuItem(
          label: 'Cash Deposit',
          transactionType: 'cash_deposit',
        ),
        TransactionMenuItem(
          label: 'Cash Withdrawal',
          transactionType: 'cash_withdrawal',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);

    return BlocBuilder<BankAccountsCubit, BankAccountsState>(
      builder: (context, state) {
        final isLoading =
            state is BankAccountsLoading || state is BankAccountsInitial;
        final accounts = state is BankAccountsLoaded
            ? _filter(state.accounts)
            : <BankAccount>[];

        return MasterDetailLayout(
          
          // Mobile: show detail when a bank account is selected
          
          
          
          actions: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(Icons.refresh, size: 20),
                tooltip: 'Refresh Bank Data',
                onPressed: () {
                  context.read<BankAccountsCubit>().load(forceRefresh: true);
                  if (_selected != null) {
                    _statementCubit.loadStatement(_selected!.id);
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
                    : accounts.isEmpty
                    ? const Center(
                        child: Text(
                          'No bank accounts found',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      )
                    : ListView.builder(
                        itemCount: accounts.length,
                        itemBuilder: (context, i) {
                          final a = accounts[i];
                          return Container(
                            color: _selected?.id == a.id ? AppColors.primary : Colors.transparent,
                            child: ListTile(
                              dense: true,
                            title: Text(
                              a.name,
                              style: TextStyle(
                                fontSize: 14,
                                color: _selected?.id == a.id ? Colors.white : null,
                              ),
                            ),
                            subtitle: Text(
                              a.bankName,
                              style: TextStyle(
                                fontSize: 11,
                                color: _selected?.id == a.id ? Colors.white70 : AppColors.textMuted,
                              ),
                            ),
                            onTap: () => _selectAccount(a),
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
                    'Select a bank account',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                )
              : _buildDetailPanel(isMobile),
        );
      },
    );
  }

  /// Builds the detail panel — adapts statement display for mobile vs desktop.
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
                            final updated = await BankAccountFormDialog.show(
                              context,
                              widget.businessId,
                              existingAccount: _selected,
                            );
                            if (updated != null) {
                              if (context.mounted) {
                                context.read<BankAccountsCubit>().updateAccount(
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
                            _confirmBankAccountDelete(_selected!.id);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Bank: ${_selected!.bankName}',
                  style: const TextStyle(color: AppColors.textMuted),
                ),
                if (_selected!.accountNumber != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Account No: ${_selected!.accountNumber}',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ],
                if (_selected!.iban != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'IBAN: ${_selected!.iban}',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ],
                if (_selected!.currentBalance != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Balance: ${formatDecimal(_selected!.currentBalance!)}',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 8),
          const Text(
            'Statement',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          // Statement — mobile: card list, desktop: data table
          Expanded(
            child: BlocBuilder<BankStatementCubit, BankStatementState>(
              bloc: _statementCubit,
              builder: (context, stmtState) {
                if (stmtState is BankStatementLoading) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (stmtState is BankStatementError) {
                  return Center(
                    child: Text(
                      'Error: ${stmtState.message}',
                      style: const TextStyle(color: AppColors.error),
                    ),
                  );
                }
                final entries = stmtState is BankStatementLoaded
                    ? stmtState.entries
                    : <Map<String, dynamic>>[];

                return _buildDesktopStatement(entries);
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Confirms bank account deletion.
  void _confirmBankAccountDelete(String accountId) {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        
        content: const Text(
          'Are you sure you want to delete this bank account? '
          'This action cannot be undone and will fail if there are transactions other than the opening balance.',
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
        await sl<BankAccountService>().deleteBankAccount(
          widget.businessId,
          accountId,
        );
        if (context.mounted) {
          AppToast.showSuccess(context, 'Bank account deleted');
          context.read<BankAccountsCubit>().load(); // reload the list
          setState(() {
            if (_selected?.id == accountId) {
              _selected = null;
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

  /// Mobile: card-based bank statement list.

  /// Desktop: paginated data table (original behavior).
  Widget _buildDesktopStatement(List<Map<String, dynamic>> entries) {
    return StyledPaginatedDataTable(
      minWidth: 800,
      wrapInCard: false,
      rowsPerPage: 20,
      empty: const Center(child: Text('No transactions found')),
      columns: const [
        DataColumn2(label: Text('Date'), size: ColumnSize.S),
        DataColumn2(label: Text('Description'), size: ColumnSize.L),
        DataColumn2(label: Text('Reference'), size: ColumnSize.M),
        DataColumn2(label: Text('Debit/In'), numeric: true, size: ColumnSize.M),
        DataColumn2(
          label: Text('Credit/Out'),
          numeric: true,
          size: ColumnSize.M,
        ),
        DataColumn2(label: Text('Balance'), numeric: true, size: ColumnSize.M),
        DataColumn2(label: Text('Actions'), fixedWidth: 80),
      ],
      source: _BankStatementDataSource(
        rows: entries,
        context: context,
        businessId: widget.businessId,
        onDeleted: () {
          if (_selected != null) {
            _statementCubit.loadStatement(_selected!.id, forceRefresh: true);
          }
        },
      ),
    );
  }
}

/// Data source for the bank statement table with row actions.
class _BankStatementDataSource extends DataTableSource {
  _BankStatementDataSource({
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
    return type
        .replaceAll('_', ' ')
        .replaceFirstMapped(
          RegExp(r'^[a-z]'),
          (m) => m.group(0)!.toUpperCase(),
        );
  }

  String _fmt(dynamic val) {
    if (val == null) return '0.00';
    if (val is num) return val.toStringAsFixed(2);
    final parsed = double.tryParse(val.toString());
    return parsed?.toStringAsFixed(2) ?? '0.00';
  }

  @override
  DataRow? getRow(int index) {
    if (index >= _rows.length) return null;
    final r = _rows[index];
    final type = r['transaction_type']?.toString() ?? '';
    final txnId = r['transaction_id']?.toString() ?? '';
    final notes = r['description']?.toString() ?? '';
    final desc = notes.isNotEmpty
        ? '${_formatType(type)} — $notes'
        : _formatType(type);

    return DataRow(
      onSelectChanged: (_) {},
      cells: [
        DataCell(Text(r['date']?.toString() ?? '')),
        DataCell(Text(desc, overflow: TextOverflow.ellipsis)),
        DataCell(Text(r['transaction_number']?.toString() ?? '')),
        DataCell(Text(_fmt(r['debit']))),
        DataCell(Text(_fmt(r['credit']))),
        DataCell(Text(_fmt(r['balance']))),
        DataCell(
          TransactionRowActions(
            transactionType: type,
            onEdit: () => TransactionEditHelper.editTransaction(
              context: context,
              businessId: businessId,
              transactionId: txnId,
              transactionType: type,
            ),
            onViewPdf: () => PdfPreviewDialog.show(
              context,
              businessId: businessId,
              transactionId: txnId,
              transactionType: type,
            ),
            onDelete: () => _confirmDelete(txnId, type),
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
        print("txnid: $txnId");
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
