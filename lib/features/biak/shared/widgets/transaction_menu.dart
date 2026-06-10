/// Transaction Menu — popup menu for creating new transactions.
///
/// Uses [TransactionCreateHelper] to open full-screen modal forms
/// within the BiakShell widget tree (instead of GoRouter navigation).
/// This ensures create-forms can access existing cubits without re-fetching.
library;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/responsive.dart';
import '../helpers/transaction_create_helper.dart';

/// Describes a single item in the transaction creation popup menu.
class TransactionMenuItem {
  final String label;

  /// The transaction type key (e.g. 'sale_on_credit', 'expense').
  /// When tapped, [TransactionCreateHelper] opens the corresponding form.
  final String? transactionType;

  /// Optional custom tap handler (e.g. for "New Customer" action).
  final VoidCallback? onTap;

  /// Whether this item renders as a visual divider.
  final bool isDivider;

  /// Whether this item should be hidden on mobile devices.
  final bool requiresDesktop;

  /// The party type filter to pass down to the create form (e.g. 'customer', 'vendor').
  final String? partyTypeFilter;

  TransactionMenuItem({
    required this.label,
    this.transactionType,
    this.onTap,
    this.isDivider = false,
    this.requiresDesktop = false,
    this.partyTypeFilter,
  });
}

/// Popup menu button that shows a list of transaction types to create.
/// On mobile, shows a bottom sheet instead of a popup menu for better UX.
class TransactionMenu extends StatelessWidget {
  const TransactionMenu({
    required this.items,
    required this.businessId,
    this.asFab = false,
    super.key,
  });

  final String businessId;
  final List<TransactionMenuItem> items;
  final bool asFab;

  void _handleSelection(BuildContext context, TransactionMenuItem i) {
    if (i.isDivider) return;
    if (i.onTap != null) {
      i.onTap!();
    } else if (i.transactionType != null) {
      TransactionCreateHelper.openCreateForm(
        context: context,
        businessId: businessId,
        transactionType: i.transactionType!,
        partyTypeFilter: i.partyTypeFilter,
      );
    }
  }

  List<TransactionMenuItem> _getFilteredItems(bool isMobile) {
    final filtered = <TransactionMenuItem>[];
    for (final item in items) {
      if (isMobile && item.requiresDesktop) continue;
      filtered.add(item);
    }

    final cleaned = <TransactionMenuItem>[];
    for (int i = 0; i < filtered.length; i++) {
      final item = filtered[i];
      if (item.isDivider) {
        if (cleaned.isEmpty ||
            cleaned.last.isDivider ||
            i == filtered.length - 1) {
          continue;
        }
      }
      cleaned.add(item);
    }
    return cleaned;
  }

  /// Shows a bottom sheet with all transaction options on mobile.
  void _showMobileSheet(BuildContext context) {
    final mobileItems = _getFilteredItems(true);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      backgroundColor: AppColors.bgElevated,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textMuted.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Create New',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            const Divider(height: 1),
            // Wrap in a constrained ListView for scrolling
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.5,
              ),
              child: ListView(
                shrinkWrap: true,
                children: mobileItems.map((i) {
                  if (i.isDivider) return const Divider(height: 1);
                  return ListTile(
                    title: Text(i.label),
                    onTap: () {
                      Navigator.pop(ctx);
                      _handleSelection(context, i);
                    },
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = Responsive.isMobile(context);
    final desktopItems = _getFilteredItems(isMobile);

    // Mobile: tap the button to show a bottom sheet
    if (isMobile) {
      if (asFab) {
        return FloatingActionButton(
          onPressed: () => _showMobileSheet(context),
          backgroundColor: AppColors.secondary,
          child: const Icon(Icons.add),
        );
      }
      return GestureDetector(
        onTap: () => _showMobileSheet(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.secondary,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add, size: 18, color: Colors.white),
              SizedBox(width: 6),
              Text(
                'New',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Desktop/Tablet: popup menu (original behavior)
    return PopupMenuButton<TransactionMenuItem>(
      tooltip: 'Create new...',
      offset: const Offset(0, 40),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      color: AppColors.bgElevated,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.secondary,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add, size: 18, color: Colors.white),
            SizedBox(width: 6),
            Text(
              'New',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            SizedBox(width: 4),
            Icon(Icons.arrow_drop_down, size: 18, color: Colors.white),
          ],
        ),
      ),
      onSelected: (i) => _handleSelection(context, i),
      itemBuilder: (context) {
        return desktopItems.map<PopupMenuEntry<TransactionMenuItem>>((i) {
          if (i.isDivider) return const PopupMenuDivider();
          return PopupMenuItem<TransactionMenuItem>(
            value: i,
            child: Text(i.label),
          );
        }).toList();
      },
    );
  }
}
