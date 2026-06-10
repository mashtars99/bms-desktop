/// Transaction form shell — reusable scaffold for all transaction forms.
///
/// Provides a consistent layout: header with back button, form body,
/// and a save action bar at the bottom.
library;

import 'package:flutter/material.dart';

/// Wraps any transaction form with a consistent desktop layout.
class TransactionFormShell extends StatelessWidget {
  const TransactionFormShell({
    super.key,
    required this.title,
    required this.onSave,
    required this.child,
    this.isSaving = false,
  });

  final String title;
  final VoidCallback? onSave;
  final Widget child;
  final bool isSaving;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ElevatedButton.icon(
              onPressed: isSaving ? null : onSave,
              icon: isSaving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.save, size: 18),
              label: Text(isSaving ? 'Saving...' : 'Save'),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: child,
          ),
        ),
      ),
    );
  }
}
