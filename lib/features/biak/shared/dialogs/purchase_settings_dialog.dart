/// PurchaseSettingsDialog — modal for configuring purchase transaction preferences.
///
/// Provides toggle for:
/// - Serial/Lot number column visibility on purchase line items
///
/// Returns the updated [PurchaseSettings] on save, or null on cancel.
/// Pattern mirrors [DiscountSettingsDialog] for consistency.
library;
import '../../../../core/utils/service_locator.dart';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../models/purchase_settings.dart';

class PurchaseSettingsDialog extends StatefulWidget {
  const PurchaseSettingsDialog({super.key, required this.settings});

  /// Current settings to pre-fill the dialog.
  final PurchaseSettings settings;

  /// Show the dialog and return updated settings (or null if cancelled).
  static Future<PurchaseSettings?> show(
    BuildContext context,
    PurchaseSettings currentSettings,
  ) {
    return showDialog<PurchaseSettings>(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          PurchaseSettingsDialog(settings: currentSettings.copy()),
    );
  }

  @override
  State<PurchaseSettingsDialog> createState() => _PurchaseSettingsDialogState();
}

class _PurchaseSettingsDialogState extends State<PurchaseSettingsDialog> {
  late bool _serialEnabled;

  @override
  void initState() {
    super.initState();
    _serialEnabled = widget.settings.serialNumberEnabled;
  }

  void _save() {
    final updated = PurchaseSettings(serialNumberEnabled: _serialEnabled);
    Navigator.pop(context, updated);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        width: 420,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Title ──────────────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Purchase Settings',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Serial / Lot Number Section ─────────────────────────
            Text(
              'Serial / Lot Number',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Enable serial number',
                style: TextStyle(fontSize: 14),
              ),
              subtitle: const Text(
                'Show a serial/lot number column on purchase line items '
                'for Specific Identification inventory items',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              value: _serialEnabled,
              onChanged: (v) => setState(() => _serialEnabled = v),
            ),
            const SizedBox(height: 24),

            // ── Actions ────────────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(onPressed: _save, child: const Text('Apply')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
