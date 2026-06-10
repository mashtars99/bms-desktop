/// Cash & Capital state — combined cash book + capital summary and ledger.
library;

import 'package:equatable/equatable.dart';

/// State for the merged Cash & Capital section.
sealed class CashCapitalState extends Equatable {
  const CashCapitalState();
  @override
  List<Object?> get props => [];
}

/// Initial state.
class CashCapitalInitial extends CashCapitalState {
  const CashCapitalInitial();
}

/// Loading state.
class CashCapitalLoading extends CashCapitalState {
  const CashCapitalLoading();
}

/// Loaded state with both cash book and capital data.
class CashCapitalLoaded extends CashCapitalState {
  const CashCapitalLoaded({
    required this.cashOpeningBalance,
    required this.totalCashIn,
    required this.totalCashOut,
    required this.currentCashBalance,
    required this.totalCapitalAdditions,
    required this.totalCapitalWithdrawals,
    required this.netEquity,
    required this.cashEntries,
    required this.capitalEntries,
    required this.hasMoreCapital,
    this.capitalNextCursor,
  });

  // Cash Book summary
  final String cashOpeningBalance;
  final String totalCashIn;
  final String totalCashOut;
  final String currentCashBalance;

  // Capital summary
  final String totalCapitalAdditions;
  final String totalCapitalWithdrawals;
  final String netEquity;

  // Ledger entries
  final List<Map<String, dynamic>> cashEntries;
  final List<Map<String, dynamic>> capitalEntries;

  final bool hasMoreCapital;
  final String? capitalNextCursor;

  CashCapitalLoaded copyWith({
    String? cashOpeningBalance,
    String? totalCashIn,
    String? totalCashOut,
    String? currentCashBalance,
    String? totalCapitalAdditions,
    String? totalCapitalWithdrawals,
    String? netEquity,
    List<Map<String, dynamic>>? cashEntries,
    List<Map<String, dynamic>>? capitalEntries,
    bool? hasMoreCapital,
    String? capitalNextCursor,
  }) {
    return CashCapitalLoaded(
      cashOpeningBalance: cashOpeningBalance ?? this.cashOpeningBalance,
      totalCashIn: totalCashIn ?? this.totalCashIn,
      totalCashOut: totalCashOut ?? this.totalCashOut,
      currentCashBalance: currentCashBalance ?? this.currentCashBalance,
      totalCapitalAdditions:
          totalCapitalAdditions ?? this.totalCapitalAdditions,
      totalCapitalWithdrawals:
          totalCapitalWithdrawals ?? this.totalCapitalWithdrawals,
      netEquity: netEquity ?? this.netEquity,
      cashEntries: cashEntries ?? this.cashEntries,
      capitalEntries: capitalEntries ?? this.capitalEntries,
      hasMoreCapital: hasMoreCapital ?? this.hasMoreCapital,
      capitalNextCursor: capitalNextCursor ?? this.capitalNextCursor,
    );
  }

  @override
  List<Object?> get props => [
    currentCashBalance,
    netEquity,
    cashEntries,
    capitalEntries,
    hasMoreCapital,
    capitalNextCursor,
  ];
}

/// Error state.
class CashCapitalError extends CashCapitalState {
  const CashCapitalError(this.message);
  final String message;

  @override
  List<Object?> get props => [message];
}
