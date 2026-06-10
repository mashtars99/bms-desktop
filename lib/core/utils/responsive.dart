/// Responsive breakpoint utilities for adaptive layouts.
///
/// Single source of truth for screen size classification.
/// Used throughout the app to branch layout decisions.
///
/// Breakpoints:
///   - Mobile: width < 768px
///   - Tablet: 768px <= width < 1024px
///   - Desktop: width >= 1024px
///
/// Both tablet and desktop use the "wide" (web) layout for BIAK sections.
/// Mobile uses a single-column layout with drawer navigation.
library;

import 'package:flutter/material.dart';

class Responsive {
  Responsive._(); // Prevent instantiation

  /// Mobile breakpoint threshold (below this = mobile).
  static const double mobileBreakpoint = 768;

  /// Tablet breakpoint threshold (below this = tablet, above = desktop).
  static const double desktopBreakpoint = 1024;

  /// Returns true if the screen width qualifies as mobile (<768px).
  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < mobileBreakpoint;

  /// Returns true if the screen width qualifies as tablet (768–1023px).
  static bool isTablet(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width >= mobileBreakpoint && width < desktopBreakpoint;
  }

  /// Returns true if the screen width qualifies as desktop (>=1024px).
  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= desktopBreakpoint;

  /// Returns true for tablet and desktop — both use the web-style layout.
  /// Use this as the primary check: isMobile vs isWide.
  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= mobileBreakpoint;
}
