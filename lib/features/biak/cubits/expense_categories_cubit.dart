import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/models/models.dart';
import '../../../core/services/expense_category_service.dart';
import '../../../core/utils/service_locator.dart';
import 'expense_categories_state.dart';

class ExpenseCategoriesCubit extends Cubit<ExpenseCategoriesState> {
  ExpenseCategoriesCubit({required this.businessId}) : super(const ExpenseCategoriesInitial());

  final String businessId;

  Future<void> load({bool forceRefresh = false}) async {
    if (state is ExpenseCategoriesLoading) return;
    if (state is ExpenseCategoriesLoaded && !forceRefresh) return;

    emit(const ExpenseCategoriesLoading());
    try {
      final result = await sl<ExpenseCategoryService>().listExpenseCategories(businessId: businessId);
      emit(ExpenseCategoriesLoaded(categories: result.$1));
    } catch (e) {
      emit(ExpenseCategoriesError(e.toString()));
    }
  }

  void addCategory(ExpenseCategory category) {
    if (state is ExpenseCategoriesLoaded) {
      final current = (state as ExpenseCategoriesLoaded).categories;
      emit(
        ExpenseCategoriesLoaded(
          categories: [...current, category]
            ..sort((a, b) => a.name.compareTo(b.name)),
        ),
      );
    }
  }

  void updateCategory(ExpenseCategory category) {
    if (state is ExpenseCategoriesLoaded) {
      final current = (state as ExpenseCategoriesLoaded).categories.toList();
      final idx = current.indexWhere((p) => p.id == category.id);
      if (idx != -1) {
        current[idx] = category;
        emit(
          ExpenseCategoriesLoaded(
            categories: current..sort((a, b) => a.name.compareTo(b.name)),
          ),
        );
      }
    }
  }

  void removeCategory(String id) {
    if (state is ExpenseCategoriesLoaded) {
      final current = (state as ExpenseCategoriesLoaded).categories
          .where((p) => p.id != id)
          .toList();
      emit(ExpenseCategoriesLoaded(categories: current));
    }
  }
}
