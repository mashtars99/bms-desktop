/// PaymentMethodSelector — cash/bank toggle with bank account dropdown.
///
/// When `paid_via = cash`, only the toggle is shown.
/// When `paid_via = bank`, a bank account dropdown appears.
///
/// Spec reference: §15.1.3.5
library;
import '../../../../core/utils/service_locator.dart';

import 'package:flutter/material.dart';

import '../../../../core/models/models.dart';
import '../../../../core/theme/app_colors.dart';

import '../dialogs/bank_account_form_dialog.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../cubits/bank_accounts_cubit.dart';
import '../../cubits/bank_accounts_state.dart';

class PaymentMethodSelector extends StatelessWidget {
  const PaymentMethodSelector({
    super.key,
    required this.businessId,
    required this.paidVia,
    required this.onPaidViaChanged,
    this.selectedBankAccountId,
    this.onBankAccountChanged,
  });

  /// The business ID for creating a new bank account.
  final String businessId;

  final String paidVia;

  /// Callback when the payment method changes.
  final ValueChanged<String> onPaidViaChanged;

  // ── Single mode (non-transfer) ────────────────────────────────
  /// Selected bank account (single mode).
  final String? selectedBankAccountId;

  /// Callback when bank account changes (single mode).
  final ValueChanged<String?>? onBankAccountChanged;

  bool get _isBank => paidVia == 'bank';

  @override
  Widget build(BuildContext context) {
    final st = context.watch<BankAccountsCubit>().state;
    final bankAccounts = st is BankAccountsLoaded ? st.accounts : <BankAccount>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Cash / Bank toggle ─────────────────────────────────
        const Text(
          'Payment Method',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment<String>(
              value: 'cash',
              label: Text('Cash'),
              icon: Icon(Icons.money, size: 16),
            ),
            ButtonSegment<String>(
              value: 'bank',
              label: Text('Bank'),
              icon: Icon(Icons.account_balance, size: 16),
            ),
          ],
          selected: {paidVia},
          onSelectionChanged: (set) => onPaidViaChanged(set.first),
          style: SegmentedButton.styleFrom(
            selectedBackgroundColor: AppColors.secondary,
            selectedForegroundColor: Colors.white,
          ),
        ),
        const SizedBox(height: 16),

        // ── Bank account dropdown(s) ───────────────────────────
        if (_isBank)
          _BankAccountDropdown(
            businessId: businessId,
            label: 'Bank Account',
            accounts: bankAccounts,
            selectedId: selectedBankAccountId,
            onChanged: onBankAccountChanged,
          ),
      ],
    );
  }
}

/// Internal dropdown for selecting a single bank account.
class _BankAccountDropdown extends StatelessWidget {
  const _BankAccountDropdown({
    required this.businessId,
    required this.label,
    required this.accounts,
    required this.selectedId,
    required this.onChanged,
  });

  final String businessId;
  final String label;
  final List<BankAccount> accounts;
  final String? selectedId;
  final ValueChanged<String?>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          initialValue: selectedId,
          decoration: InputDecoration(
            hintText: 'Select $label...',
            filled: true,
            fillColor: AppColors.bgElevated,
            isDense: true,
            contentPadding: const EdgeInsets.all(12),
            border: const OutlineInputBorder(
              borderSide: BorderSide(color: Colors.grey),
            ),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Color(0xFFE3E5E8), width: 2),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(
                color: Theme.of(context).primaryColor,
                width: 2,
              ),
            ),
          ),
          items: [
            ...accounts.map(
              (a) => DropdownMenuItem<String>(
                value: a.id,
                child: Text('${a.name} — ${a.bankName}'),
              ),
            ),
            const DropdownMenuItem<String>(
              value: '__new__',
              child: Row(
                children: [
                  Icon(
                    Icons.add_circle_outline,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  SizedBox(width: 8),
                  Text(
                    'New Bank Account',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
          onChanged: (val) async {
            if (val == '__new__') {
              final newAcc = await BankAccountFormDialog.show(
                context,
                businessId,
              );
              if (newAcc != null) {
                if (context.mounted) {
                  context.read<BankAccountsCubit>().addAccount(newAcc);
                }
                onChanged?.call(newAcc.id);
              } else {
                onChanged?.call(selectedId);
              }
              return;
            }
            onChanged?.call(val);
          },
          validator: (val) => val == null ? '$label is required' : null,
        ),
      ],
    );
  }
}
