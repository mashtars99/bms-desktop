/// Bank statement cubit — fetches paginated bank account statement from API.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/service_locator.dart';
import '../../../core/services/bank_account_service.dart';
import 'bank_statement_state.dart';

/// Cubit that manages the statement (ledger) data for a single bank account.
class BankStatementCubit extends Cubit<BankStatementState> {
  BankStatementCubit({required this.businessId})
    : super(const BankStatementInitial());

  final String businessId;
  

  /// Fetches the statement for [accountId], optionally filtered by date range.
  Future<void> loadStatement(
    String accountId, {
    String? startDate,
    String? endDate,
    bool forceRefresh = false,
  }) async {
    emit(const BankStatementLoading());
    try {
      final entries = await sl<BankAccountService>().getBankStatement(
        businessId: businessId,
        accountId: accountId,
        startDate: startDate != null ? DateTime.parse(startDate) : null,
        endDate: endDate != null ? DateTime.parse(endDate) : null,
      );
      emit(
        BankStatementLoaded(
          entries: entries,
          hasNext: false,
          nextCursor: null,
        ),
      );
    } catch (e) {
      debugPrint('BankStatementCubit error: $e');
      emit(BankStatementError(e.toString()));
    }
  }

  /// Clears the statement data (e.g. when deselecting an account).
  void clear() => emit(const BankStatementInitial());
}
