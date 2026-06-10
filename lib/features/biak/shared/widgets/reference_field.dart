/// ReferenceField — text input for external reference number.
///
/// Optional, free-form.
/// Spec reference: §15.1.3.13
library;
import '../../../../core/utils/service_locator.dart';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class ReferenceField extends StatelessWidget {
  const ReferenceField({
    super.key,
    this.value,
    required this.onChanged,
    this.label = 'Reference #',
    this.hintText = 'e.g. PO-001, Cheque #123',
  });

  final String? value;
  final ValueChanged<String> onChanged;
  final String label;
  final String hintText;

  @override
  Widget build(BuildContext context) {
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
        TextFormField(
          initialValue: value,
          decoration: InputDecoration(
            hintText: hintText,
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
          onChanged: onChanged,
        ),
      ],
    );
  }
}
