/// Cash & Capital cubit — loads both cash book and capital data from API.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/service_locator.dart';
import '../../../core/services/cash_capital_service.dart';

import 'cash_capital_state.dart';

/// Cubit that fetches combined cash book + capital data.
class CashCapitalCubit extends Cubit<CashCapitalState> {
  CashCapitalCubit({required this.businessId})
    : super(const CashCapitalInitial());

  final String businessId;

  /// Loads both cash book summary/ledger and capital summary/ledger in parallel.
  Future<void> load() async {
    emit(const CashCapitalLoading());
    try {
      final results = await Future.wait([
        sl<CashCapitalService>().getCashBook(businessId),
        sl<CashCapitalService>().getCapital(businessId),
      ]);

      final cashData = results[0];
      final capitalData = results[1];

      final cashEntries = (cashData['items'] as List? ?? [])
          .cast<Map<String, dynamic>>();

      final capitalEntries = (capitalData['entries'] as List? ?? [])
          .cast<Map<String, dynamic>>();

      emit(
        CashCapitalLoaded(
          cashOpeningBalance: _toStr(cashData['opening_balance']),
          totalCashIn: _toStr(cashData['total_cash_in']),
          totalCashOut: _toStr(cashData['total_cash_out']),
          currentCashBalance: _toStr(cashData['current_balance']),
          totalCapitalAdditions: _toStr(capitalData['total_additions']),
          totalCapitalWithdrawals: _toStr(capitalData['total_withdrawals']),
          netEquity: _toStr(capitalData['net_equity']),
          cashEntries: cashEntries,
          capitalEntries: capitalEntries,
          hasMoreCapital: capitalData['has_next'] as bool? ?? false,
          capitalNextCursor: capitalData['next_cursor'] as String?,
        ),
      );
    } catch (e) {
      debugPrint('CashCapitalCubit error: $e');
      emit(CashCapitalError(e.toString()));
    }
  }

  /// Converts a dynamic value to a formatted string for display.
  String _toStr(dynamic val) {
    if (val == null) return '0.00';
    if (val is num) return val.toStringAsFixed(2);
    return val.toString();
  }

  /// Load next page of capital entries.
  Future<void> loadMoreCapital() async {
    final currentState = state;
    if (currentState is! CashCapitalLoaded) return;
    if (!currentState.hasMoreCapital || currentState.capitalNextCursor == null)
      return;

    try {
      final capitalData = await sl<CashCapitalService>().getCapital(businessId, cursor: currentState.capitalNextCursor);
      final newEntries = (capitalData['entries'] as List? ?? [])
          .cast<Map<String, dynamic>>();

      emit(
        currentState.copyWith(
          capitalEntries: [...currentState.capitalEntries, ...newEntries],
          hasMoreCapital: capitalData['has_next'] as bool? ?? false,
          capitalNextCursor: capitalData['next_cursor'] as String?,
        ),
      );
    } catch (e) {
      debugPrint('loadMoreCapital error: $e');
    }
  }
}
