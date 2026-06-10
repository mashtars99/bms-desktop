/// Responsive form layout helpers.
///
/// Provides [responsiveFieldRow] which lays out form fields in a Row on
/// desktop/tablet and stacks them in a Column on mobile.
///
/// Used by all transaction forms to ensure fields adapt to screen width.
library;

import 'package:flutter/material.dart';
import 'responsive.dart';

/// Lays out [children] horizontally with spacing on desktop, vertically on mobile.
///
/// On desktop: wraps children in a Row with Expanded(flex) wrappers.
/// On mobile: stacks children vertically with SizedBox(height: 12) between them.
///
/// Example:
/// ```dart
/// responsiveFieldRow(
///   context: context,
///   children: [
///     PartySelection(...),
///     ProjectSelection(...),
///   ],
///   flexes: [3, 2], // desktop flex ratios
/// )
/// ```
Widget responsiveFieldRow({
  required BuildContext context,
  required List<Widget> children,
  List<int>? flexes,
  double spacing = 16,
  double mobileSpacing = 12,
}) {
  final isMobile = Responsive.isMobile(context);

  if (isMobile) {
    // Stack fields vertically on mobile
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < children.length; i++) ...[
          if (i > 0) SizedBox(height: mobileSpacing),
          children[i],
        ],
      ],
    );
  }

  // Lay out fields in a Row on desktop with flex wrappers
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (int i = 0; i < children.length; i++) ...[
        if (i > 0) SizedBox(width: spacing),
        Expanded(
          flex: (flexes != null && i < flexes.length) ? flexes[i] : 1,
          child: children[i],
        ),
      ],
    ],
  );
}

/// Responsive footer layout — Row on desktop, Column on mobile.
///
/// On desktop: notes on left (flex: 3), totals on right (flex: 2).
/// On mobile: totals on top, then notes below.
Widget responsiveFooter({
  required BuildContext context,
  required Widget notesSection,
  required Widget totalsSection,
}) {
  final isMobile = Responsive.isMobile(context);

  if (isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [totalsSection, const SizedBox(height: 16), notesSection],
    );
  }

  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(flex: 3, child: notesSection),
      const SizedBox(width: 24),
      Expanded(flex: 2, child: totalsSection),
    ],
  );
}
