/// Settings screen — business profile, document settings, backup/export.
library;

import 'package:flutter/material.dart';

import '../../../core/models/business.dart';
import '../../../core/services/business_service.dart';
import '../../../core/services/data_service.dart';
import '../../../core/services/document_settings_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/service_locator.dart';

/// Settings screen with business profile and configuration.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.businessId});
  final String businessId;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Business? _business;
  Map<String, dynamic>? _docSettings;
  bool _isLoading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      _business = await sl<BusinessService>().getBusiness();
      _docSettings = await sl<DocumentSettingsService>().getDocumentSettings(widget.businessId);
      setState(() {});
    } finally { setState(() => _isLoading = false); }
  }

  Future<void> _backup() async {
    try {
      final path = await sl<DataService>().createLocalBackup();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Backup saved to: $path')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Backup failed: $e')));
    }
  }

  Future<void> _export() async {
    try {
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      final path = await sl<DataService>().exportToFile('/tmp/bms_export_$timestamp.json');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Exported to: $path')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    if (_isLoading) return const Center(child: CircularProgressIndicator());

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Settings', style: theme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 24),

        // ── Business Profile ────────────────────────────────────
        _SectionCard( title: 'Business Profile', icon: Icons.business, children: [
          _InfoRow('Name', _business?.name ?? '—'),
          _InfoRow('Currency', _business?.currency ?? 'PKR'),
          _InfoRow('Category', _business?.category ?? '—'),
          _InfoRow('Phone', _business?.phone ?? '—'),
          _InfoRow('Email', _business?.email ?? '—'),
        ]),
        const SizedBox(height: 16),

        // ── Document Settings ───────────────────────────────────
        _SectionCard( title: 'Document Settings', icon: Icons.description, children: [
          _InfoRow('Invoice Prefix', _docSettings?['invoice_prefix'] as String? ?? 'INV-'),
          _InfoRow('Bill Prefix', _docSettings?['bill_prefix'] as String? ?? 'BILL-'),
          _InfoRow('Receipt Prefix', _docSettings?['receipt_prefix'] as String? ?? 'RCT-'),
        ]),
        const SizedBox(height: 16),

        // ── Data Management ─────────────────────────────────────
        _SectionCard( title: 'Data Management', icon: Icons.storage, children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Wrap(spacing: 12, children: [
              OutlinedButton.icon(onPressed: _backup, icon: const Icon(Icons.backup, size: 18), label: const Text('Create Backup')),
              OutlinedButton.icon(onPressed: _export, icon: const Icon(Icons.file_download, size: 18), label: const Text('Export Data (JSON)')),
            ]),
          ),
        ]),
      ]),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.icon, required this.children});
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, color: AppColors.primary, size: 20),
        const SizedBox(width: 8),
        Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      ]),
      const SizedBox(height: 12),
      ...children,
    ])));
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(children: [
      SizedBox(width: 160, child: Text(label, style: const TextStyle(color: AppColors.textMuted))),
      Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w500))),
    ]));
  }
}
