import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/budget.dart';
import '../models/category.dart';
import '../models/transaction_item.dart';
import '../models/wallet.dart';
import '../providers/finance_provider.dart';
import '../utils/app_colors.dart';
import '../utils/app_icons.dart';
import '../utils/currency_formatter.dart';
import '../utils/date_utils_vn.dart';
import '../utils/vietnamese_search.dart';
import '../widgets/confirm_dialogs.dart';
import '../widgets/empty_state.dart';
import '../widgets/transaction_tile.dart';
import 'add_edit_transaction_screen.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _subTabController;
  final _searchCtrl = TextEditingController();

  String _pieType = CategoryTypes.expense;
  int? _filterWalletId;
  String? _filterTxType;

  @override
  void initState() {
    super.initState();
    final initialSubTab = context.read<FinanceProvider>().reportSubTabIndex;
    _subTabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: initialSubTab,
    );
    _subTabController.addListener(() {
      if (!_subTabController.indexIsChanging) {
        context
            .read<FinanceProvider>()
            .setReportSubTabIndex(_subTabController.index);
      }
    });
  }

  @override
  void dispose() {
    _subTabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _selectPeriod(ReportPeriod period) async {
    final finance = context.read<FinanceProvider>();
    if (period == ReportPeriod.custom) {
      final now = DateTime.now();
      final initialRange = DateTimeRange(
        start: finance.customStart ?? DateTime(now.year, now.month, 1),
        end: finance.customEnd ?? now,
      );
      final DateTimeRange? picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
        initialDateRange: initialRange,
        locale: const Locale('vi', 'VN'),
      );
      if (picked == null) return;
      await finance.setReportPeriod(
        ReportPeriod.custom,
        customStart: picked.start,
        customEnd: picked.end,
      );
    } else {
      await finance.setReportPeriod(period);
    }
  }

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();

    // Sync TabController if provider changed sub-tab (e.g. Overview "Xem tất cả")
    if (_subTabController.index != finance.reportSubTabIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _subTabController.index != finance.reportSubTabIndex) {
          _subTabController.animateTo(finance.reportSubTabIndex);
        }
      });
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Báo cáo'),
        bottom: TabBar(
          controller: _subTabController,
          tabs: const <Tab>[
            Tab(text: 'Tổng hợp'),
            Tab(text: 'Sổ ghi chép'),
          ],
        ),
      ),
      body: Column(
        children: <Widget>[
          // Shared Period Filter Bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: ReportPeriod.values.map((p) {
                  final bool selected = finance.reportPeriod == p;
                  String label = p.label;
                  if (p == ReportPeriod.custom &&
                      selected &&
                      finance.customStart != null &&
                      finance.customEnd != null) {
                    label =
                        '${formatDateVn(finance.customStart!)} - ${formatDateVn(finance.customEnd!)}';
                  }
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: selected,
                      onSelected: (_) => _selectPeriod(p),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: TabBarView(
              controller: _subTabController,
              children: <Widget>[
                _SummaryReportTab(
                  pieType: _pieType,
                  onPieTypeChanged: (t) => setState(() => _pieType = t),
                ),
                _LedgerTab(
                  searchController: _searchCtrl,
                  filterWalletId: _filterWalletId,
                  filterTxType: _filterTxType,
                  onSearchChanged: () => setState(() {}),
                  onWalletChanged: (id) => setState(() => _filterWalletId = id),
                  onTxTypeChanged: (t) => setState(() => _filterTxType = t),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryReportTab extends StatelessWidget {
  const _SummaryReportTab({
    required this.pieType,
    required this.onPieTypeChanged,
  });

  final String pieType;
  final ValueChanged<String> onPieTypeChanged;

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final bool hasSummaryData =
        finance.reportIncome > 0 || finance.reportExpense > 0;
    final List<CategoryBreakdownItem> pieItems = pieType == CategoryTypes.expense
        ? finance.reportExpenseBreakdown
        : finance.reportIncomeBreakdown;

    if (!hasSummaryData) {
      return const EmptyState(
        icon: Icons.bar_chart_rounded,
        title: 'Chưa có dữ liệu trong kỳ',
        message:
            'Hãy thêm khoản thu hoặc chi để xem biểu đồ phân tích tài chính.',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 92),
      children: <Widget>[
        // Totals Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _ReportMetric(
                        label: 'Tổng Thu',
                        value: formatVnd(finance.reportIncome),
                        color: AppColors.income,
                      ),
                    ),
                    Expanded(
                      child: _ReportMetric(
                        label: 'Tổng Chi',
                        value: formatVnd(finance.reportExpense),
                        color: AppColors.expense,
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20),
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
                        formatVnd(
                          finance.reportNet,
                          showSign: finance.reportNet > 0,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: finance.reportNet >= 0
                              ? AppColors.income
                              : AppColors.expense,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Bar Chart Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  finance.reportPeriod == ReportPeriod.thisYear
                      ? 'Thu - Chi theo 12 tháng'
                      : 'So sánh Tổng Thu và Tổng Chi',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 220,
                  child: finance.reportPeriod == ReportPeriod.thisYear
                      ? _YearlyBarChart(series: finance.reportYearlySeries)
                      : _TwoBarChart(
                          income: finance.reportIncome,
                          expense: finance.reportExpense,
                        ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Pie Chart Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Tỷ trọng hạng mục',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<String>(
                        segments: const <ButtonSegment<String>>[
                          ButtonSegment<String>(
                            value: CategoryTypes.expense,
                            label: Text('Chi tiêu'),
                          ),
                          ButtonSegment<String>(
                            value: CategoryTypes.income,
                            label: Text('Thu nhập'),
                          ),
                        ],
                        selected: <String>{pieType},
                        onSelectionChanged: (set) => onPieTypeChanged(set.first),
                        showSelectedIcon: false,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (pieItems.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        pieType == CategoryTypes.expense
                            ? 'Chưa có khoản chi nào trong kỳ này.'
                            : 'Chưa có khoản thu nào trong kỳ này.',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  )
                else ...<Widget>[
                  SizedBox(
                    height: 180,
                    child: PieChart(
                      PieChartData(
                        sectionsSpace: 2,
                        centerSpaceRadius: 36,
                        sections: pieItems.map((item) {
                          return PieChartSectionData(
                            value: item.total.toDouble(),
                            color: Color(item.color),
                            radius: 44,
                            title: item.percent >= 8
                                ? '${item.percent.toStringAsFixed(0)}%'
                                : '',
                            titleStyle: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  ...pieItems.map((item) {
                    final color = Color(item.color);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              iconFromKey(item.icon),
                              color: color,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: <Widget>[
                              Text(
                                formatVnd(item.total),
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${item.percent.toStringAsFixed(1)}%',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ReportMetric extends StatelessWidget {
  const _ReportMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _TwoBarChart extends StatelessWidget {
  const _TwoBarChart({required this.income, required this.expense});

  final int income;
  final int expense;

  @override
  Widget build(BuildContext context) {
    final double maxY = math.max(income, expense).toDouble() * 1.2;
    return BarChart(
      BarChartData(
        maxY: maxY > 0 ? maxY : 100,
        alignment: BarChartAlignment.spaceAround,
        gridData: const FlGridData(show: true, drawVerticalLine: false),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => AppColors.textPrimary,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              return BarTooltipItem(
                formatVnd(rod.toY.round()),
                const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 48,
              getTitlesWidget: (val, meta) {
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    formatCompactVnd(val.round()),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (val, meta) {
                final String title = val.toInt() == 0 ? 'Thu' : 'Chi';
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: <BarChartGroupData>[
          BarChartGroupData(
            x: 0,
            barRods: <BarChartRodData>[
              BarChartRodData(
                toY: income.toDouble(),
                color: AppColors.income,
                width: 36,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
              ),
            ],
          ),
          BarChartGroupData(
            x: 1,
            barRods: <BarChartRodData>[
              BarChartRodData(
                toY: expense.toDouble(),
                color: AppColors.expense,
                width: 36,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _YearlyBarChart extends StatelessWidget {
  const _YearlyBarChart({required this.series});

  final List<({int month, int income, int expense})> series;

  @override
  Widget build(BuildContext context) {
    int maxVal = 0;
    for (final s in series) {
      if (s.income > maxVal) maxVal = s.income;
      if (s.expense > maxVal) maxVal = s.expense;
    }
    final double maxY = maxVal > 0 ? maxVal * 1.2 : 100;

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: math.max(constraints.maxWidth, 440),
            child: BarChart(
              BarChartData(
                maxY: maxY,
                gridData: const FlGridData(show: true, drawVerticalLine: false),
                borderData: FlBorderData(show: false),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.textPrimary,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      final String kind = rodIndex == 0 ? 'Thu' : 'Chi';
                      return BarTooltipItem(
                        'T${group.x} $kind: ${formatCompactVnd(rod.toY.round())}',
                        const TextStyle(color: Colors.white, fontSize: 11.5),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (val, meta) {
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(
                            formatCompactVnd(val.round()),
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (val, meta) {
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(
                            'T${val.toInt()}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: series.map((s) {
                  return BarChartGroupData(
                    x: s.month,
                    barsSpace: 2,
                    barRods: <BarChartRodData>[
                      BarChartRodData(
                        toY: s.income.toDouble(),
                        color: AppColors.income,
                        width: 7,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                      ),
                      BarChartRodData(
                        toY: s.expense.toDouble(),
                        color: AppColors.expense,
                        width: 7,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _LedgerTab extends StatelessWidget {
  const _LedgerTab({
    required this.searchController,
    required this.filterWalletId,
    required this.filterTxType,
    required this.onSearchChanged,
    required this.onWalletChanged,
    required this.onTxTypeChanged,
  });

  final TextEditingController searchController;
  final int? filterWalletId;
  final String? filterTxType;
  final VoidCallback onSearchChanged;
  final ValueChanged<int?> onWalletChanged;
  final ValueChanged<String?> onTxTypeChanged;

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();
    final List<WalletModel> wallets = finance.wallets;
    final int? safeWalletId =
        wallets.any((w) => w.id == filterWalletId) ? filterWalletId : null;
    final String query = searchController.text;

    final List<TransactionModel> filtered = finance.reportTransactions.where((tx) {
      if (safeWalletId != null &&
          tx.walletId != safeWalletId &&
          tx.toWalletId != safeWalletId) {
        return false;
      }
      if (filterTxType != null && tx.type != filterTxType) {
        return false;
      }
      if (query.trim().isNotEmpty) {
        final String haystack = <String>[
          tx.note,
          tx.categoryName ?? '',
          if (tx.isTransfer) 'Chuyển khoản ${tx.walletName ?? ''} ${tx.toWalletName ?? ''}',
          if (tx.isAdjustment) 'Điều chỉnh số dư',
        ].join(' ');
        if (!matchesVietnameseQuery(haystack, query)) {
          return false;
        }
      }
      return true;
    }).toList();

    final groups = _groupByDayWithTotals(filtered);

    return Column(
      children: <Widget>[
        // Search & Filter Controls
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            children: <Widget>[
              TextField(
                controller: searchController,
                onChanged: (_) => onSearchChanged(),
                decoration: InputDecoration(
                  hintText: 'Tìm theo ghi chú, hạng mục (không cần dấu)...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () {
                            searchController.clear();
                            onSearchChanged();
                          },
                        )
                      : null,
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      key: ValueKey<int?>(safeWalletId),
                      initialValue: safeWalletId,
                      isExpanded: true,
                      isDense: true,
                      decoration: const InputDecoration(
                        labelText: 'Ví',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                      ),
                      items: <DropdownMenuItem<int?>>[
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Tất cả ví'),
                        ),
                        ...wallets.map(
                          (w) => DropdownMenuItem<int?>(
                            value: w.id,
                            child: Text(w.name, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ],
                      onChanged: onWalletChanged,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String?>(
                      key: ValueKey<String?>(filterTxType),
                      initialValue: filterTxType,
                      isExpanded: true,
                      isDense: true,
                      decoration: const InputDecoration(
                        labelText: 'Loại',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                      ),
                      items: const <DropdownMenuItem<String?>>[
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Tất cả loại'),
                        ),
                        DropdownMenuItem<String?>(
                          value: TransactionTypes.expense,
                          child: Text('Chi tiền'),
                        ),
                        DropdownMenuItem<String?>(
                          value: TransactionTypes.income,
                          child: Text('Thu tiền'),
                        ),
                        DropdownMenuItem<String?>(
                          value: TransactionTypes.transfer,
                          child: Text('Chuyển khoản'),
                        ),
                      ],
                      onChanged: onTxTypeChanged,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: groups.isEmpty
              ? EmptyState(
                  icon: Icons.search_off_rounded,
                  title: finance.reportTransactions.isEmpty
                      ? 'Chưa có giao dịch trong kỳ'
                      : 'Không tìm thấy giao dịch',
                  message: finance.reportTransactions.isEmpty
                      ? 'Các ghi chép trong kỳ sẽ hiển thị tại đây.'
                      : 'Thử đổi từ khóa tìm kiếm hoặc bộ lọc khác.',
                  actionLabel: finance.reportTransactions.isNotEmpty &&
                          (query.isNotEmpty ||
                              safeWalletId != null ||
                              filterTxType != null)
                      ? 'Xóa bộ lọc'
                      : null,
                  onAction: () {
                    searchController.clear();
                    onSearchChanged();
                    onWalletChanged(null);
                    onTxTypeChanged(null);
                  },
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 92),
                  itemCount: groups.length,
                  itemBuilder: (ctx, index) {
                    final g = groups[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    formatDayGroupHeader(g.day),
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                if (g.income > 0) ...<Widget>[
                                  Text(
                                    '+${formatPlainNumber(g.income)}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.income,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                if (g.expense > 0)
                                  Text(
                                    '-${formatPlainNumber(g.expense)}',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.expense,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),
                          ...g.items.map(
                            (tx) => TransactionTile(
                              transaction: tx,
                              onTap: () => _handleTap(context, tx),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _handleTap(BuildContext context, TransactionModel tx) async {
    if (tx.isAdjustment) {
      final del = await showAdjustmentDetailDialog(context, transaction: tx);
      if (del && context.mounted && tx.id != null) {
        await context.read<FinanceProvider>().deleteTransaction(tx.id!);
      }
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AddEditTransactionScreen(existingTransaction: tx),
      ),
    );
  }

  List<({DateTime day, int income, int expense, List<TransactionModel> items})>
      _groupByDayWithTotals(List<TransactionModel> txs) {
    final Map<DateTime, List<TransactionModel>> map =
        <DateTime, List<TransactionModel>>{};
    for (final tx in txs) {
      final day = localDayOnlyFromMillis(tx.date);
      map.putIfAbsent(day, () => <TransactionModel>[]).add(tx);
    }
    return map.entries.map((e) {
      int inc = 0;
      int exp = 0;
      for (final tx in e.value) {
        if (!tx.isTransfer && !tx.isAdjustment) {
          if (tx.isIncome) inc += tx.amount;
          if (tx.isExpense) exp += tx.amount;
        }
      }
      return (day: e.key, income: inc, expense: exp, items: e.value);
    }).toList();
  }
}
