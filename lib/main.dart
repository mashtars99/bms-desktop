/// BMS Desktop — entry point.
///
/// Initialises the encrypted database, checks the license status,
/// sets up the service locator, and boots the app.
///
/// Boot flow:
///   1. Initialize FFI + window manager.
///   2. Open encrypted SQLite database.
///   3. Check license (trial / expired / activated).
///   4. Register services via GetIt.
///   5. Launch app with GoRouter.
library;

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';
import 'package:toastification/toastification.dart';

import 'core/database/database.dart';
import 'core/license/license_manager.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/service_locator.dart';
import 'app_router.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Window configuration (desktop-optimised) ──────────────────
  await windowManager.ensureInitialized();

  const windowOptions = WindowOptions(
    // size: Size(1280, 800),
    // minimumSize: Size(960, 640),
    center: true,
    title: 'BMS Desktop',
    titleBarStyle: TitleBarStyle.normal,
  );

  await windowManager.waitUntilReadyToShow(windowOptions, () async {
    await windowManager.show();
    await windowManager.maximize();
    await windowManager.focus();
  });

  // ── Database initialization ───────────────────────────────────
  // The encryption key is derived from a machine-specific seed.
  // For initial development, we use a fixed key.
  // TODO: not in spec — confirm with user (key derivation strategy).
  final db = DesktopDatabase();
  await db.initialize('bms_desktop_encryption_key_v1');

  // ── License check ─────────────────────────────────────────────
  final licenseManager = LicenseManager(db);
  final licenseStatus = await licenseManager.checkStatus();

  // If this is the first launch, start the trial.
  if (licenseStatus == LicenseStatus.uninitialized) {
    await licenseManager.startTrial();
  }

  // ── Service registration ──────────────────────────────────────
  setupServiceLocator(db);

  // ── Launch app ────────────────────────────────────────────────
  runApp(BmsDesktopApp(initialLicenseStatus: licenseStatus));
}

/// Root widget for the BMS Desktop application.
///
/// Receives the initial [LicenseStatus] to determine whether to show
/// the main BIAK workspace, the trial banner, or the activation screen.
class BmsDesktopApp extends StatefulWidget {
  const BmsDesktopApp({super.key, required this.initialLicenseStatus});

  final LicenseStatus initialLicenseStatus;

  /// Soft-restarts the entire application by swapping the root key.
  static void restart(BuildContext context) {
    context.findAncestorStateOfType<_BmsDesktopAppState>()?.restart();
  }

  @override
  State<BmsDesktopApp> createState() => _BmsDesktopAppState();
}

class _BmsDesktopAppState extends State<BmsDesktopApp> {
  Key _key = UniqueKey();
  late LicenseStatus _licenseStatus = widget.initialLicenseStatus;

  void restart() async {
    // Re-check the license status so the new router knows we are activated.
    final status = await sl<LicenseManager>().checkStatus();
    setState(() {
      _licenseStatus = status;
      _key = UniqueKey();
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = createRouter(_licenseStatus);

    return KeyedSubtree(
      key: _key,
      child: ToastificationWrapper(
        child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          title: 'BMS Desktop',
          theme: AppTheme.light,
          routerConfig: router,
        ),
      ),
    );
  }
}
