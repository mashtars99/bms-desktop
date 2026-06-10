/// AmountField — validated decimal input for monetary values.
///
/// Non-negative, 2-decimal precision. Uses Decimal internally.
/// Spec reference: §15.1.3.11
library;
import '../../../../core/utils/service_locator.dart';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/decimal_helpers.dart';

class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Amount',
    this.currency = 'PKR',
    this.isRequired = false,
    this.allowNegative = false,
  });

  final Decimal value;
  final ValueChanged<Decimal> onChanged;
  final String label;
  final String currency;
  final bool isRequired;

  /// When true, allows negative values (used for opening balances).
  final bool allowNegative;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        const SizedBox(height: 8),
        TextFormField(
          initialValue: value == Decimal.zero ? '' : formatDecimal(value),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            // Allow digits, one decimal point, up to 2 decimal places.
            // Optionally allow a leading minus sign for negative values.
            FilteringTextInputFormatter.allow(
              RegExp(allowNegative ? r'^-?\d*\.?\d{0,2}' : r'^\d*\.?\d{0,2}'),
            ),
          ],
          decoration: InputDecoration(
            hintText: '0.00',
            // prefixText: '$currency  ',
            // prefixStyle: TextStyle(color: AppColors.agave),
            filled: true,
            fillColor: AppColors.bgElevated,
            isDense: true,
            contentPadding: const EdgeInsets.all(12),
            border: const OutlineInputBorder(
              borderSide: BorderSide(color: Colors.grey),
            ),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Color(0xFFE3E5E8), width: 2),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: Theme.of(context).primaryColor,
                width: 2,
              ),
            ),
          ),

          onChanged: (v) {
            final parsed = Decimal.tryParse(v) ?? Decimal.zero;
            // Reject negative values unless explicitly allowed
            if (!allowNegative && parsed < Decimal.zero) return;
            onChanged(parsed);
          },
          validator: isRequired
              ? (v) {
                  if (v == null || v.isEmpty) return '$label is required';
                  final parsed = Decimal.tryParse(v);
                  if (parsed == null) return 'Invalid number';
                  if (!allowNegative && parsed <= Decimal.zero)
                    return '$label must be greater than 0';
                  if (allowNegative && parsed == Decimal.zero)
                    return '$label must not be zero';
                  return null;
                }
              : null,
        ),
      ],
    );
  }
}
