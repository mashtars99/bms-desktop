/// Payment method selector — cash or bank account.
library;

import 'package:flutter/material.dart';
import '../../../../core/models/models.dart';
import '../../../../core/services/bank_account_service.dart';
import '../../../../core/utils/service_locator.dart';

/// Selects payment method: cash or bank account.
class PaymentMethodSelector extends StatefulWidget {
  const PaymentMethodSelector({
    super.key,
    required this.businessId,
    required this.onChanged,
    this.initialType = 'cash',
    this.initialBankAccountId,
  });

  final String businessId;
  final void Function(String type, String? bankAccountId) onChanged;
  final String initialType;
  final String? initialBankAccountId;

  @override
  State<PaymentMethodSelector> createState() => _PaymentMethodSelectorState();
}

class _PaymentMethodSelectorState extends State<PaymentMethodSelector> {
  late String _type;
  String? _bankAccountId;
  List<BankAccount> _bankAccounts = [];

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _bankAccountId = widget.initialBankAccountId;
    _loadBanks();
  }

  Future<void> _loadBanks() async {
    final (accounts, _) = await sl<BankAccountService>().listBankAccounts(businessId: widget.businessId);
    if (mounted) setState(() => _bankAccounts = accounts);
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Payment Method', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
      const SizedBox(height: 8),
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'cash', icon: Icon(Icons.money, size: 16), label: Text('Cash')),
          ButtonSegment(value: 'bank', icon: Icon(Icons.account_balance, size: 16), label: Text('Bank')),
        ],
        selected: {_type},
        onSelectionChanged: (v) {
          setState(() { _type = v.first; _bankAccountId = null; });
          widget.onChanged(_type, _bankAccountId);
        },
      ),
      if (_type == 'bank') ...[
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _bankAccountId,
          decoration: const InputDecoration(labelText: 'Select Bank Account'),
          items: _bankAccounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
          onChanged: (v) {
            _bankAccountId = v;
            widget.onChanged(_type, _bankAccountId);
          },
          validator: (v) => _type == 'bank' && v == null ? 'Select a bank account' : null,
        ),
      ],
    ]);
  }
}
