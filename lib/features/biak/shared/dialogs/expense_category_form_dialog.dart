import '../../../../core/utils/service_locator.dart';
import 'package:bms_desktop/core/services/expense_category_service.dart';

import '../widgets/field.dart';
import 'package:flutter/material.dart';

import '../../../../core/models/models.dart';

import '../widgets/toast.dart';
import '../../../../core/utils/error_formatter.dart';

class ExpenseCategoryFormDialog extends StatefulWidget {
  const ExpenseCategoryFormDialog({
    super.key,
    required this.businessId,
    this.existingCategory,
  });

  final String businessId;
  final ExpenseCategory? existingCategory;

  static Future<ExpenseCategory?> show(
    BuildContext context,
    String businessId, {
    ExpenseCategory? existingCategory,
  }) {
    return showDialog<ExpenseCategory>(
      context: context,
      barrierDismissible: false,
      builder: (context) => ExpenseCategoryFormDialog(
        businessId: businessId,
        existingCategory: existingCategory,
      ),
    );
  }

  @override
  State<ExpenseCategoryFormDialog> createState() =>
      _ExpenseCategoryFormDialogState();
}

class _ExpenseCategoryFormDialogState extends State<ExpenseCategoryFormDialog> {
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;

  late String _name;
  String? _description;

  @override
  void initState() {
    super.initState();
    if (widget.existingCategory != null) {
      _name = widget.existingCategory!.name;
      _description = widget.existingCategory!.description;
    } else {
      _name = '';
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    setState(() => _isSaving = true);
    try {
      final payload = {
        'name': _name,
        if (_description != null && _description!.isNotEmpty)
          'description': _description,
      };

      ExpenseCategory savedCategory;
      if (widget.existingCategory != null) {
        // Update existing category via repository
        savedCategory = (await sl<ExpenseCategoryService>()
            .updateExpenseCategory(
              businessId: widget.businessId,
              categoryId: widget.existingCategory!.id,
              name: _name,
              description: _description?.isNotEmpty == true ? _description : null,
            ))!;
        if (mounted) {
          AppToast.showSuccess(context, 'Category updated successfully');
        }
      } else {
        // Create new category via repository
        savedCategory = await sl<ExpenseCategoryService>()
            .createExpenseCategory(
              businessId: widget.businessId,
              name: _name,
              description: _description?.isNotEmpty == true ? _description : null,
            );
        if (mounted) {
          AppToast.showSuccess(context, 'Category created successfully');
        }
      }

      

      if (mounted) Navigator.pop(context, savedCategory);
    } catch (e) {
      if (mounted)
        AppToast.showError(
          context,
          ErrorFormatter.format(e, 'Failed to save category'),
        );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existingCategory != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        width: 400,
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isEdit ? 'Edit Category' : 'New Category',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Field(
                value: _name,
                label: 'Category Name *',
                placeholder: "name",
                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                onSaved: (v) => _name = v!.trim(),
              ),
              const SizedBox(height: 16),
              Field(
                value: _description,
                label: 'Description',
                placeholder: "description",
                maxLines: 2,
                onSaved: (v) => _description = v?.trim(),
              ),
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: _isSaving ? null : _save,
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
