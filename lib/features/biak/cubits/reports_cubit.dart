/// Reports cubit — fetches report data from the backend API.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/service_locator.dart';
import '../../../core/services/report_service.dart';
import '../../../core/services/party_service.dart';
import 'reports_state.dart';

/// Cubit that generates reports by calling the appropriate API endpoint.
class ReportsCubit extends Cubit<ReportsState> {
  ReportsCubit({required this.businessId}) : super(const ReportsInitial());

  final String businessId;
  

  /// Generates a report identified by [reportKey] with the given date range.
  /// Not all reports require a date range (e.g., inventory valuation, aging).
  Future<void> generate(
    String reportKey, {
    String? startDate,
    String? endDate,
    String? partyId,
    String? projectId,
  }) async {
    emit(const ReportsLoading());
    try {
      dynamic data;
      switch (reportKey) {
        case 'income_statement':
          data = await sl<ReportService>().getIncomeStatement(
            businessId,
            startDate!,
            endDate!,
          );
          print("data: $data");
          break;
        case 'item_income':
          data = await sl<ReportService>().getItemIncome(businessId, startDate!, endDate!);
          break;
        case 'cash_flow':
          data = await sl<ReportService>().getCashFlow(businessId, startDate!, endDate!);
          break;
        case 'expense_summary':
          data = await sl<ReportService>().getExpenseSummary(
            businessId,
            startDate!,
            endDate!,
          );
          break;
        case 'inventory_valuation':
          data = await sl<ReportService>().getInventoryValuation(businessId);
          break;
        case 'stock_movements':
          final raw = await sl<ReportService>().getStockMovements(
            businessId,
            startDate: startDate,
            endDate: endDate,
          );
          data = (raw['items'] as List? ?? []).cast<Map<String, dynamic>>();
          break;
        case 'receivable':
          data = await sl<ReportService>().getReceivable(businessId);
          break;
        case 'payable':
          data = await sl<ReportService>().getPayable(businessId);
          break;
        case 'balance_sheet':
          data = await sl<ReportService>().getBalanceSheet(businessId);
          break;
        case 'customer_statement':
        case 'vendor_statement':
        case 'customer_statement_project':
        case 'vendor_statement_project':
          if (partyId == null) throw Exception('Please select a party.');
          final items = await sl<PartyService>().getStatement(
            businessId: businessId,
            partyId: partyId,
            startDate: startDate != null ? DateTime.parse(startDate) : null,
            endDate: endDate != null ? DateTime.parse(endDate) : null,
          );

          // Reverse items so oldest is first for reports
          final reversedItems = items.reversed.toList();

          // Prepend opening/forward balance row
          final openingBalance = '0'; // mock
          reversedItems.insert(0, {
            'date': startDate ?? '',
            'transaction_number': '',
            'description': 'Opening/Forward Balance',
            'project_name': '',
            'debit': 0,
            'credit': 0,
            'balance': openingBalance,
          });

          data = reversedItems;
          break;
        default:
          throw Exception('Unknown report: $reportKey');
      }
      emit(ReportsLoaded(reportKey: reportKey, data: data));
    } catch (e) {
      debugPrint('ReportsCubit error: $e');
      emit(ReportsError(e.toString()));
    }
  }

  /// Clears the current report.
  void clear() => emit(const ReportsInitial());
}
