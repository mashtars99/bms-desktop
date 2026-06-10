/// DiscountSettingsDialog — modal for configuring discount preferences.
///
/// Provides toggles for:
/// - Per-line discount: on/off + percentage/amount mode
/// - Per-document discount: on/off + percentage/amount mode
///
/// Returns the updated [DiscountSettings] on save, or null on cancel.
library;
import '../../../../core/utils/service_locator.dart';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../models/discount_settings.dart';

class DiscountSettingsDialog extends StatefulWidget {
  const DiscountSettingsDialog({super.key, required this.settings});

  /// Current settings to pre-fill the dialog.
  final DiscountSettings settings;

  /// Show the dialog and return updated settings (or null if cancelled).
  static Future<DiscountSettings?> show(
    BuildContext context,
    DiscountSettings currentSettings,
  ) {
    return showDialog<DiscountSettings>(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          DiscountSettingsDialog(settings: currentSettings.copy()),
    );
  }

  @override
  State<DiscountSettingsDialog> createState() => _DiscountSettingsDialogState();
}

class _DiscountSettingsDialogState extends State<DiscountSettingsDialog> {
  late bool _lineEnabled;
  late bool _lineIsPercent;
  late bool _docEnabled;
  late bool _docIsPercent;

  @override
  void initState() {
    super.initState();
    _lineEnabled = widget.settings.lineDiscountEnabled;
    _lineIsPercent = widget.settings.lineDiscountIsPercent;
    _docEnabled = widget.settings.docDiscountEnabled;
    _docIsPercent = widget.settings.docDiscountIsPercent;
  }

  void _save() {
    final updated = DiscountSettings(
      lineDiscountEnabled: _lineEnabled,
      lineDiscountIsPercent: _lineIsPercent,
      docDiscountEnabled: _docEnabled,
      docDiscountIsPercent: _docIsPercent,
    );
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
                  'Discount Settings',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Per-Line Discount Section ───────────────────────────
            _SectionHeader(label: 'Per-Line Discount'),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Enable per-line discount',
                style: TextStyle(fontSize: 14),
              ),
              subtitle: const Text(
                'Show a discount column on each line item',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              value: _lineEnabled,
              onChanged: (v) => setState(() => _lineEnabled = v),
            ),
            const SizedBox(height: 4),
            // Mode selector — disabled when line discount is off
            _ModeSelector(
              label: 'Line discount mode',
              isPercent: _lineIsPercent,
              enabled: _lineEnabled,
              onChanged: (v) => setState(() => _lineIsPercent = v),
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 12),

            // ── Per-Document Discount Section ──────────────────────
            _SectionHeader(label: 'Document Discount'),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Enable document discount',
                style: TextStyle(fontSize: 14),
              ),
              subtitle: const Text(
                'Show a discount row in the totals panel',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              value: _docEnabled,
              onChanged: (v) => setState(() => _docEnabled = v),
            ),
            const SizedBox(height: 4),
            // Mode selector — disabled when doc discount is off
            _ModeSelector(
              label: 'Document discount mode',
              isPercent: _docIsPercent,
              enabled: _docEnabled,
              onChanged: (v) => setState(() => _docIsPercent = v),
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

/// Section header label for the discount settings dialog.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
      ),
    );
  }
}

/// Percentage / Amount mode selector using SegmentedButton.
class _ModeSelector extends StatelessWidget {
  const _ModeSelector({
    required this.label,
    required this.isPercent,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final bool isPercent;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 16),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: enabled ? AppColors.textPrimary : AppColors.textMuted,
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            height: 32,
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment<bool>(
                  value: true,
                  label: Text('%', style: TextStyle(fontSize: 12)),
                ),
                ButtonSegment<bool>(
                  value: false,
                  label: Text('Amount', style: TextStyle(fontSize: 12)),
                ),
              ],
              selected: {isPercent},
              onSelectionChanged: enabled
                  ? (set) => onChanged(set.first)
                  : null,
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
