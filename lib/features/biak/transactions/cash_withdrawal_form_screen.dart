/// Cash withdrawal form — withdraw cash from a bank account.
library;

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/models.dart';
import '../../../core/services/bank_account_service.dart';
import '../../../core/services/transaction_service.dart';
import '../../../core/utils/service_locator.dart';
import '../../../core/utils/tx_helpers.dart';
import 'shared/transaction_form_shell.dart';

class CashWithdrawalFormScreen extends StatefulWidget {
  const CashWithdrawalFormScreen({super.key, required this.businessId});
  final String businessId;
  @override
  State<CashWithdrawalFormScreen> createState() => _State();
}

class _State extends State<CashWithdrawalFormScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;
  String _amount = '';
  String? _bankAccountId;
  String _notes = '';
  List<BankAccount> _accounts = [];

  @override
  void initState() { super.initState(); _loadAccounts(); }
  Future<void> _loadAccounts() async {
    final (list, _) = await sl<BankAccountService>().listBankAccounts(businessId: widget.businessId);
    if (mounted) setState(() => _accounts = list);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();
    setState(() => _isSaving = true);
    try {
      await sl<TransactionService>().createTransaction(
        businessId: widget.businessId, transactionType: TransactionTypes.cashWithdrawal,
        totalAmount: Decimal.parse(_amount), date: DateTime.now(), notes: _notes.isEmpty ? null : _notes,
        details: {'bank_account_id': _bankAccountId},
      );
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cash withdrawn'))); context.pop(); }
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'))); }
    finally { if (mounted) setState(() => _isSaving = false); }
  }

  @override
  Widget build(BuildContext context) {
    return TransactionFormShell(title: 'Cash Withdrawal', onSave: _save, isSaving: _isSaving,
      child: Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        DropdownButtonFormField<String>(initialValue: _bankAccountId, decoration: const InputDecoration(labelText: 'Withdraw From (Bank Account) *'),
          items: _accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
          onChanged: (v) => _bankAccountId = v, validator: (v) => v == null ? 'Required' : null),
        const SizedBox(height: 16),
        TextFormField(decoration: const InputDecoration(labelText: 'Amount *', prefixText: 'PKR '),
          keyboardType: TextInputType.number, validator: (v) => v == null || v.isEmpty ? 'Required' : null, onSaved: (v) => _amount = v ?? '0'),
        const SizedBox(height: 16),
        TextFormField(decoration: const InputDecoration(labelText: 'Notes'), maxLines: 2, onChanged: (v) => _notes = v),
      ])));
  }
}
