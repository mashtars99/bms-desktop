/// TotalsPanel — displays subtotal, discount, tax, and grand total.
///
/// Discount: toggle between flat amount and percentage.
/// Tax: auto-calculated from line-level taxes (read-only).
/// Grand Total prominently displayed.
///
/// Spec reference: §15.1.3.7
library;
import '../../../../core/utils/service_locator.dart';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/decimal_helpers.dart';

class TotalsPanel extends StatelessWidget {
  const TotalsPanel({
    super.key,
    required this.subtotal,
    required this.discountAmount,
    required this.taxAmount,
    required this.grandTotal,
    this.onDiscountChanged,
    this.discountIsPercent = false,
    this.onDiscountModeChanged,
    this.currency = 'PKR',
    this.showDiscount = true,
  });

  /// Sum of all line totals before document-level discount.
  final Decimal subtotal;

  /// Document-level discount amount.
  final Decimal discountAmount;

  /// Sum of all line-level tax amounts (read-only).
  final Decimal taxAmount;

  /// Grand total: subtotal - discountAmount + taxAmount.
  final Decimal grandTotal;

  /// Callback when document-level discount value changes.
  final ValueChanged<Decimal>? onDiscountChanged;

  /// Whether discount is entered as a percentage.
  final bool discountIsPercent;

  /// Toggle discount between flat and percentage mode.
  final ValueChanged<bool>? onDiscountModeChanged;

  /// Currency label for display.
  final String currency;

  /// Whether to show the document-level discount row.
  final bool showDiscount;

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
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Subtotal
          _TotalRow(
            label: 'Subtotal',
            value: formatDecimal(subtotal),
            isBold: false,
          ),
          const SizedBox(height: 8),

          // Document-level discount (editable, conditionally visible)
          if (showDiscount)
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                const Text(
                  'Discount',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                ),
                const SizedBox(width: 8),
                // Flat / Percentage toggle
                if (onDiscountModeChanged != null)
                  SizedBox(
                    height: 28,
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment<bool>(
                          value: false,
                          label: Text('Flat', style: TextStyle(fontSize: 10)),
                        ),
                        ButtonSegment<bool>(
                          value: true,
                          label: Text('%', style: TextStyle(fontSize: 10)),
                        ),
                      ],
                      selected: {discountIsPercent},
                      onSelectionChanged: (set) =>
                          onDiscountModeChanged!(set.first),
                      style: SegmentedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 120,
                  child: TextFormField(
                    initialValue: formatDecimal(discountAmount),
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.right,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                      suffixText: discountIsPercent ? '%' : currency,
                    ),
                    onChanged: (v) {
                      final val = Decimal.tryParse(v) ?? Decimal.zero;
                      onDiscountChanged?.call(val);
                    },
                  ),
                ),
              ],
            ),
          if (showDiscount) const SizedBox(height: 8),

          // TODO: Tax disabled — uncomment when tax feature is implemented.
          // _TotalRow(
          //   label: 'Tax',
          //   value: formatDecimal(taxAmount),
          //   isBold: false,
          // ),
          const Divider(height: 24),

          // Grand Total
          _TotalRow(
            label: 'Grand Total',
            value: '$currency ${formatDecimal(grandTotal)}',
            isBold: true,
            isLarge: true,
          ),
        ],
      ),
    );
  }
}

/// Helper row for totals display.
class _TotalRow extends StatelessWidget {
  const _TotalRow({
    required this.label,
    required this.value,
    this.isBold = false,
    this.isLarge = false,
  });

  final String label;
  final String value;
  final bool isBold;
  final bool isLarge;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text(
          label,
          style: TextStyle(
            color: isBold ? AppColors.textPrimary : AppColors.textMuted,
            fontSize: isLarge ? 16 : 13,
            fontWeight: isBold ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        const SizedBox(width: 24),
        SizedBox(
          width: 140,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: isLarge ? 22 : 14,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }
}
