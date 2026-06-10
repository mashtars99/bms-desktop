import '../../../../core/utils/service_locator.dart';
import 'package:bms_desktop/core/services/bank_account_service.dart';

import '../widgets/field.dart';
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../../../../core/models/models.dart';
import '../widgets/amount_field.dart';
import '../widgets/toast.dart';
import '../../../../core/utils/error_formatter.dart';

class BankAccountFormDialog extends StatefulWidget {
  const BankAccountFormDialog({
    super.key,
    required this.businessId,
    this.existingAccount,
  });

  final String businessId;
  final BankAccount? existingAccount;

  static Future<BankAccount?> show(
    BuildContext context,
    String businessId, {
    BankAccount? existingAccount,
  }) {
    return showDialog<BankAccount>(
      context: context,
      barrierDismissible: false,
      builder: (context) => BankAccountFormDialog(
        businessId: businessId,
        existingAccount: existingAccount,
      ),
    );
  }

  @override
  State<BankAccountFormDialog> createState() => _BankAccountFormDialogState();
}

class _BankAccountFormDialogState extends State<BankAccountFormDialog> {
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;

  late String _name;
  String? _bankName;
  String? _accountNumber;
  late String _currency;
  late Decimal _openingBalance;

  @override
  void initState() {
    super.initState();
    if (widget.existingAccount != null) {
      _name = widget.existingAccount!.name;
      _bankName = widget.existingAccount!.bankName;
      _accountNumber = widget.existingAccount!.accountNumber;
      _currency = widget.existingAccount!.currency;
      _openingBalance = Decimal.zero;
    } else {
      _name = '';
      _currency = 'PKR';
      _openingBalance = Decimal.zero;
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    _formKey.currentState!.save();

    setState(() => _isSaving = true);
    try {
      final payload = {
        'name': _name,
        if (_bankName != null && _bankName!.isNotEmpty) 'bank_name': _bankName,
        if (_accountNumber != null && _accountNumber!.isNotEmpty)
          'account_number': _accountNumber,
        'currency': _currency,
        if (widget.existingAccount == null)
          'opening_balance': _openingBalance.toString(),
      };

      BankAccount savedAccount;
      if (widget.existingAccount != null) {
        // Update existing account via repository
        savedAccount = (await sl<BankAccountService>()
            .updateBankAccount(
              businessId: widget.businessId,
              accountId: widget.existingAccount!.id,
              name: _name,
              bankName: _bankName,
              accountNumber: _accountNumber?.isNotEmpty == true ? _accountNumber : null,
            ))!;
        if (mounted) {
          AppToast.showSuccess(context, 'Bank account updated successfully');
        }
      } else {
        // Create new account via repository
        savedAccount = await sl<BankAccountService>()
            .createBankAccount(
              businessId: widget.businessId,
              name: _name,
              bankName: _bankName ?? '',
              accountNumber: _accountNumber?.isNotEmpty == true ? _accountNumber : null,
            );
        if (mounted) {
          AppToast.showSuccess(context, 'Bank account created successfully');
        }
      }

      
      if (mounted) Navigator.pop(context, savedAccount);
    } catch (e) {
      if (mounted) {
        AppToast.showError(
          context,
          ErrorFormatter.format(e, 'Failed to save bank account'),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existingAccount != null;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Container(
        width: 500,
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isEdit ? 'Edit Bank Account' : 'New Bank Account',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Field(
                value: _name,
                label: 'Account Title *',
                placeholder: 'e.g. Main Checking',

                validator: (v) => v == null || v.isEmpty ? 'Required' : null,
                onSaved: (v) => _name = v!.trim(),
              ),
              const SizedBox(height: 16),
              Field(
                value: _bankName,
                label: "Bank Name",
                placeholder: 'hbl',
                onSaved: (v) => _bankName = v?.trim(),
              ),
              const SizedBox(height: 16),

              Field(
                placeholder: "account number",
                value: _accountNumber,
                label: 'Account Number',
                onSaved: (v) => _accountNumber = v?.trim(),
              ),
              if (!isEdit) ...[
                const SizedBox(height: 16),
                AmountField(
                  value: _openingBalance,
                  onChanged: (v) => _openingBalance = v,
                  label: 'Opening Balance',
                ),
              ],
              const SizedBox(height: 32),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    style: ButtonStyle(
                      foregroundColor: WidgetStatePropertyAll(Colors.red),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 16),
                  ElevatedButton(
                    onPressed: _isSaving ? null : _save,
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
