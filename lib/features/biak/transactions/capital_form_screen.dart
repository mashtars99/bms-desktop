/// Capital form screen — Capital Addition or Withdrawal.
library;

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/transaction_service.dart';
import '../../../core/utils/service_locator.dart';
import '../../../core/utils/tx_helpers.dart';
import 'shared/payment_method_selector.dart';
import 'shared/transaction_form_shell.dart';

/// Capital addition/withdrawal form.
class CapitalFormScreen extends StatefulWidget {
  const CapitalFormScreen({super.key, required this.businessId});
  final String businessId;
  @override
  State<CapitalFormScreen> createState() => _State();
}

class _State extends State<CapitalFormScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;
  String _direction = 'addition';
  String _amount = '';
  String _notes = '';
  String _paymentType = 'cash';
  String? _bankAccountId;

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();
    setState(() => _isSaving = true);
    try {
      final type = _direction == 'addition' ? TransactionTypes.capitalAddition : TransactionTypes.capitalWithdrawal;
      await sl<TransactionService>().createTransaction(
        businessId: widget.businessId,
        transactionType: type,
        totalAmount: Decimal.parse(_amount),
        date: DateTime.now(),
        notes: _notes.isEmpty ? null : _notes,
        details: {'paid_via': {'type': _paymentType, if (_paymentType == 'bank') 'bank_account_id': _bankAccountId}},
      );
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Capital transaction saved'))); context.pop(); }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally { if (mounted) setState(() => _isSaving = false); }
  }

  @override
  Widget build(BuildContext context) {
    return TransactionFormShell(
      title: 'Capital',
      onSave: _save,
      isSaving: _isSaving,
      child: Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'addition', icon: Icon(Icons.add_circle_outline, size: 16), label: Text('Addition')),
            ButtonSegment(value: 'withdrawal', icon: Icon(Icons.remove_circle_outline, size: 16), label: Text('Withdrawal')),
          ],
          selected: {_direction},
          onSelectionChanged: (v) => setState(() => _direction = v.first),
        ),
        const SizedBox(height: 16),
        TextFormField(
          decoration: const InputDecoration(labelText: 'Amount *', prefixText: 'PKR '),
          keyboardType: TextInputType.number,
          validator: (v) => v == null || v.isEmpty ? 'Required' : null,
          onSaved: (v) => _amount = v ?? '0',
        ),
        const SizedBox(height: 16),
        PaymentMethodSelector(businessId: widget.businessId, onChanged: (t, b) { _paymentType = t; _bankAccountId = b; }),
        const SizedBox(height: 16),
        TextFormField(decoration: const InputDecoration(labelText: 'Notes'), maxLines: 2, onChanged: (v) => _notes = v),
      ])),
    );
  }
}
