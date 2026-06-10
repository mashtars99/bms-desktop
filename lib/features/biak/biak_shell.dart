import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_mdi/flutter_mdi.dart';
import 'package:provider/provider.dart';

import '../../core/license/license_manager.dart';
import '../../core/services/business_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/service_locator.dart';
import 'sections/customers_screen.dart';
import 'sections/vendors_screen.dart';
import 'sections/items_screen.dart';
import 'sections/expenses_screen.dart';
import 'sections/banking_screen.dart';
import 'sections/cash_capital_screen.dart';
import 'sections/reports_screen.dart';
import 'sections/settings_screen.dart';
import 'shared/widgets/command_palette.dart';
import 'cubits/items_cubit.dart';
import 'cubits/parties_cubit.dart';
import 'cubits/bank_accounts_cubit.dart';
import 'cubits/expense_categories_cubit.dart';
// import 'sections/quick_screen.dart';

class _NavItem {
  const _NavItem(this.label, this.icon, this.route);
  final String label;
  final IconData icon;
  final String route;
}

const _navItems = [
  // _NavItem('Quick', Icons.flash_on, 'quick'),
  _NavItem('Customers', Icons.people_outline, 'customers'),
  _NavItem('Vendors', Icons.store_outlined, 'vendors'),
  _NavItem('Items', Icons.inventory_2_outlined, 'items'),
  _NavItem('Expenses', Icons.receipt_long_outlined, 'expenses'),
  _NavItem('Banking', Icons.account_balance_outlined, 'banking'),
  _NavItem(
    'Cash & Capital',
    Icons.account_balance_wallet_outlined,
    'cash-capital',
  ),
  _NavItem('Reports', Icons.bar_chart_outlined, 'reports'),
  _NavItem('Settings', Icons.settings_outlined, 'settings'),
];

class BiakShell extends StatefulWidget {
  const BiakShell({super.key});

  @override
  State<BiakShell> createState() => _BiakShellState();
}

class _BiakShellState extends State<BiakShell> {
  late final FocusNode _focusNode;
  late final MdiWindowController _mdiController;
  int _selectedIndex = 0;
  int? _trialDaysRemaining;
  String? _businessId;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _mdiController = MdiWindowController();
    _checkTrialStatus();
    _loadBusiness();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _mdiController.dispose();
    super.dispose();
  }

  Future<void> _checkTrialStatus() async {
    final license = sl<LicenseManager>();
    final status = await license.checkStatus();
    if (status == LicenseStatus.trial) {
      final days = await license.trialDaysRemaining();
      if (mounted) setState(() => _trialDaysRemaining = days);
    }
  }

  Future<void> _loadBusiness() async {
    final biz = await sl<BusinessService>().getBusiness();
    if (biz != null && mounted) {
      setState(() => _businessId = biz.id);
      if (_mdiController.openWindows.isEmpty) {
        _onNavTap(0); // Open first tab (Customers) by default
      }
    }
  }

  void _onNavTap(int index) {
    setState(() => _selectedIndex = index);
    final route = _navItems[index].route;

    Widget content;
    switch (route) {
      // case 'quick': content = QuickScreen(businessId: _businessId!); break;
      case 'customers':
        content = CustomersScreen(businessId: _businessId!);
        break;
      case 'vendors':
        content = VendorsScreen(businessId: _businessId!);
        break;
      case 'items':
        content = ItemsScreen(businessId: _businessId!);
        break;
      case 'expenses':
        content = ExpensesScreen(businessId: _businessId!);
        break;
      case 'banking':
        content = BankingScreen(businessId: _businessId!);
        break;
      case 'cash-capital':
        content = CashCapitalScreen(businessId: _businessId!);
        break;
      case 'reports':
        content = ReportsScreen(businessId: _businessId!);
        break;
      case 'settings':
        content = SettingsScreen(businessId: _businessId!);
        break;
      default:
        return;
    }

    final wasOpen = _mdiController.isOpen(route);

    _mdiController.open(
      WindowEntry(
        id: route,
        title: _navItems[index].label,
        icon: _navItems[index].icon,
        content: content,
        initialSize: const Size(800, 600),
      ),
    );

    if (!wasOpen) {
      _mdiController.maximize(route);
    }
  }

  void _showCommandPalette() {
    if (_businessId != null) {
      CommandPalette.show(context, _businessId!);
    }
  }

  Widget _buildTopNav(BuildContext context) {
    final navList = ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      itemCount: _navItems.length,
      itemBuilder: (context, index) {
        final item = _navItems[index];
        final isSelected = index == _selectedIndex;

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Tooltip(
            message: item.label,
            child: InkWell(
              onTap: () => _onNavTap(index),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.secondary.withValues(alpha: 0.15)
                      : null,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.icon,
                      size: 20,
                      color: isSelected
                          ? AppColors.secondary
                          : AppColors.textInverse.withValues(alpha: 0.7),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: isSelected
                            ? AppColors.secondary
                            : AppColors.textInverse.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    final footer = Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: AppColors.secondary,
            child: const Text(
              'U',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textInverse,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Text(
            'User',
            style: TextStyle(fontSize: 12, color: AppColors.textInverse),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(width: 16),
          IconButton(
            icon: const Icon(
              Icons.exit_to_app,
              size: 18,
              color: AppColors.textInverse,
            ),
            tooltip: 'Exit / Logout',
            onPressed: () {
              // Desktop might not have a dashboard, but let's navigate to setup or something?
              // For now we do nothing or exit app.
            },
          ),
        ],
      ),
    );

    return Container(
      height: 80,
      color: AppColors.primary,
      child: Row(
        children: [
          // Logo Area
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              border: Border(
                right: BorderSide(color: AppColors.border, width: 0.5),
              ),
            ),
            child: Row(
              children: [
                const Text(
                  'bms',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textInverse,
                    letterSpacing: -0.5,
                  ),
                ),
                const Text(
                  '.',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.logoGreen,
                  ),
                ),
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'DESKTOP',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textInverse,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: navList),
          footer,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_businessId == null) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => PartiesCubit(businessId: _businessId!)..load(),
          lazy: false,
        ),
        BlocProvider(
          create: (_) => ItemsCubit(businessId: _businessId!)..load(),
          lazy: false,
        ),
        BlocProvider(
          create: (_) => BankAccountsCubit(businessId: _businessId!)..load(),
          lazy: false,
        ),
        BlocProvider(
          create: (_) => ExpenseCategoriesCubit(businessId: _businessId!)..load(),
          lazy: false,
        ),
      ],
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyK, control: true):
              _showCommandPalette,
          const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
              _showCommandPalette,
        },
        child: ChangeNotifierProvider<MdiWindowController>.value(
          value: _mdiController,
          child: Focus(
            autofocus: true,
            focusNode: _focusNode,
            child: Scaffold(
              backgroundColor: AppColors.background,
              body: Column(
                children: [
                  if (_trialDaysRemaining != null)
                    _TrialBanner(daysRemaining: _trialDaysRemaining!),
                  _buildTopNav(context),
                  Expanded(
                    child: MdiWorkspace(
                      controller: _mdiController,
                      theme: const MdiThemeData(
                        titleBarColor: AppColors.primary,
                        titleBarColorFocused: AppColors.primary,
                        titleTextStyle: TextStyle(
                          fontSize: 13,
                          color: AppColors.textInverse,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      menuBar: const MdiMenuBarConfig(
                        position: MenuBarPosition.bottom,
                        height: 48,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrialBanner extends StatelessWidget {
  const _TrialBanner({required this.daysRemaining});

  final int daysRemaining;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: daysRemaining <= 7 ? AppColors.warningBg : AppColors.infoBg,
        border: Border(
          bottom: BorderSide(
            color: daysRemaining <= 7 ? AppColors.warning : AppColors.info,
            width: 1,
          ),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            daysRemaining <= 7 ? Icons.warning_amber : Icons.info_outline,
            size: 16,
            color: daysRemaining <= 7 ? AppColors.warning : AppColors.info,
          ),
          const SizedBox(width: 8),
          Text(
            'Trial: $daysRemaining day${daysRemaining == 1 ? '' : 's'} remaining',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: daysRemaining <= 7 ? AppColors.warning : AppColors.info,
            ),
          ),
          const SizedBox(width: 16),
          TextButton(
            onPressed: () => context.push('/activate'),
            style: TextButton.styleFrom(
              foregroundColor: daysRemaining <= 7 ? AppColors.warning : AppColors.info,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: Size.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
                side: BorderSide(
                  color: (daysRemaining <= 7 ? AppColors.warning : AppColors.info)
                      .withValues(alpha: 0.3),
                ),
              ),
            ),
            child: const Text('Activate Now',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
