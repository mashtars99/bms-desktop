/// App router for BMS Desktop — declarative routing via go_router.
///
/// Routes:
///   /setup          → Business setup wizard (first run)
///   /activate       → License activation screen
///   /biak           → Main BIAK workspace (MDI shell)
///
/// License guard:
///   - Expired → redirect to /activate
///   - Trial/Activated → allow access to /biak
///   - No business → redirect to /setup
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/license/license_manager.dart';
import 'features/setup/setup_screen.dart';
import 'features/license/activation_screen.dart';
import 'features/biak/biak_shell.dart';

/// Creates the [GoRouter] instance for the desktop app.
///
/// [licenseStatus] determines the initial route and redirect behaviour.
GoRouter createRouter(LicenseStatus licenseStatus) {
  // Determine initial route based on license status.
  final String initialLocation;
  if (licenseStatus == LicenseStatus.expired) {
    initialLocation = '/activate';
  } else {
    initialLocation = '/setup';
  }

  return GoRouter(
    initialLocation: initialLocation,
    debugLogDiagnostics: true,

    // ── License redirect guard ──────────────────────────────────
    redirect: (context, state) {
      final currentPath = state.matchedLocation;

      // Expired license → force activation screen.
      if (licenseStatus == LicenseStatus.expired &&
          currentPath != '/activate') {
        return '/activate';
      }

      return null;
    },

    routes: [
      // ── Setup wizard (first run / no business) ────────────────
      GoRoute(
        path: '/setup',
        name: 'setup',
        pageBuilder: (context, state) =>
            const NoTransitionPage(child: SetupScreen()),
      ),

      // ── License activation ────────────────────────────────────
      GoRoute(
        path: '/activate',
        name: 'activate',
        pageBuilder: (context, state) =>
            const NoTransitionPage(child: ActivationScreen()),
      ),

      // ── Main BIAK workspace ───────────────────────────────────
      GoRoute(
        path: '/biak',
        name: 'biak',
        builder: (context, state) => const BiakShell(),
      ),
    ],
  );
}
