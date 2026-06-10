/// Bank statement state — holds paginated ledger entries for a bank account.
library;

import 'package:equatable/equatable.dart';

/// Represents the state of a bank account's statement data.
sealed class BankStatementState extends Equatable {
  const BankStatementState();
  @override
  List<Object?> get props => [];
}

/// Initial state — no data loaded yet.
class BankStatementInitial extends BankStatementState {
  const BankStatementInitial();
}

/// Loading state — fetching from API.
class BankStatementLoading extends BankStatementState {
  const BankStatementLoading();
}

/// Loaded state — contains the ledger entries.
class BankStatementLoaded extends BankStatementState {
  const BankStatementLoaded({
    required this.entries,
    required this.hasNext,
    this.nextCursor,
  });

  /// List of ledger rows from the API.
  final List<Map<String, dynamic>> entries;
  final bool hasNext;
  final String? nextCursor;

  @override
  List<Object?> get props => [entries, hasNext, nextCursor];
}

/// Error state.
class BankStatementError extends BankStatementState {
  const BankStatementError(this.message);
  final String message;

  @override
  List<Object?> get props => [message];
}
