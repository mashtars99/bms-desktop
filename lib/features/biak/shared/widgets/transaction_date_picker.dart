/// TransactionDatePicker — date field defaulting to today.
///
/// Rejects future dates per spec. Used by every transaction type.
/// Spec reference: §15.1.3.2
library;
import '../../../../core/utils/service_locator.dart';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';

class TransactionDatePicker extends StatelessWidget {
  const TransactionDatePicker({
    super.key,
    required this.selectedDate,
    required this.onDateChanged,
    this.label = 'Date',
    this.allowFuture = false,
  });

  /// Currently selected date.
  final DateTime selectedDate;

  /// Callback when user picks a new date.
  final ValueChanged<DateTime> onDateChanged;

  /// Label displayed above the field.
  final String label;

  /// Whether to allow future dates (defaults to false per spec).
  final bool allowFuture;

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      // Allow dates from 10 years ago to today (or future if enabled).
      firstDate: DateTime(now.year - 10),
      lastDate: allowFuture ? DateTime(now.year + 5) : now,
    );
    if (picked != null) {
      onDateChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final formatted = DateFormat('yyyy-MM-dd').format(selectedDate);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: () => _pickDate(context),
          borderRadius: BorderRadius.circular(8),
          child: InputDecorator(
            decoration: InputDecoration(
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
              suffixIcon: const Icon(Icons.calendar_today, size: 16),
              isDense: true,
            ),
            child: Text(formatted),
          ),
        ),
      ],
    );
  }
}
