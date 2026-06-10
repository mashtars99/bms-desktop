/// Action Menu widget.
/// Renders a contextual dropdown menu, typically used in the top-right of a detail panel.
library;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class ActionMenuItem {
  const ActionMenuItem({
    required this.label,
    required this.icon,
    required this.onTap,
    this.isDestructive = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool isDestructive;
}

class ActionMenu extends StatelessWidget {
  const ActionMenu({
    super.key,
    required this.items,
    this.icon = Icons.more_vert,
  });

  final List<ActionMenuItem> items;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return PopupMenuButton<ActionMenuItem>(
      icon: Icon(icon, color: AppColors.textSecondary),
      color: AppColors.bgElevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: AppColors.border),
      ),
      onSelected: (item) => item.onTap(),
      itemBuilder: (context) {
        return items.map((item) {
          final color = item.isDestructive
              ? AppColors.error
              : AppColors.textPrimary;
          return PopupMenuItem<ActionMenuItem>(
            value: item,
            child: Row(
              children: [
                Icon(item.icon, size: 18, color: color),
                const SizedBox(width: 12),
                Text(item.label, style: TextStyle(color: color, fontSize: 14)),
              ],
            ),
          );
        }).toList();
      },
    );
  }
}
