import 'package:flutter/material.dart';
import 'package:flutter_mdi/flutter_mdi.dart';
import 'package:provider/provider.dart';

import '../../../../core/theme/app_colors.dart';
import '../helpers/transaction_create_helper.dart';
import '../../sections/banking_screen.dart';
import '../../sections/customers_screen.dart';
import '../../sections/items_screen.dart';
import '../../sections/reports_screen.dart';
import '../../sections/settings_screen.dart';
import '../../sections/vendors_screen.dart';
import '../../sections/cash_capital_screen.dart';
import '../../sections/expenses_screen.dart';

class CommandPalette {
  static void show(BuildContext context, String businessId) {
    showDialog(
      context: context,
      builder: (context) => _CommandPaletteDialog(businessId: businessId),
    );
  }
}

class _CommandPaletteDialog extends StatefulWidget {
  const _CommandPaletteDialog({required this.businessId});
  final String businessId;

  @override
  State<_CommandPaletteDialog> createState() => _CommandPaletteDialogState();
}

class _CommandPaletteDialogState extends State<_CommandPaletteDialog> {
  final TextEditingController _searchCtrl = TextEditingController();

  late final List<_Command> _allCommands;
  List<_Command> _filtered = [];

  @override
  void initState() {
    super.initState();
    final bid = widget.businessId;
    _allCommands = [
      // Navigation commands — use MDI
      _Command(
        'Go to Customers',
        Icons.people_outline,
        sectionId: 'customers',
        sectionWidget: CustomersScreen(businessId: bid),
      ),
      _Command(
        'Go to Vendors',
        Icons.store_outlined,
        sectionId: 'vendors',
        sectionWidget: VendorsScreen(businessId: bid),
      ),
      _Command(
        'Go to Items',
        Icons.inventory_2_outlined,
        sectionId: 'items',
        sectionWidget: ItemsScreen(businessId: bid),
      ),
      _Command(
        'Go to Banking',
        Icons.account_balance_outlined,
        sectionId: 'banking',
        sectionWidget: BankingScreen(businessId: bid),
      ),
      _Command(
        'Go to Expenses',
        Icons.receipt_long_outlined,
        sectionId: 'expenses',
        sectionWidget: ExpensesScreen(businessId: bid),
      ),
      _Command(
        'Go to Cash & Capital',
        Icons.account_balance_wallet_outlined,
        sectionId: 'cash-capital',
        sectionWidget: CashCapitalScreen(businessId: bid),
      ),
      _Command(
        'Go to Reports',
        Icons.bar_chart_outlined,
        sectionId: 'reports',
        sectionWidget: ReportsScreen(businessId: bid),
      ),
      _Command(
        'Go to Settings',
        Icons.settings_outlined,
        sectionId: 'settings',
        sectionWidget: SettingsScreen(businessId: bid),
      ),

      // Transaction commands — open full-screen modals via MDI
      _Command('New Invoice', Icons.add, txType: 'sale_on_credit'),
      _Command('New Sale Receipt', Icons.add, txType: 'sale_on_cash'),
      _Command('New Bill', Icons.add, txType: 'purchase_on_credit'),
      _Command('New Purchase Receipt', Icons.add, txType: 'purchase_on_cash'),
      _Command('New Sales Return', Icons.add, txType: 'sale_return'),
      _Command('New Purchase Return', Icons.add, txType: 'purchase_return'),
      _Command(
        'Record Payment Received',
        Icons.add,
        txType: 'payment_received',
      ),
      _Command('Record Payment Sent', Icons.add, txType: 'payment_sent'),
      _Command('Record Expense', Icons.add, txType: 'expense'),
      _Command('Capital Addition', Icons.add, txType: 'capital_addition'),
      _Command('Capital Withdrawal', Icons.add, txType: 'capital_withdrawal'),
      _Command('Bank Transfer', Icons.add, txType: 'bank_transfer'),
      _Command('Cash Deposit', Icons.add, txType: 'cash_deposit'),
      _Command('Cash Withdrawal', Icons.add, txType: 'cash_withdrawal'),
    ];
    _filtered = _allCommands;
  }

  void _filter(String query) {
    if (query.isEmpty) {
      setState(() => _filtered = _allCommands);
    } else {
      setState(() {
        _filtered = _allCommands
            .where((c) => c.title.toLowerCase().contains(query.toLowerCase()))
            .toList();
      });
    }
  }

  void _execute(_Command command) {
    Navigator.pop(context); // Close palette first
    if (command.sectionId != null) {
      // Navigation command — open window
      context.read<MdiWindowController>().open(
        WindowEntry(
          id: command.sectionId!,
          title: command.title.replaceFirst('Go to ', ''),
          icon: command.icon,
          content: command.sectionWidget!,
          initialSize: const Size(800, 600),
        ),
      );
    } else if (command.txType != null) {
      // Transaction command — open full-screen modal
      TransactionCreateHelper.openCreateForm(
        context: context,
        businessId: widget.businessId,
        transactionType: command.txType!,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const dialogWidth = 600.0;
    const dialogMaxHeight = 400.0;
    const dialogInsets = EdgeInsets.symmetric(horizontal: 16, vertical: 64);

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: dialogInsets,
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          width: dialogWidth,
          constraints: const BoxConstraints(maxHeight: dialogMaxHeight),
          decoration: BoxDecoration(
            color: AppColors.bgElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
            boxShadow: const [
              BoxShadow(
                color: Colors.black54,
                blurRadius: 20,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: 'Type a command or search...',
                    prefixIcon: Icon(Icons.search, color: AppColors.textMuted),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                  ),
                  onChanged: _filter,
                  style: const TextStyle(fontSize: 18),
                ),
              ),
              const Divider(height: 1),
              if (_filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32.0),
                  child: Text(
                    'No matching commands found',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                )
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _filtered.length,
                    itemBuilder: (context, i) {
                      final c = _filtered[i];
                      return ListTile(
                        leading: Icon(c.icon, color: AppColors.textSecondary),
                        title: Text(c.title),
                        onTap: () => _execute(c),
                        hoverColor: AppColors.bgHover,
                        dense: true,
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Internal command model for the palette.
class _Command {
  final String title;
  final IconData icon;
  final String? sectionId;
  final Widget? sectionWidget;
  final String? txType; // Transaction type for create-form modal

  _Command(
    this.title,
    this.icon, {
    this.sectionId,
    this.sectionWidget,
    this.txType,
  });
}
