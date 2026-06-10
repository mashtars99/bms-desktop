/// Project form dialog — Add or Edit a project.
library;

import 'package:flutter/material.dart';
import '../../../../core/models/project.dart';
import '../../../../core/services/project_service.dart';
import '../../../../core/utils/service_locator.dart';

/// Shows a dialog to create or edit a project.
Future<Project?> showProjectFormDialog(
  BuildContext context, {
  required String businessId,
  Project? existing,
}) async {
  return showDialog<Project>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _Dialog(businessId: businessId, existing: existing),
  );
}

class _Dialog extends StatefulWidget {
  const _Dialog({required this.businessId, this.existing});
  final String businessId;
  final Project? existing;
  @override
  State<_Dialog> createState() => _State();
}

class _State extends State<_Dialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  bool _isLoading = false;
  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
    _descCtrl = TextEditingController(text: widget.existing?.description ?? '');
  }

  @override
  void dispose() { _nameCtrl.dispose(); _descCtrl.dispose(); super.dispose(); }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      Project result;
      if (_isEditing) {
        result = (await sl<ProjectService>().updateProject(
          businessId: widget.businessId,
          projectId: widget.existing!.id,
          name: _nameCtrl.text.trim(),
          description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        ))!;
      } else {
        result = await sl<ProjectService>().createProject(
          businessId: widget.businessId,
          name: _nameCtrl.text.trim(),
          description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        );
      }
      if (mounted) Navigator.of(context).pop(result);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally { if (mounted) setState(() => _isLoading = false); }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(_isEditing ? 'Edit Project' : 'Add Project'),
    content: SizedBox(width: 380, child: Form(key: _formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
      TextFormField(controller: _nameCtrl, decoration: const InputDecoration(labelText: 'Name *'), autofocus: true,
        validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
      const SizedBox(height: 12),
      TextFormField(controller: _descCtrl, decoration: const InputDecoration(labelText: 'Description'), maxLines: 2),
    ]))),
    actions: [
      TextButton(onPressed: _isLoading ? null : () => Navigator.of(context).pop(), child: const Text('Cancel')),
      ElevatedButton(onPressed: _isLoading ? null : _save,
        child: _isLoading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(_isEditing ? 'Save' : 'Add')),
    ],
  );
}
