import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_mdi/flutter_mdi.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';

class TransactionFormShell extends StatelessWidget {
  const TransactionFormShell({
    super.key,
    required this.title,
    required this.headerSection,
    required this.bodySection,
    required this.footerSection,
    required this.onSave,
    required this.isSaving,
    this.onSaveAndPrint,
    this.onSaveAndNew,
    this.appBarActions,
    this.height,
    this.width,
  });

  /// Display title (e.g. "New Invoice", "Record Expense").
  final String title;

  final double? width;
  final double? height;

  /// Top section: party selector, date picker, due date, etc.
  final Widget headerSection;

  /// Middle section: line items table or payment details.
  final Widget bodySection;

  /// Bottom section: notes/terms + totals panel side by side.
  final Widget footerSection;

  /// Called when the user presses Save or Ctrl+S.
  final VoidCallback onSave;

  /// Whether a save is in progress (disables buttons, shows spinner).
  final bool isSaving;

  /// Called when the user presses Save & Print (stubbed for now).
  final VoidCallback? onSaveAndPrint;

  /// Called when the user presses Save & New.
  final VoidCallback? onSaveAndNew;

  /// Additional actions (e.g. Settings) to display in the AppBar next to the Close button.
  final List<Widget>? appBarActions;

  static void closeForm(BuildContext context) {
    final windowModel = MdiWindowProvider.of(context);
    if (windowModel != null) {
      context.read<MdiWindowController>().close(windowModel.entry.id);
    } else {
      context.pop();
    }
  }

  void _handleCancel(BuildContext context) {
    closeForm(context);
  }

  @override
  Widget build(BuildContext context) {
    const bodyPadding = 50.0;
    const sectionSpacing = 34.0;

    return CallbackShortcuts(
      bindings: {
        // Ctrl+S / Cmd+S → Save
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): onSave,
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): onSave,
        // Escape → Cancel
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            _handleCancel(context),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(bodyPadding),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: width ?? double.infinity),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (appBarActions != null && appBarActions!.isNotEmpty) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: appBarActions!,
                      ),
                      const SizedBox(height: 8),
                    ],
                    // ── Header section ──────────────────────────────
                    _SectionCard(child: headerSection),
                    const SizedBox(height: sectionSpacing),

                    // ── Body section (line items / details) ────────
                    _SectionCard(child: bodySection),
                    const SizedBox(height: sectionSpacing),

                    // ── Footer section (notes + totals) ────────────
                    footerSection,

                    const SizedBox(height: sectionSpacing),
                    _BottomActionBar(
                      isSaving: isSaving,
                      onCancel: () => _handleCancel(context),
                      onSaveAndClose: onSave,
                      onSaveAndNew: onSaveAndNew,
                      onSaveAndPrint: onSaveAndPrint,
                    ),

                    const SizedBox(height: 64), // bottom padding
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable card wrapper for form sections.
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.bgElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

/// Exported section card for use in footer layouts (notes + totals side by side).
class FormSectionCard extends StatelessWidget {
  const FormSectionCard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.bgElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

/// The action bar displayed at the bottom of the form for line-item transactions.
class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({
    required this.isSaving,
    required this.onCancel,
    required this.onSaveAndClose,
    this.onSaveAndNew,
    this.onSaveAndPrint,
  });

  final bool isSaving;
  final VoidCallback onCancel;
  final VoidCallback onSaveAndClose;
  final VoidCallback? onSaveAndNew;
  final VoidCallback? onSaveAndPrint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // Cancel button on the left of the action group
          TextButton(
            onPressed: isSaving ? null : onCancel,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              foregroundColor: AppColors.error,
            ),
            child: const Text('Cancel', style: TextStyle(fontSize: 16)),
          ),
          const SizedBox(width: 16),
          // Save Dropdown Button
          _SaveDropdownButton(
            isSaving: isSaving,
            onSaveAndClose: onSaveAndClose,
            onSaveAndNew: onSaveAndNew,
            onSaveAndPrint: onSaveAndPrint,
          ),
        ],
      ),
    );
  }
}

class _SaveDropdownButton extends StatefulWidget {
  const _SaveDropdownButton({
    required this.isSaving,
    required this.onSaveAndClose,
    this.onSaveAndNew,
    this.onSaveAndPrint,
  });

  final bool isSaving;
  final VoidCallback onSaveAndClose;
  final VoidCallback? onSaveAndNew;
  final VoidCallback? onSaveAndPrint;

  @override
  State<_SaveDropdownButton> createState() => _SaveDropdownButtonState();
}

class _SaveDropdownButtonState extends State<_SaveDropdownButton> {
  final GlobalKey _buttonKey = GlobalKey();

  void _showMenu() {
    final RenderBox renderBox =
        _buttonKey.currentContext!.findRenderObject() as RenderBox;
    final size = renderBox.size;
    final offset = renderBox.localToGlobal(Offset.zero);

    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        offset.dx,
        offset.dy -
            120, // approximate height of the menu to show it above the button
        offset.dx + size.width,
        offset.dy,
      ),
      items: [
        const PopupMenuItem<String>(
          value: 'close',
          child: Text('Save & close'),
        ),
        const PopupMenuItem<String>(value: 'new', child: Text('Save & new')),
        const PopupMenuItem<String>(
          value: 'print',
          child: Text('Save & print'),
        ),
      ],
    ).then((value) {
      if (value == null) return;
      switch (value) {
        case 'close':
          widget.onSaveAndClose();
          break;
        case 'new':
          if (widget.onSaveAndNew != null) {
            widget.onSaveAndNew!();
          } else {
            widget.onSaveAndClose();
          }
          break;
        case 'print':
          if (widget.onSaveAndPrint != null) {
            widget.onSaveAndPrint!();
          } else {
            widget.onSaveAndClose();
          }
          break;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: _buttonKey,
      decoration: BoxDecoration(
        color: AppColors.success,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Material(
        color: Colors.transparent,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              borderRadius: const BorderRadius.horizontal(
                left: Radius.circular(30),
              ),
              onTap: widget.isSaving ? null : widget.onSaveAndClose,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                child: widget.isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.textInverse,
                        ),
                      )
                    : const Text(
                        'Save & close',
                        style: TextStyle(
                          color: AppColors.textInverse,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
            Container(
              width: 1,
              height: 44,
              color: Colors.white.withValues(alpha: 0.3),
            ),
            InkWell(
              borderRadius: const BorderRadius.horizontal(
                right: Radius.circular(30),
              ),
              onTap: widget.isSaving ? null : _showMenu,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Icon(Icons.arrow_drop_up, color: AppColors.textInverse),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
