/// LotPickerDialog — modal for selecting a specific lot during sale transactions.
///
/// Fetches available lots (quantity_remaining > 0) for a given item and
/// displays them in a selectable table. Used when the item uses the
/// 'specific_id' inventory method and the transaction direction is sale
/// (stock going out — the user must choose which lot to consume).
///
/// Returns the selected [Lot] on confirm, or null on cancel.
library;

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../../../../core/models/models.dart';
import '../../../../core/services/item_service.dart';
import '../../../../core/utils/service_locator.dart';
import '../../../../core/utils/error_formatter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/decimal_helpers.dart';

class LotPickerDialog extends StatefulWidget {
  const LotPickerDialog({
    super.key,
    required this.businessId,
    required this.itemId,
    required this.itemName,
    this.currentLotId,
  });

  final String businessId;
  final String itemId;
  final String itemName;

  /// Currently selected lot ID (to pre-highlight).
  final String? currentLotId;

  /// Show the dialog and return the selected lot (or null if cancelled).
  static Future<Lot?> show(
    BuildContext context, {
    required String businessId,
    required String itemId,
    required String itemName,
    String? currentLotId,
  }) {
    return showDialog<Lot>(
      context: context,
      barrierDismissible: false,
      builder: (context) => LotPickerDialog(
        businessId: businessId,
        itemId: itemId,
        itemName: itemName,
        currentLotId: currentLotId,
      ),
    );
  }

  @override
  State<LotPickerDialog> createState() => _LotPickerDialogState();
}

class _LotPickerDialogState extends State<LotPickerDialog> {
  bool _isLoading = true;
  String? _error;
  List<Lot> _lots = [];
  String? _selectedLotId;

  @override
  void initState() {
    super.initState();
    _selectedLotId = widget.currentLotId;
    _loadLots();
  }

  /// Fetch available lots (quantity_remaining > 0) from the API.
  Future<void> _loadLots() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final result = await sl<ItemService>().getItemLots(
        widget.businessId,
        widget.itemId,
      );
      final resp = result;
      final rawList = resp;
      _lots = rawList
          .map((e) => Lot.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      _error = ErrorFormatter.format(e, 'Failed to load lots');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _confirm() {
    if (_selectedLotId == null) return;
    final lot = _lots.firstWhere((l) => l.id == _selectedLotId);
    Navigator.pop(context, lot);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        width: 600,
        constraints: const BoxConstraints(maxHeight: 500),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Title ──────────────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    'Select Lot — ${widget.itemName}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Content ────────────────────────────────────────────
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Column(
                    children: [
                      Text(
                        _error!,
                        style: const TextStyle(color: AppColors.error),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _loadLots,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              )
            else if (_lots.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Text(
                    'No available lots. Purchase stock first.',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
              )
            else
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // ── Table header ─────────────────────────
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.bgElevated,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(8),
                        ),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Row(
                        children: [
                          Expanded(flex: 3, child: _HeaderCell('Lot #')),
                          Expanded(flex: 3, child: _HeaderCell('Serial #')),
                          Expanded(flex: 2, child: _HeaderCell('Qty Left')),
                          Expanded(flex: 3, child: _HeaderCell('Unit Cost')),
                          Expanded(flex: 3, child: _HeaderCell('Date')),
                        ],
                      ),
                    ),
                    // ── Scrollable rows ──────────────────────
                    Flexible(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(color: AppColors.border),
                            right: BorderSide(color: AppColors.border),
                            bottom: BorderSide(color: AppColors.border),
                          ),
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(8),
                          ),
                        ),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: _lots.length,
                          itemBuilder: (context, i) {
                            final lot = _lots[i];
                            final isSelected = lot.id == _selectedLotId;
                            return InkWell(
                              onTap: () =>
                                  setState(() => _selectedLotId = lot.id),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primary.withValues(
                                          alpha: 0.08,
                                        )
                                      : null,
                                  border: Border(
                                    top: i > 0
                                        ? BorderSide(color: AppColors.border)
                                        : BorderSide.none,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    // Lot #
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        lot.lotNumber ?? '—',
                                        style: TextStyle(
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                        ),
                                      ),
                                    ),
                                    // Serial #
                                    Expanded(
                                      flex: 3,
                                      child: Text(lot.serialNumber ?? '—'),
                                    ),
                                    // Qty remaining
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        formatDecimal(
                                          lot.quantityRemaining,
                                          decimals: 0,
                                        ),
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color:
                                              lot.quantityRemaining <=
                                                  Decimal.zero
                                              ? AppColors.error
                                              : null,
                                        ),
                                      ),
                                    ),
                                    // Unit cost
                                    Expanded(
                                      flex: 3,
                                      child: Text(formatDecimal(lot.unitCost)),
                                    ),
                                    // Date
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        '${lot.date.year}-${lot.date.month.toString().padLeft(2, '0')}-${lot.date.day.toString().padLeft(2, '0')}',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),

            // ── Actions ────────────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _selectedLotId != null ? _confirm : null,
                  child: const Text('Select'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Header cell for the lot table.
class _HeaderCell extends StatelessWidget {
  const _HeaderCell(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
    );
  }
}
