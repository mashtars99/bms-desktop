import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/models.dart';
import '../../../core/services/bank_account_service.dart';
import '../../../core/utils/service_locator.dart';
import 'bank_accounts_state.dart';

class BankAccountsCubit extends Cubit<BankAccountsState> {
  BankAccountsCubit({required this.businessId}) : super(const BankAccountsInitial());

  final String businessId;

  Future<void> load({bool forceRefresh = false}) async {
    if (state is BankAccountsLoading) return;
    if (state is BankAccountsLoaded && !forceRefresh) return;

    emit(const BankAccountsLoading());
    try {
      final result = await sl<BankAccountService>().listBankAccounts(businessId: businessId);
      emit(BankAccountsLoaded(accounts: result.$1));
    } catch (e) {
      emit(BankAccountsError(e.toString()));
    }
  }

  void addAccount(BankAccount account) {
    if (state is BankAccountsLoaded) {
      final current = (state as BankAccountsLoaded).accounts;
      emit(
        BankAccountsLoaded(
          accounts: [...current, account]
            ..sort((a, b) => a.bankName.compareTo(b.bankName)),
        ),
      );
    }
  }

  void updateAccount(BankAccount account) {
    if (state is BankAccountsLoaded) {
      final current = (state as BankAccountsLoaded).accounts.toList();
      final idx = current.indexWhere((p) => p.id == account.id);
      if (idx != -1) {
        current[idx] = account;
        emit(
          BankAccountsLoaded(
            accounts: current..sort((a, b) => a.bankName.compareTo(b.bankName)),
          ),
        );
      }
    }
  }

  void removeAccount(String id) {
    if (state is BankAccountsLoaded) {
      final current = (state as BankAccountsLoaded).accounts
          .where((p) => p.id != id)
          .toList();
      emit(BankAccountsLoaded(accounts: current));
    }
  }
}
