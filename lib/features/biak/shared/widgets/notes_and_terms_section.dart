/// NotesAndTermsSection — two separate textarea fields.
///
/// Notes: internal, not printed on PDF.
/// Terms: printed on PDF, pre-filled from document settings.
///
/// Spec reference: §15.1.3.8
library;
import '../../../../core/utils/service_locator.dart';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class NotesAndTermsSection extends StatelessWidget {
  const NotesAndTermsSection({
    super.key,
    this.notes,
    this.terms,
    this.onNotesChanged,
    this.onTermsChanged,
    this.showTerms = true,
  });

  /// Internal notes (not on PDF).
  final String? notes;

  /// Terms & conditions (printed on PDF).
  final String? terms;
  final ValueChanged<String>? onNotesChanged;
  final ValueChanged<String>? onTermsChanged;

  /// Whether to show the Terms field (some forms don't need it).
  final bool showTerms;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.bgElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Notes
          const Text(
            'Notes',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Internal only — not printed on documents',
            style: TextStyle(fontSize: 10, color: AppColors.textMuted),
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: notes,
            maxLines: 3,
            decoration: InputDecoration(
              hintText: 'Add notes...',
              filled: true,
              fillColor: AppColors.bgElevated,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.all(12),
            ),
            onChanged: onNotesChanged,
          ),

          // Terms
          if (showTerms) ...[
            const SizedBox(height: 20),
            const Text(
              'Terms & Conditions',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Printed on document PDF',
              style: TextStyle(fontSize: 10, color: AppColors.textMuted),
            ),
            const SizedBox(height: 8),
            TextFormField(
              initialValue: terms,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Add terms...',
                filled: true,
                fillColor: AppColors.bgElevated,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
              onChanged: onTermsChanged,
            ),
          ],
        ],
      ),
    );
  }
}
