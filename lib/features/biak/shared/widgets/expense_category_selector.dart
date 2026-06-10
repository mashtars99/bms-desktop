/// ExpenseCategorySelector — searchable dropdown of expense categories.
///
/// "＋ New Category" inline action at bottom.
/// Spec reference: §15.1.3.9
library;
import '../../../../core/utils/service_locator.dart';

import 'package:flutter/material.dart';

import '../../../../core/models/models.dart';
import '../../../../core/theme/app_colors.dart';

import '../dialogs/expense_category_form_dialog.dart';

class ExpenseCategorySelector extends StatelessWidget {
  const ExpenseCategorySelector({
    super.key,
    required this.businessId,
    required this.categories,
    required this.selectedCategoryId,
    required this.onChanged,
    this.onCategoryCreated,
    this.isRequired = false,
  });

  final String businessId;
  final List<ExpenseCategory> categories;
  final String? selectedCategoryId;
  final ValueChanged<String?> onChanged;
  final void Function(ExpenseCategory)? onCategoryCreated;
  final bool isRequired;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Expense Category',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: selectedCategoryId,
          decoration: InputDecoration(
            hintText: 'Select category...',
            filled: true,
            fillColor: AppColors.bgElevated,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
          ),
          items: [
            ...categories.map(
              (c) => DropdownMenuItem<String>(value: c.id, child: Text(c.name)),
            ),
            const DropdownMenuItem<String>(
              value: '__new__',
              child: Row(
                children: [
                  Icon(
                    Icons.add_circle_outline,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'New Category',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
          onChanged: (val) async {
            if (val == '__new__') {
              final newCat = await ExpenseCategoryFormDialog.show(
                context,
                businessId,
              );
              if (newCat != null) {
                onCategoryCreated?.call(newCat);
                onChanged(newCat.id);
              } else {
                onChanged(selectedCategoryId);
              }
              return;
            }
            onChanged(val);
          },
          validator: isRequired
              ? (val) => val == null ? 'Category is required' : null
              : null,
        ),
      ],
    );
  }
}
