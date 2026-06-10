/// Reports state — holds data for whichever report is currently selected.
library;

import 'package:equatable/equatable.dart';

/// State for the reports section.
sealed class ReportsState extends Equatable {
  const ReportsState();
  @override
  List<Object?> get props => [];
}

/// Initial — no report generated yet.
class ReportsInitial extends ReportsState {
  const ReportsInitial();
}

/// Generating report (loading).
class ReportsLoading extends ReportsState {
  const ReportsLoading();
}

/// Report generated successfully.
class ReportsLoaded extends ReportsState {
  const ReportsLoaded({required this.reportKey, required this.data});

  /// Identifies which report type this data is for.
  final String reportKey;

  /// The raw data from the API — shape depends on report type.
  final dynamic data;

  @override
  List<Object?> get props => [reportKey, data];
}

/// Error generating report.
class ReportsError extends ReportsState {
  const ReportsError(this.message);
  final String message;

  @override
  List<Object?> get props => [message];
}
