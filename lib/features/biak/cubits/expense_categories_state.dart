/// Expense categories Cubit state.
library;

import 'package:equatable/equatable.dart';

import '../../../core/models/models.dart';

sealed class ExpenseCategoriesState extends Equatable {
  const ExpenseCategoriesState();
  @override
  List<Object?> get props => [];
}

class ExpenseCategoriesInitial extends ExpenseCategoriesState {
  const ExpenseCategoriesInitial();
}

class ExpenseCategoriesLoading extends ExpenseCategoriesState {
  const ExpenseCategoriesLoading();
}

class ExpenseCategoriesLoaded extends ExpenseCategoriesState {
  const ExpenseCategoriesLoaded({
    required this.categories,
    this.selected,
    this.isStale = false,
  });

  final List<ExpenseCategory> categories;
  final ExpenseCategory? selected;
  final bool isStale;

  ExpenseCategoriesLoaded copyWith({
    List<ExpenseCategory>? categories,
    ExpenseCategory? Function()? selected,
    bool? isStale,
  }) {
    return ExpenseCategoriesLoaded(
      categories: categories ?? this.categories,
      selected: selected != null ? selected() : this.selected,
      isStale: isStale ?? this.isStale,
    );
  }

  @override
  List<Object?> get props => [categories, selected, isStale];
}

class ExpenseCategoriesError extends ExpenseCategoriesState {
  const ExpenseCategoriesError(this.message);
  final String message;
  @override
  List<Object?> get props => [message];
}
