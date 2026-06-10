library;
/// Reports section. Spec reference: §15.1.2.8, §7.10
///
/// Master-detail: report list on left, report output on right.
/// Uses [ReportsCubit] for BLoC state management.
import '../../../core/utils/service_locator.dart';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:data_table_2/data_table_2.dart';
import '../shared/widgets/styled_paginated_data_table.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../cubits/reports_cubit.dart';
import '../cubits/reports_state.dart';
import '../shared/widgets/master_detail_layout.dart';
import '../shared/widgets/party_selector.dart';
import '../shared/widgets/project_selector.dart';
import '../shared/services/report_export_service.dart';
import '../shared/widgets/toast.dart';

import '../../../core/services/business_service.dart';

// ── Report definitions matching spec §7.10 ─────────────────────────────────

class _ReportDef {
  const _ReportDef(
    this.key,
    this.title,
    this.icon,
    this.desc,
    this.needsDates, {
    this.needsPartyType,
    this.needsProject = false,
  });
  final String key, title, desc;
  final IconData icon;
  final bool needsDates;
  final String? needsPartyType;
  final bool needsProject;
}

const _reports = [
  _ReportDef(
    'income_statement',
    'Income Statement',
    Icons.trending_up,
    'Revenue, COGS, expenses, and net profit for a period.',
    true,
  ),
  _ReportDef(
    'item_income',
    'Item-wise Income',
    Icons.view_list,
    'Per-item revenue, COGS, profit, and margin.',
    true,
  ),
  _ReportDef(
    'cash_flow',
    'Cash Flow',
    Icons.water_drop_outlined,
    'Cash inflow and outflow summary.',
    true,
  ),
  _ReportDef(
    'expense_summary',
    'Expense Summary',
    Icons.receipt_long,
    'Total expenses grouped by category.',
    true,
  ),
  _ReportDef(
    'inventory_valuation',
    'Inventory Valuation',
    Icons.inventory_2_outlined,
    'Current stock levels and value.',
    false,
  ),
  _ReportDef(
    'stock_movements',
    'Stock Movements',
    Icons.swap_vert,
    'Inventory movement history.',
    true,
  ),
  _ReportDef(
    'receivable',
    'Receivables',
    Icons.arrow_downward,
    'Outstanding customer balances.',
    false,
  ),
  _ReportDef(
    'payable',
    'Payables',
    Icons.arrow_upward,
    'Outstanding vendor balances.',
    false,
  ),
  _ReportDef(
    'customer_statement',
    'Customer Statement',
    Icons.person_outline,
    'Statement for a specific customer.',
    true,
    needsPartyType: 'customer',
  ),
  _ReportDef(
    'vendor_statement',
    'Vendor Statement',
    Icons.store_outlined,
    'Statement for a specific vendor.',
    true,
    needsPartyType: 'vendor',
  ),
  _ReportDef(
    'customer_statement_project',
    'Customer Statement by Project',
    Icons.account_tree_outlined,
    'Statement for a specific customer and project.',
    true,
    needsPartyType: 'customer',
    needsProject: true,
  ),
  _ReportDef(
    'vendor_statement_project',
    'Vendor Statement by Project',
    Icons.account_tree_outlined,
    'Statement for a specific vendor and project.',
    true,
    needsPartyType: 'vendor',
    needsProject: true,
  ),
  _ReportDef(
    'balance_sheet',
    'Balance Sheet',
    Icons.account_balance_outlined,
    'Current snapshot of assets and liabilities.',
    false,
  ),
];

// ── Date range presets ─────────────────────────────────────────────────────

enum _DatePreset {
  today,
  thisWeek,
  thisMonth,
  lastMonth,
  thisQuarter,
  thisYear,
  lastYear,
  custom,
}

String _presetLabel(_DatePreset p) => switch (p) {
  _DatePreset.today => 'Today',
  _DatePreset.thisWeek => 'This Week',
  _DatePreset.thisMonth => 'This Month',
  _DatePreset.lastMonth => 'Last Month',
  _DatePreset.thisQuarter => 'This Quarter',
  _DatePreset.thisYear => 'This Year',
  _DatePreset.lastYear => 'Last Year',
  _DatePreset.custom => 'Custom',
};

(DateTime, DateTime) _presetDates(_DatePreset p) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  return switch (p) {
    _DatePreset.today => (today, today),
    _DatePreset.thisWeek => (
      today.subtract(Duration(days: today.weekday - 1)),
      today,
    ),
    _DatePreset.thisMonth => (DateTime(now.year, now.month, 1), today),
    _DatePreset.lastMonth => (
      DateTime(now.year, now.month - 1, 1),
      DateTime(now.year, now.month, 0),
    ),
    _DatePreset.thisQuarter => (
      DateTime(now.year, ((now.month - 1) ~/ 3) * 3 + 1, 1),
      today,
    ),
    _DatePreset.thisYear => (DateTime(now.year, 1, 1), today),
    _DatePreset.lastYear => (
      DateTime(now.year - 1, 1, 1),
      DateTime(now.year - 1, 12, 31),
    ),
    _DatePreset.custom => (DateTime(now.year, now.month, 1), today),
  };
}

// ── Screen ─────────────────────────────────────────────────────────────────

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, required this.businessId});
  final String businessId;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  _ReportDef? _selected;
  late final ReportsCubit _cubit;
  _DatePreset _preset = _DatePreset.thisMonth;
  late DateTime _startDate;
  late DateTime _endDate;
  String? _selectedPartyId;
  String? _selectedProjectId;
  final _dateFmt = DateFormat('yyyy-MM-dd');

  @override
  void initState() {
    super.initState();
    _cubit = ReportsCubit(businessId: widget.businessId);
    final dates = _presetDates(_preset);
    _startDate = dates.$1;
    _endDate = dates.$2;
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  void _selectReport(_ReportDef r) {
    setState(() {
      _selected = r;
      _selectedPartyId = null;
      _selectedProjectId = null;
    });
    _cubit.clear();
  }

  void _runReport() {
    if (_selected == null) return;
    if (_selected!.needsPartyType != null && _selectedPartyId == null) {
      AppToast.showError(
        context,
        'Please select a ${_selected!.needsPartyType}',
      );
      return;
    }
    _cubit.generate(
      _selected!.key,
      startDate: _selected!.needsDates ? _dateFmt.format(_startDate) : null,
      endDate: _selected!.needsDates ? _dateFmt.format(_endDate) : null,
      partyId: _selectedPartyId,
      projectId: _selectedProjectId,
    );
  }

  Future<void> _pickDate(bool isStart) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isStart ? _startDate : _endDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
        } else {
          _endDate = picked;
        }
        _preset = _DatePreset.custom;
      });
    }
  }

  Future<void> _exportPdf() async {
    final state = _cubit.state;
    if (state is! ReportsLoaded) {
      AppToast.showError(context, 'Please generate a report first.');
      return;
    }
    try {
      final business = await sl<BusinessService>().getBusiness();
      await ReportExportService.exportPdf(
        state.reportKey,
        _selected!.title,
        state.data,
        business?.name ?? '',
      );
      if (mounted) AppToast.showSuccess(context, 'PDF Exported Successfully!');
    } catch (e) {
      if (mounted)
        AppToast.showError(
          context,
          e.toString(),
        );
    }
  }

  Future<void> _exportCsv() async {
    final state = _cubit.state;
    if (state is! ReportsLoaded) {
      AppToast.showError(context, 'Please generate a report first.');
      return;
    }
    try {
      await ReportExportService.exportCsv(
        state.reportKey,
        _selected!.title,
        state.data,
      );
      if (mounted) AppToast.showSuccess(context, 'CSV Exported Successfully!');
    } catch (e) {
      if (mounted)
        AppToast.showError(
          context,
          e.toString(),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);

    return MasterDetailLayout(
      
      // Mobile: show detail when a report is selected
      
      
      listPanel: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: _reports.length,
        itemBuilder: (context, i) {
          final r = _reports[i];
          return Container(
            color: _selected?.key == r.key ? AppColors.primary : Colors.transparent,
            child: ListTile(
            leading: Icon(r.icon, color: AppColors.primary, size: 20),
            title: Text(
              r.title,
              style: TextStyle(
                fontWeight: FontWeight.w500, 
                fontSize: 14,
                color: _selected?.key == r.key ? Colors.white : null,
              ),
            ),
            subtitle: Text(
              r.desc,
              style: TextStyle(
                fontSize: 11, 
                color: _selected?.key == r.key ? Colors.white70 : AppColors.textMuted,
              ),
            ),
            onTap: () => _selectReport(r),
            ),
          );
        },
      ),
      detailPanel: _selected == null
          ? const Center(
              child: Text(
                'Select a report',
                style: TextStyle(color: AppColors.textMuted),
              ),
            )
          : _buildDetailPanel(isMobile),
    );
  }

  /// Builds the report detail panel — stacks controls compactly using Wrap.
  Widget _buildDetailPanel(bool isMobile) {
    final padding = isMobile ? 16.0 : 24.0;
    return Padding(
      padding: EdgeInsets.all(padding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Compact Header & Filters ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Title
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        _selected!.title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),

                    if (_selected!.needsPartyType != null)
                      SizedBox(
                        width: 200,
                        child: PartySelection(
                          // label omitted for compactness
                          partyTypeFilter: _selected!.needsPartyType!,
                          initialPartyId: _selectedPartyId,
                          onChanged: (p) {
                            setState(() {
                              _selectedPartyId = p?.id;
                              _selectedProjectId = null;
                            });
                          },
                        ),
                      ),

                    if (_selected!.needsPartyType != null &&
                        _selected!.needsProject)
                      SizedBox(
                        width: 180,
                        child: ProjectSelection(
                          key: ValueKey(_selectedPartyId),
                          businessId: widget.businessId,
                          partyId: _selectedPartyId,
                          initialProjectId: _selectedProjectId,
                          onChanged: (p) =>
                              setState(() => _selectedProjectId = p?.id),
                        ),
                      ),

                    if (_selected!.needsDates)
                      Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.bgElevated,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            DropdownButton<_DatePreset>(
                              value: _preset,
                              underline: const SizedBox(),
                              iconSize: 16,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textPrimary,
                              ),
                              items: _DatePreset.values
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p,
                                      child: Text(_presetLabel(p)),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v == null) return;
                                setState(() {
                                  _preset = v;
                                  if (v != _DatePreset.custom) {
                                    final d = _presetDates(v);
                                    _startDate = d.$1;
                                    _endDate = d.$2;
                                  }
                                });
                              },
                            ),
                            const SizedBox(width: 12),
                            InkWell(
                              onTap: () => _pickDate(true),
                              child: Text(
                                _dateFmt.format(_startDate),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                '→',
                                style: TextStyle(color: AppColors.textMuted),
                              ),
                            ),
                            InkWell(
                              onTap: () => _pickDate(false),
                              child: Text(
                                _dateFmt.format(_endDate),
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),

                    SizedBox(
                      height: 40,
                      child: ElevatedButton(
                        onPressed: _runReport,
                        child: const Text('Generate'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              // Export buttons pushed to the right
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    height: 40,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.download_outlined, size: 16),
                      label: const Text('PDF'),
                      onPressed: _exportPdf,
                    ),
                  ),
                  SizedBox(
                    height: 40,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.file_download_outlined, size: 16),
                      label: const Text('CSV'),
                      onPressed: _exportCsv,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── Report output ──
          Expanded(
            child: BlocBuilder<ReportsCubit, ReportsState>(
              bloc: _cubit,
              builder: (context, state) {
                if (state is ReportsInitial) {
                  return const Center(
                    child: Text(
                      'Click Generate to run the report',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  );
                }
                if (state is ReportsLoading) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (state is ReportsError) {
                  return Center(
                    child: Text(
                      'Error: ${state.message}',
                      style: const TextStyle(color: AppColors.error),
                    ),
                  );
                }
                if (state is ReportsLoaded) {
                  return _buildReportOutput(state.reportKey, state.data);
                }
                return const SizedBox.shrink();
              },
            ),
          ),
        ],
      ),
    );
  }

  // ── Render report-specific output ──────────────────────────────────────

  Widget _buildReportOutput(String key, dynamic data) {
    return switch (key) {
      'income_statement' => _buildIncomeStatement(data as Map<String, dynamic>),
      'item_income' => _buildItemIncome(data as List),
      'cash_flow' => _buildCashFlow(data as Map<String, dynamic>),
      'expense_summary' => _buildExpenseSummary(data as List),
      'inventory_valuation' => _buildInventoryValuation(data as List),
      'stock_movements' => _buildStockMovements(data as List),
      'receivable' => _buildBalances(data as List, 'Receivable'),
      'payable' => _buildBalances(data as List, 'Payable'),
      'customer_statement' => _buildPartyStatement(
        data as List,
        isProject: false,
      ),
      'vendor_statement' => _buildPartyStatement(
        data as List,
        isProject: false,
      ),
      'customer_statement_project' => _buildPartyStatement(
        data as List,
        isProject: true,
      ),
      'vendor_statement_project' => _buildPartyStatement(
        data as List,
        isProject: true,
      ),
      'balance_sheet' => _BalanceSheetReport(data: data as Map<String, dynamic>),
      _ => const Center(child: Text('Unknown report')),
    };
  }

  Widget _buildPartyStatement(List data, {bool isProject = false}) {
    final rows = data.cast<Map<String, dynamic>>();

    // Extract project name if available for the header (only when isProject is true)
    String? projectNameHeader;
    if (isProject && rows.isNotEmpty) {
      // Find the first row that has a project_name to show in header
      for (final r in rows) {
        if (r['project_name'] != null &&
            r['project_name'].toString().isNotEmpty) {
          projectNameHeader = r['project_name'].toString();
          break;
        }
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (projectNameHeader != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 16.0),
            child: Text(
              'Project: $projectNameHeader',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
          ),
        Expanded(
          child: StyledPaginatedDataTable(
            backgroundColor: const Color(0xFFFDF8EE),
            minWidth: 800,
            wrapInCard: false,
            rowsPerPage: 20,
            empty: const Center(child: Text('No transactions found')),
            columns: [
              const DataColumn2(label: Text('Date'), size: ColumnSize.S),
              const DataColumn2(
                label: Text('Transaction #'),
                size: ColumnSize.M,
              ),
              const DataColumn2(label: Text('Description'), size: ColumnSize.L),
              if (!isProject)
                const DataColumn2(label: Text('Project'), size: ColumnSize.M),
              const DataColumn2(
                label: Text('Debit'),
                numeric: true,
                size: ColumnSize.S,
              ),
              const DataColumn2(
                label: Text('Credit'),
                numeric: true,
                size: ColumnSize.S,
              ),
              const DataColumn2(
                label: Text('Balance'),
                numeric: true,
                size: ColumnSize.S,
              ),
            ],
            source: _GenericDataSource(rows, (r) {
              final cells = [
                DataCell(Text(r['date']?.toString() ?? '')),
                DataCell(Text(r['transaction_number']?.toString() ?? '')),
                DataCell(Text(r['description']?.toString() ?? '')),
              ];
              if (!isProject) {
                cells.add(DataCell(Text(r['project_name']?.toString() ?? '')));
              }
              cells.addAll([
                DataCell(Text(_f(r['debit']))),
                DataCell(Text(_f(r['credit']))),
                DataCell(Text(_f(r['balance']))),
              ]);
              return cells;
            }),
          ),
        ),
      ],
    );
  }

  String _f(dynamic v) {
    if (v == null) return '0.00';
    final val = v is num ? v : double.tryParse(v.toString());
    if (val == null) return v.toString();
    return NumberFormat('#,##0.00').format(val);
  }

  /// §7.10.2 — Income Statement
  Widget _buildIncomeStatement(Map<String, dynamic> d) {
    final expenses = (d['operating_expenses'] as List? ?? [])
        .cast<Map<String, dynamic>>();
    return SingleChildScrollView(
      child: Container(
        padding: const EdgeInsets.all(32),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFDF8EE),
          borderRadius: BorderRadius.circular(2),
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
            _sectionTitle('Revenue'),
            _lineItem('Sale on Credit', _f(d['sale_on_credit'])),
            _lineItem('Sale on Cash', _f(d['sale_on_cash'])),
            _lineItem('Less: Sales Returns', '(${_f(d['sales_returns'])})'),
            const Divider(),
            _lineItem('Net Revenue', _f(d['net_revenue']), bold: true),
            const SizedBox(height: 16),
            _sectionTitle('Cost of Goods Sold'),
            _lineItem('Inventory COGS', _f(d['inventory_cogs'])),
            _lineItem(
              'Non-Inventory Purchases',
              _f(d['non_inventory_purchases']),
            ),
            _lineItem(
              'Less: Purchase Returns',
              '(${_f(d['purchase_returns'])})',
            ),
            const Divider(),
            _lineItem('Gross Profit', _f(d['gross_profit']), bold: true),
            const SizedBox(height: 16),
            _sectionTitle('Operating Expenses'),
            ...expenses.map(
              (e) => _lineItem(
                e['category']?.toString() ?? 'Uncategorized',
                _f(e['total']),
              ),
            ),
            const Divider(),
            _lineItem('Total Expenses', _f(d['total_expenses']), bold: true),
            const SizedBox(height: 16),
            const Divider(thickness: 2),
            _lineItem(
              'Net Operating Profit',
              _f(d['net_operating_profit']),
              bold: true,
              highlight: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      t,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.primary,
      ),
    ),
  );

  Widget _lineItem(
    String label,
    String value, {
    bool bold = false,
    bool highlight = false,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
              color: highlight ? AppColors.primary : null,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            fontSize: highlight ? 18 : 14,
            color: highlight ? AppColors.primary : null,
          ),
        ),
      ],
    ),
  );

  /// §7.10.3 — Item-wise Income
  Widget _buildItemIncome(List data) {
    final rows = data.cast<Map<String, dynamic>>();
    return StyledPaginatedDataTable(
      backgroundColor: const Color(0xFFFDF8EE),
      minWidth: 700,
      wrapInCard: false,
      rowsPerPage: 20,
      empty: const Center(child: Text('No item data for this period')),
      columns: const [
        DataColumn2(label: Text('Item'), size: ColumnSize.L),
        DataColumn2(
          label: Text('Units Sold'),
          numeric: true,
          size: ColumnSize.S,
        ),
        DataColumn2(label: Text('Revenue'), numeric: true, size: ColumnSize.M),
        DataColumn2(label: Text('COGS'), numeric: true, size: ColumnSize.M),
        DataColumn2(
          label: Text('Gross Profit'),
          numeric: true,
          size: ColumnSize.M,
        ),
        DataColumn2(label: Text('Margin %'), numeric: true, size: ColumnSize.S),
      ],
      source: _GenericDataSource(
        rows,
        (r) => [
          DataCell(Text(r['item_name']?.toString() ?? '')),
          DataCell(Text(_f(r['units_sold']))),
          DataCell(Text(_f(r['revenue']))),
          DataCell(Text(_f(r['cogs']))),
          DataCell(Text(_f(r['gross_profit']))),
          DataCell(Text('${_f(r['margin_percent'])}%')),
        ],
      ),
    );
  }

  /// §7.10.5 — Cash Flow
  Widget _buildCashFlow(Map<String, dynamic> d) {
    return SingleChildScrollView(
      child: Container(
        padding: const EdgeInsets.all(32),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFDF8EE),
          borderRadius: BorderRadius.circular(2),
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
            _sectionTitle('Cash Flow Summary'),
            _lineItem('Opening Balance', _f(d['opening_balance'])),
            _lineItem('Total Cash In', _f(d['total_cash_in'])),
            _lineItem('Total Cash Out', '(${_f(d['total_cash_out'])})'),
            const Divider(thickness: 2),
            _lineItem(
              'Closing Balance',
              _f(d['closing_balance']),
              bold: true,
              highlight: true,
            ),
          ],
        ),
      ),
    );
  }

  /// Expense Summary
  Widget _buildExpenseSummary(List data) {
    final rows = data.cast<Map<String, dynamic>>();
    return StyledPaginatedDataTable(
      backgroundColor: const Color(0xFFFDF8EE),
      minWidth: 400,
      wrapInCard: false,
      rowsPerPage: 20,
      empty: const Center(child: Text('No expenses for this period')),
      columns: const [
        DataColumn2(label: Text('Category'), size: ColumnSize.L),
        DataColumn2(
          label: Text('Total Amount'),
          numeric: true,
          size: ColumnSize.M,
        ),
      ],
      source: _GenericDataSource(
        rows,
        (r) => [
          DataCell(Text(r['category_name']?.toString() ?? 'Uncategorized')),
          DataCell(Text(_f(r['total']))),
        ],
      ),
    );
  }

  /// §7.10.6 — Inventory Valuation
  Widget _buildInventoryValuation(List data) {
    final rows = data.cast<Map<String, dynamic>>();
    final grandTotal = rows.fold<double>(
      0.0,
      (sum, r) =>
          sum + (double.tryParse(r['total_value']?.toString() ?? '0') ?? 0.0),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 16.0),
          child: Text(
            'Total Value: ${_f(grandTotal)}',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
        ),
        Expanded(
          child: StyledPaginatedDataTable(
            backgroundColor: const Color(0xFFFDF8EE),
            minWidth: 600,
            wrapInCard: false,
            rowsPerPage: 20,
            empty: const Center(child: Text('No inventory items')),
            columns: const [
              DataColumn2(label: Text('Code'), size: ColumnSize.S),
              DataColumn2(label: Text('Name'), size: ColumnSize.L),
              DataColumn2(
                label: Text('Qty'),
                numeric: true,
                size: ColumnSize.S,
              ),
              DataColumn2(
                label: Text('Avg Cost'),
                numeric: true,
                size: ColumnSize.M,
              ),
              DataColumn2(
                label: Text('Value'),
                numeric: true,
                size: ColumnSize.M,
              ),
            ],
            source: _GenericDataSource(
              rows,
              (r) => [
                DataCell(Text(r['barcode']?.toString() ?? '')),
                DataCell(Text(r['name']?.toString() ?? '')),
                DataCell(Text(_f(r['quantity']))),
                DataCell(Text(_f(r['average_cost']))),
                DataCell(Text(_f(r['total_value']))),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Stock Movements
  Widget _buildStockMovements(List data) {
    final rows = data.cast<Map<String, dynamic>>();
    return StyledPaginatedDataTable(
      backgroundColor: const Color(0xFFFDF8EE),
      minWidth: 700,
      wrapInCard: false,
      rowsPerPage: 20,
      empty: const Center(child: Text('No stock movements found')),
      columns: const [
        DataColumn2(label: Text('Date'), size: ColumnSize.S),
        DataColumn2(label: Text('Item'), size: ColumnSize.L),
        DataColumn2(label: Text('Type'), size: ColumnSize.M),
        DataColumn2(label: Text('Qty In'), numeric: true, size: ColumnSize.S),
        DataColumn2(label: Text('Qty Out'), numeric: true, size: ColumnSize.S),
        DataColumn2(
          label: Text('Unit Cost'),
          numeric: true,
          size: ColumnSize.M,
        ),
        DataColumn2(
          label: Text('Running Qty'),
          numeric: true,
          size: ColumnSize.M,
        ),
      ],
      source: _GenericDataSource(
        rows,
        (r) => [
          DataCell(Text(r['date']?.toString() ?? '')),
          DataCell(Text(r['item_name']?.toString() ?? '')),
          DataCell(Text(_formatType(r['movement_type']?.toString() ?? ''))),
          DataCell(Text(_f(r['quantity_in']))),
          DataCell(Text(_f(r['quantity_out']))),
          DataCell(Text(_f(r['unit_cost']))),
          DataCell(Text(_f(r['running_quantity']))),
        ],
      ),
    );
  }

  /// §7.10.7 — Simple Balances (Receivable or Payable)
  Widget _buildBalances(List data, String label) {
    final rows = List<Map<String, dynamic>>.from(
      data.cast<Map<String, dynamic>>(),
    );

    double sum = 0;
    for (final r in rows) {
      sum += double.tryParse(r['total']?.toString() ?? '0') ?? 0;
    }

    // Add total row at the bottom
    if (rows.isNotEmpty) {
      rows.add({'party_name': 'Total', 'total': sum, 'is_total': true});
    }

    return StyledPaginatedDataTable(
      backgroundColor: const Color(0xFFFDF8EE),
      minWidth: 400,
      wrapInCard: false,
      rowsPerPage: 20,
      empty: Center(child: Text('No $label data')),
      columns: [
        DataColumn2(
          label: Text(label == 'Receivable' ? 'Customer' : 'Vendor'),
          size: ColumnSize.L,
        ),
        const DataColumn2(
          label: Text('Total Balance'),
          numeric: true,
          size: ColumnSize.M,
        ),
      ],
      source: _GenericDataSource(rows, (r) {
        final isTotal = r['is_total'] == true;
        return [
          DataCell(
            Text(
              r['party_name']?.toString() ?? '',
              style: TextStyle(
                fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          DataCell(
            Text(
              _f(r['total']),
              style: TextStyle(
                fontWeight: isTotal ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ];
      }),
    );
  }
}

String _formatType(String type) => type
    .replaceAll('_', ' ')
    .replaceFirstMapped(RegExp(r'^[a-z]'), (m) => m.group(0)!.toUpperCase());

/// Generic data source for report tables.
class _GenericDataSource extends DataTableSource {
  _GenericDataSource(this._rows, this._cellBuilder);
  final List<Map<String, dynamic>> _rows;
  final List<DataCell> Function(Map<String, dynamic>) _cellBuilder;

  @override
  DataRow? getRow(int index) {
    if (index >= _rows.length) return null;
    return DataRow(onSelectChanged: (_) {}, cells: _cellBuilder(_rows[index]));
  }

  @override
  bool get isRowCountApproximate => false;
  @override
  int get rowCount => _rows.length;
  @override
  int get selectedRowCount => 0;
}

class _BalanceSheetReport extends StatefulWidget {
  final Map<String, dynamic> data;
  const _BalanceSheetReport({required this.data});

  @override
  State<_BalanceSheetReport> createState() => _BalanceSheetReportState();
}

class _BalanceSheetReportState extends State<_BalanceSheetReport> {
  // Overrides
  final _cashCtrl = TextEditingController();
  final _bankCtrl = TextEditingController();
  final _inventoryCtrl = TextEditingController();
  final _receivablesCtrl = TextEditingController();
  final _payablesCtrl = TextEditingController();

  bool _includeCash = true;
  bool _includeBank = true;
  bool _includeInventory = true;
  bool _includeReceivables = true;
  bool _includePayables = true;

  @override
  void initState() {
    super.initState();
    _cashCtrl.text = _valToString(widget.data['cash']);
    _bankCtrl.text = _valToString(widget.data['bank']);
    _inventoryCtrl.text = _valToString(widget.data['inventory']);
    _receivablesCtrl.text = _valToString(widget.data['receivables']);
    _payablesCtrl.text = _valToString(widget.data['payables']);
    _updateData();
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    _bankCtrl.dispose();
    _inventoryCtrl.dispose();
    _receivablesCtrl.dispose();
    _payablesCtrl.dispose();
    super.dispose();
  }

  String _valToString(dynamic v) {
    if (v == null) return '0.00';
    final val = v is num ? v : double.tryParse(v.toString());
    if (val == null) return '0.00';
    return val.toStringAsFixed(2);
  }

  double _parse(String text) {
    return double.tryParse(text) ?? 0.0;
  }

  void _updateData() {
    final c = _includeCash ? _parse(_cashCtrl.text) : 0.0;
    final b = _includeBank ? _parse(_bankCtrl.text) : 0.0;
    final i = _includeInventory ? _parse(_inventoryCtrl.text) : 0.0;
    final r = _includeReceivables ? _parse(_receivablesCtrl.text) : 0.0;
    final p = _includePayables ? _parse(_payablesCtrl.text) : 0.0;

    final assets = c + b + i + r;
    final liabilities = p;

    // Mutate the map so the export functions get the updated values
    widget.data['cash'] = c;
    widget.data['bank'] = b;
    widget.data['inventory'] = i;
    widget.data['receivables'] = r;
    widget.data['payables'] = p;
    widget.data['total_assets'] = assets;
    widget.data['total_liabilities'] = liabilities;
    widget.data['net_worth'] = assets - liabilities;

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    
    return SingleChildScrollView(
      child: Container(
        padding: const EdgeInsets.all(32),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFDF8EE),
          borderRadius: BorderRadius.circular(2),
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
            const Text(
              'Customize Values',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              children: [
                _buildField('Cash', _includeCash, (v) { _includeCash = v ?? true; _updateData(); }, _cashCtrl),
                _buildField('Bank', _includeBank, (v) { _includeBank = v ?? true; _updateData(); }, _bankCtrl),
                _buildField('Inventory', _includeInventory, (v) { _includeInventory = v ?? true; _updateData(); }, _inventoryCtrl),
                _buildField('Receivables', _includeReceivables, (v) { _includeReceivables = v ?? true; _updateData(); }, _receivablesCtrl),
                _buildField('Payables', _includePayables, (v) { _includePayables = v ?? true; _updateData(); }, _payablesCtrl),
              ],
            ),
            const SizedBox(height: 32),
            const Divider(),
            const SizedBox(height: 16),
            _sectionTitle('Assets'),
            _lineItem('Cash', _f(d['cash'])),
            _lineItem('Bank', _f(d['bank'])),
            _lineItem('Inventory', _f(d['inventory'])),
            _lineItem('Accounts Receivable', _f(d['receivables'])),
            const Divider(),
            _lineItem('Total Assets', _f(d['total_assets']), bold: true),
            const SizedBox(height: 24),
            _sectionTitle('Liabilities'),
            _lineItem('Accounts Payable', _f(d['payables'])),
            const Divider(),
            _lineItem('Total Liabilities', _f(d['total_liabilities']), bold: true),
            const SizedBox(height: 24),
            const Divider(thickness: 2),
            _lineItem(
              'Net Worth',
              _f(d['net_worth']),
              bold: true,
              highlight: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildField(String label, bool value, ValueChanged<bool?> onChanged, TextEditingController ctrl) {
    return SizedBox(
      width: 200,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Checkbox(value: value, onChanged: onChanged),
              Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
            ],
          ),
          SizedBox(
            height: 40,
            child: TextField(
              controller: ctrl,
              enabled: value,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => _updateData(),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 0),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      t,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.primary,
      ),
    ),
  );

  Widget _lineItem(String label, String value, {bool bold = false, bool highlight = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
              color: highlight ? AppColors.primary : null,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            fontSize: highlight ? 18 : 14,
            color: highlight ? AppColors.primary : null,
          ),
        ),
      ],
    ),
  );

  String _f(dynamic v) {
    if (v == null) return '0.00';
    final val = v is num ? v : double.tryParse(v.toString());
    if (val == null) return v.toString();
    return NumberFormat('#,##0.00').format(val);
  }
}
