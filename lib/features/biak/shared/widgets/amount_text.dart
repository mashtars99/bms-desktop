/// Formatted amount text — displays currency values with colour coding.
///
/// Positive amounts → green, negative → red, zero → default muted.
/// Formats with 2 decimal places and optional currency symbol.
library;
import '../../../../core/utils/service_locator.dart';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

/// Displays a [Decimal] amount with colour-coded sign.
class AmountText extends StatelessWidget {
  const AmountText({
    super.key,
    required this.amount,
    this.currency = 'PKR',
    this.showCurrency = true,
    this.style,
    this.positiveColor,
    this.negativeColor,
  });

  final Decimal amount;
  final String currency;
  final bool showCurrency;
  final TextStyle? style;
  final Color? positiveColor;
  final Color? negativeColor;

  @override
  Widget build(BuildContext context) {
    // Determine colour based on sign.
    Color textColor;
    if (amount > Decimal.zero) {
      textColor = positiveColor ?? Colors.green.shade700;
    } else if (amount < Decimal.zero) {
      textColor = negativeColor ?? Colors.red.shade700;
    } else {
      textColor = AppColors.textMuted;
    }

    // Format with 2 decimal places.
    final formatted = amount.toStringAsFixed(2);
    final display = showCurrency ? '$currency $formatted' : formatted;

    return Text(
      display,
      style: (style ?? Theme.of(context).textTheme.bodyMedium)?.copyWith(
        color: textColor,
        fontWeight: FontWeight.w600,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
