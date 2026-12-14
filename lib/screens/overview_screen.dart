import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/budget.dart';
import '../models/transaction_item.dart';
import '../providers/finance_provider.dart';
import '../providers/settings_provider.dart';
import '../utils/app_colors.dart';
import '../utils/currency_formatter.dart';
import '../widgets/confirm_dialogs.dart';
import '../widgets/empty_state.dart';
import '../widgets/transaction_tile.dart';
import 'add_edit_transaction_screen.dart';

class OverviewScreen extends StatelessWidget {
  const OverviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final finance = context.watch<FinanceProvider>();
    final bool hideBalance = settings.hideBalance;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: finance.refreshAll,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
            children: <Widget>[
              // Greeting Header
              Text(
                'Xin chào, ${settings.userName}',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              // Total Balance Card
              _TotalBalanceCard(
                totalBalance: finance.totalBalance,
                hideBalance: hideBalance,
                onToggleHide: settings.toggleHideBalance,
              ),
              const SizedBox(height: 14),

              // Monthly Income / Expense Summary Card
              _MonthlySummaryCard(
                income: finance.thisMonthIncome,
                expense: finance.thisMonthExpense,
                net: finance.thisMonthNet,
              ),
              const SizedBox(height: 14),

              // Top 4 Expense Breakdown Card
              _SpendingStructureCard(
                breakdown: finance.thisMonthExpenseBreakdown,
                totalExpense: finance.thisMonthExpense,
              ),
              const SizedBox(height: 14),

              // Recent Transactions Card
              _RecentTransactionsCard(
                transactions: finance.recentTransactions,
                onViewAll: finance.openAllTransactionsInReports,
                onTapTransaction: (tx) => _handleTransactionTap(context, tx),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleTransactionTap(
    BuildContext context,
    TransactionModel tx,
  ) async {
    if (tx.isAdjustment) {
      final bool delete =
          await showAdjustmentDetailDialog(context, transaction: tx);
      if (delete && context.mounted && tx.id != null) {
        await context.read<FinanceProvider>().deleteTransaction(tx.id!);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đã xóa giao dịch điều chỉnh.')),
          );
        }
      }
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddEditTransactionScreen(existingTransaction: tx),
      ),
    );
  }
}

class _TotalBalanceCard extends StatelessWidget {
  const _TotalBalanceCard({
    required this.totalBalance,
    required this.hideBalance,
    required this.onToggleHide,
  });

  final int totalBalance;
  final bool hideBalance;
  final VoidCallback onToggleHide;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[AppColors.primary, Color(0xFF0052CC)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  'Tổng số dư',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.white70,
                  ),
                ),
              ),
              InkWell(
                onTap: onToggleHide,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    hideBalance
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatVnd(totalBalance, hidden: hideBalance),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthlySummaryCard extends StatelessWidget {
  const _MonthlySummaryCard({
    required this.income,
    required this.expense,
    required this.net,
  });

  final int income;
  final int expense;
  final int net;

  @override
  Widget build(BuildContext context) {
    final int totalFlow = income + expense;
    final double incomeRatio = totalFlow > 0 ? income / totalFlow : 0.0;
    final double expenseRatio = totalFlow > 0 ? expense / totalFlow : 0.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Tình hình thu chi tháng này',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: _SummaryMetric(
                    label: 'Tổng Thu',
                    value: formatVnd(income),
                    color: AppColors.income,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SummaryMetric(
                    label: 'Tổng Chi',
                    value: formatVnd(expense),
                    color: AppColors.expense,
                    alignEnd: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Visual Thu : Chi ratio bar (grey when no data)
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(
                height: 10,
                child: totalFlow == 0
                    ? Container(color: AppColors.neutralMuted)
                    : Row(
                        children: <Widget>[
                          if (income > 0)
                            Expanded(
                              flex: (incomeRatio * 1000).round().clamp(1, 1000),
                              child: Container(color: AppColors.income),
                            ),
                          if (expense > 0)
                            Expanded(
                              flex: (expenseRatio * 1000).round().clamp(1, 1000),
                              child: Container(color: AppColors.expense),
                            ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                const Text(
                  'Chênh lệch (Thu - Chi)',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                Flexible(
                  child: Text(
                    formatVnd(net, showSign: net > 0),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: net >= 0 ? AppColors.income : AppColors.expense,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    required this.color,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final Color color;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignEnd ? Alignment.centerRight : Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _SpendingStructureCard extends StatelessWidget {
  const _SpendingStructureCard({
    required this.breakdown,
    required this.totalExpense,
  });

  final List<CategoryBreakdownItem> breakdown;
  final int totalExpense;

  @override
  Widget build(BuildContext context) {
    final List<CategoryBreakdownItem> top4 = breakdown.take(4).toList();
    final int top4Sum = top4.fold<int>(0, (sum, item) => sum + item.total);
    final int othersSum = (totalExpense - top4Sum).clamp(0, totalExpense);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text(
              'Cơ cấu chi tiêu tháng này',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            if (top4.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    'Chưa có khoản chi nào trong tháng này.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              )
            else
              Row(
                children: <Widget>[
                  SizedBox(
                    width: 108,
                    height: 108,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 24,
                        sections: <PieChartSectionData>[
                          for (final item in top4)
                            PieChartSectionData(
                              value: item.total.toDouble(),
                              color: Color(item.color),
                              radius: 26,
                              showTitle: false,
                            ),
                          if (othersSum > 0)
                            PieChartSectionData(
                              value: othersSum.toDouble(),
                              color: AppColors.neutralMuted,
                              radius: 26,
                              showTitle: false,
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      children: top4.map((item) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: Color(item.color),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  item.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${item.percent.toStringAsFixed(1)}%',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _RecentTransactionsCard extends StatelessWidget {
  const _RecentTransactionsCard({
    required this.transactions,
    required this.onViewAll,
    required this.onTapTransaction,
  });

  final List<TransactionModel> transactions;
  final VoidCallback onViewAll;
  final ValueChanged<TransactionModel> onTapTransaction;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Ghi chép gần đây',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onViewAll,
                  child: const Text('Xem tất cả'),
                ),
              ],
            ),
            if (transactions.isEmpty)
              EmptyState(
                icon: Icons.receipt_long_rounded,
                title: 'Chưa có ghi chép nào',
                message: 'Nhấn nút + ở giữa để thêm khoản thu hoặc chi đầu tiên.',
                actionLabel: 'Thêm ghi chép',
                onAction: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AddEditTransactionScreen(),
                    ),
                  );
                },
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: transactions.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, indent: 66),
                itemBuilder: (ctx, index) {
                  final tx = transactions[index];
                  return TransactionTile(
                    transaction: tx,
                    onTap: () => onTapTransaction(tx),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
