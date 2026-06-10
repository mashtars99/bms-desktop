/// Bank accounts Cubit state — immutable states for the bank accounts list.
library;

import 'package:equatable/equatable.dart';

import '../../../core/models/models.dart';

sealed class BankAccountsState extends Equatable {
  const BankAccountsState();
  @override
  List<Object?> get props => [];
}

class BankAccountsInitial extends BankAccountsState {
  const BankAccountsInitial();
}

class BankAccountsLoading extends BankAccountsState {
  const BankAccountsLoading();
}

class BankAccountsLoaded extends BankAccountsState {
  const BankAccountsLoaded({
    required this.accounts,
    this.selected,
    this.isStale = false,
  });

  final List<BankAccount> accounts;
  final BankAccount? selected;
  final bool isStale;

  BankAccountsLoaded copyWith({
    List<BankAccount>? accounts,
    BankAccount? Function()? selected,
    bool? isStale,
  }) {
    return BankAccountsLoaded(
      accounts: accounts ?? this.accounts,
      selected: selected != null ? selected() : this.selected,
      isStale: isStale ?? this.isStale,
    );
  }

  @override
  List<Object?> get props => [accounts, selected, isStale];
}

class BankAccountsError extends BankAccountsState {
  const BankAccountsError(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}
