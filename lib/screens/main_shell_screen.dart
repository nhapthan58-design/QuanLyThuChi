import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/finance_provider.dart';
import '../utils/app_colors.dart';
import 'add_edit_transaction_screen.dart';
import 'more_screen.dart';
import 'overview_screen.dart';
import 'reports_screen.dart';
import 'wallets_screen.dart';

class MainShellScreen extends StatelessWidget {
  const MainShellScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final int currentIndex = context.select<FinanceProvider, int>(
      (p) => p.selectedTabIndex,
    );

    return Scaffold(
      body: IndexedStack(
        index: currentIndex,
        children: const <Widget>[
          OverviewScreen(),
          WalletsScreen(),
          ReportsScreen(),
          MoreScreen(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const AddEditTransactionScreen(),
            ),
          );
        },
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 4,
        shape: const CircleBorder(),
        tooltip: 'Ghi chép nhanh',
        child: const Icon(Icons.add_rounded, size: 30),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        color: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 8,
        shape: const CircularNotchedRectangle(),
        notchMargin: 7,
        padding: EdgeInsets.zero,
        height: 64,
        child: Row(
          children: <Widget>[
            _NavItem(
              icon: Icons.dashboard_rounded,
              label: 'Tổng quan',
              selected: currentIndex == 0,
              onTap: () => context.read<FinanceProvider>().setTabIndex(0),
            ),
            _NavItem(
              icon: Icons.account_balance_wallet_rounded,
              label: 'Tài khoản',
              selected: currentIndex == 1,
              onTap: () => context.read<FinanceProvider>().setTabIndex(1),
            ),
            const SizedBox(width: 56), // Space for center '+' FAB
            _NavItem(
              icon: Icons.bar_chart_rounded,
              label: 'Báo cáo',
              selected: currentIndex == 2,
              onTap: () => context.read<FinanceProvider>().setTabIndex(2),
            ),
            _NavItem(
              icon: Icons.grid_view_rounded,
              label: 'Khác',
              selected: currentIndex == 3,
              onTap: () => context.read<FinanceProvider>().setTabIndex(3),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color =
        selected ? AppColors.primary : AppColors.textSecondary;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, color: color, size: 23),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
