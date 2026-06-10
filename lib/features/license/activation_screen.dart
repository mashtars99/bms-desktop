/// License activation screen — shown when the trial has expired.
///
/// Provides a clean UI for entering the license key received via
/// manual invoice. Calls [LicenseManager.activate] for one-time
/// internet activation against the backend.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/license/license_manager.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/service_locator.dart';
import '../../main.dart';

/// Full-screen license activation form.
class ActivationScreen extends StatefulWidget {
  const ActivationScreen({super.key});

  @override
  State<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  final _keyController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  Future<void> _activate() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) {
      setState(() => _error = 'Please enter your license key');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      await sl<LicenseManager>().activate(key);
      if (mounted) {
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.check_circle, color: AppColors.success),
                SizedBox(width: 8),
                Text('Activation Successful'),
              ],
            ),
            content: const Text('Thank you! Your license has been activated.\n'
                'The application will now restart.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        if (mounted) {
          BmsDesktopApp.restart(context);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceAll('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: context.canPop()
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.pop(),
              ),
            )
          : null,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(48),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Icon ────────────────────────────────────────
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: AppColors.warningBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(
                    Icons.lock_outline,
                    size: 40,
                    color: AppColors.warning,
                  ),
                ),
                const SizedBox(height: 24),

                // ── Header ──────────────────────────────────────
                Text(
                  context.canPop() ? 'Activate License' : 'Trial Expired',
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  context.canPop()
                      ? 'Enter your license key to activate BMS Desktop.\n'
                        'This will unlock perpetual offline access.'
                      : 'Your 30-day free trial has ended.\n'
                        'Enter your license key to continue using BMS Desktop.',
                  style: textTheme.bodyLarge?.copyWith(
                    color: AppColors.textMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),

                // ── License key input ───────────────────────────
                TextFormField(
                  controller: _keyController,
                  decoration: InputDecoration(
                    labelText: 'License Key',
                    hintText: 'Enter your license key',
                    prefixIcon: const Icon(Icons.vpn_key_outlined),
                    errorText: _error,
                  ),
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    letterSpacing: 1.2,
                  ),
                  onFieldSubmitted: (_) => _activate(),
                ),
                const SizedBox(height: 24),

                // ── Activate button ─────────────────────────────
                ElevatedButton(
                  onPressed: _isLoading ? null : _activate,
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Activate License'),
                ),
                const SizedBox(height: 16),

                // ── Help text ───────────────────────────────────
                Text(
                  'One-time internet connection required for activation.\n'
                  'After activation, the app works fully offline.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
