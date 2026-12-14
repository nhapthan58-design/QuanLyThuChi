import 'package:flutter/foundation.dart';

import '../database/finance_repository.dart';
import '../models/backup_data.dart';
import '../models/budget.dart';
import '../models/category.dart';
import '../models/transaction_item.dart';
import '../models/wallet.dart';
import '../utils/accounting_helpers.dart';
import '../utils/date_utils_vn.dart';

class FinanceProvider extends ChangeNotifier {
  FinanceProvider(this._repository);

  final FinanceRepository _repository;

  bool _isLoading = false;
  String? _lastError;

  // Navigation state (so Overview "Xem tất cả" can jump to Reports -> Sổ ghi chép)
  int _selectedTabIndex = 0;
  int _reportSubTabIndex = 0;

  // Core data
  List<WalletModel> _wallets = <WalletModel>[];
  List<CategoryModel> _categories = <CategoryModel>[];

  // Overview data (current month)
  int _thisMonthIncome = 0;
  int _thisMonthExpense = 0;
  List<CategoryBreakdownItem> _thisMonthExpenseBreakdown =
      <CategoryBreakdownItem>[];
  List<TransactionModel> _recentTransactions = <TransactionModel>[];

  // Budgets (current month)
  List<BudgetProgress> _budgetProgressList = <BudgetProgress>[];

  // Reports
  ReportPeriod _reportPeriod = ReportPeriod.thisMonth;
  DateTime? _customStart;
  DateTime? _customEnd;
  int _reportIncome = 0;
  int _reportExpense = 0;
  List<({int month, int income, int expense})> _reportYearlySeries =
      <({int month, int income, int expense})>[];
  List<CategoryBreakdownItem> _reportExpenseBreakdown =
      <CategoryBreakdownItem>[];
  List<CategoryBreakdownItem> _reportIncomeBreakdown =
      <CategoryBreakdownItem>[];
  List<TransactionModel> _reportTransactions = <TransactionModel>[];

  // Getters
  bool get isLoading => _isLoading;
  String? get lastError => _lastError;
  int get selectedTabIndex => _selectedTabIndex;
  int get reportSubTabIndex => _reportSubTabIndex;

  List<WalletModel> get wallets => _wallets;
  int get totalBalance =>
      _wallets.fold<int>(0, (sum, w) => sum + w.balance);

  List<CategoryModel> get categories => _categories;
  List<CategoryModel> get expenseCategories => _categories
      .where((c) => c.type == CategoryTypes.expense)
      .toList();
  List<CategoryModel> get incomeCategories => _categories
      .where((c) => c.type == CategoryTypes.income)
      .toList();

  int get thisMonthIncome => _thisMonthIncome;
  int get thisMonthExpense => _thisMonthExpense;
  int get thisMonthNet => _thisMonthIncome - _thisMonthExpense;
  List<CategoryBreakdownItem> get thisMonthExpenseBreakdown =>
      _thisMonthExpenseBreakdown;
  List<TransactionModel> get recentTransactions => _recentTransactions;

  List<BudgetProgress> get budgetProgressList => _budgetProgressList;

  ReportPeriod get reportPeriod => _reportPeriod;
  DateTime? get customStart => _customStart;
  DateTime? get customEnd => _customEnd;
  int get reportIncome => _reportIncome;
  int get reportExpense => _reportExpense;
  int get reportNet => _reportIncome - _reportExpense;
  List<({int month, int income, int expense})> get reportYearlySeries =>
      _reportYearlySeries;
  List<CategoryBreakdownItem> get reportExpenseBreakdown =>
      _reportExpenseBreakdown;
  List<CategoryBreakdownItem> get reportIncomeBreakdown =>
      _reportIncomeBreakdown;
  List<TransactionModel> get reportTransactions => _reportTransactions;

  void setTabIndex(int index) {
    if (_selectedTabIndex == index) return;
    _selectedTabIndex = index;
    notifyListeners();
  }

  void setReportSubTabIndex(int index) {
    if (_reportSubTabIndex == index) return;
    _reportSubTabIndex = index;
    notifyListeners();
  }

  void openAllTransactionsInReports() {
    _selectedTabIndex = 2; // Reports tab
    _reportSubTabIndex = 1; // Sổ ghi chép sub-tab
    notifyListeners();
  }

  Future<void> setReportPeriod(
    ReportPeriod period, {
    DateTime? customStart,
    DateTime? customEnd,
  }) async {
    _reportPeriod = period;
    if (period == ReportPeriod.custom) {
      _customStart = customStart ?? _customStart ?? DateTime.now();
      _customEnd = customEnd ?? _customEnd ?? DateTime.now();
    }
    await _loadReportData();
    notifyListeners();
  }

  Future<void> refreshAll() async {
    _isLoading = true;
    _lastError = null;
    try {
      final now = DateTime.now();
      final monthRange = currentMonthRange(now: now);

      _wallets = await _repository.getWalletsWithBalances();
      _categories = await _repository.getCategories();

      final monthTotals = await _repository.getPeriodTotals(
        start: monthRange.start,
        endExclusive: monthRange.endExclusive,
      );
      _thisMonthIncome = monthTotals.income;
      _thisMonthExpense = monthTotals.expense;

      _thisMonthExpenseBreakdown = await _repository.getCategoryBreakdown(
        type: CategoryTypes.expense,
        start: monthRange.start,
        endExclusive: monthRange.endExclusive,
      );
      _recentTransactions = await _repository.getTransactions(limit: 8);

      await _loadBudgets(now: now);
      await _loadReportData(now: now);
    } catch (e) {
      _lastError = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadBudgets({DateTime? now}) async {
    final List<BudgetModel> budgets = await _repository.getBudgets();
    if (budgets.isEmpty) {
      _budgetProgressList = <BudgetProgress>[];
      return;
    }
    final monthExpenses = await _repository.getCurrentMonthExpenseTotals(
      now: now,
    );
    final Map<int, CategoryModel> catMap = <int, CategoryModel>{
      for (final c in _categories)
        if (c.id != null) c.id!: c,
    };

    _budgetProgressList = budgets.map((b) {
      final int spent = b.isOverall
          ? monthExpenses.totalExpense
          : (monthExpenses.byCategory[b.categoryId] ?? 0);
      final int remaining = b.amount - spent;
      final double percent = b.amount > 0 ? (spent * 100.0) / b.amount : 0.0;
      final BudgetStatus status = evaluateBudgetStatus(
        spent: spent,
        limit: b.amount,
      );
      return BudgetProgress(
        budget: b,
        category: b.categoryId != null ? catMap[b.categoryId!] : null,
        spent: spent,
        remaining: remaining,
        percent: percent,
        status: status,
      );
    }).toList();
  }

  Future<void> _loadReportData({DateTime? now}) async {
    final ref = now ?? DateTime.now();
    final range = computePeriodRange(
      _reportPeriod,
      now: ref,
      customStart: _customStart,
      customEnd: _customEnd,
    );

    final totals = await _repository.getPeriodTotals(
      start: range.start,
      endExclusive: range.endExclusive,
    );
    _reportIncome = totals.income;
    _reportExpense = totals.expense;

    if (_reportPeriod == ReportPeriod.thisYear) {
      _reportYearlySeries = await _repository.getMonthlyTotalsForYear(ref.year);
    } else {
      _reportYearlySeries = <({int month, int income, int expense})>[];
    }

    _reportExpenseBreakdown = await _repository.getCategoryBreakdown(
      type: CategoryTypes.expense,
      start: range.start,
      endExclusive: range.endExclusive,
    );
    _reportIncomeBreakdown = await _repository.getCategoryBreakdown(
      type: CategoryTypes.income,
      start: range.start,
      endExclusive: range.endExclusive,
    );
    _reportTransactions = await _repository.getTransactions(
      start: range.start,
      endExclusive: range.endExclusive,
    );
  }

  // ---------------------------------------------------------------------------
  // MUTATIONS
  // ---------------------------------------------------------------------------

  Future<void> initializeOnboardingCashBalance(int initialCashBalance) async {
    await _repository.initializeOnboardingCashBalance(initialCashBalance);
    await refreshAll();
  }

  Future<int> addWallet({
    required String name,
    required String type,
    required String icon,
    required int color,
    required int initialBalance,
  }) async {
    final id = await _repository.insertWallet(
      name: name,
      type: type,
      icon: icon,
      color: color,
      initialBalance: initialBalance,
    );
    await refreshAll();
    return id;
  }

  Future<void> updateWallet(WalletModel wallet) async {
    await _repository.updateWallet(wallet);
    await refreshAll();
  }

  Future<int> countTransactionsForWallet(int walletId) {
    return _repository.countTransactionsForWallet(walletId);
  }

  Future<void> deleteWallet(int walletId) async {
    await _repository.deleteWallet(walletId);
    await refreshAll();
  }

  Future<bool> adjustWalletBalance({
    required int walletId,
    required int actualBalance,
  }) async {
    final id = await _repository.adjustWalletBalance(
      walletId: walletId,
      actualBalance: actualBalance,
    );
    await refreshAll();
    return id != null;
  }

  Future<List<TransactionModel>> getWalletTransactions(int walletId) {
    return _repository.getTransactions(walletId: walletId);
  }

  Future<int> addCategory({
    required String name,
    required String type,
    required String icon,
    required int color,
  }) async {
    final id = await _repository.insertCategory(
      name: name,
      type: type,
      icon: icon,
      color: color,
    );
    await refreshAll();
    return id;
  }

  Future<void> updateCategory(CategoryModel category) async {
    await _repository.updateCategory(category);
    await refreshAll();
  }

  Future<void> deleteCategory(int categoryId) async {
    await _repository.deleteCategory(categoryId);
    await refreshAll();
  }

  /// Saves (inserts or updates) a transaction and refreshes all state.
  /// Returns a Vietnamese budget warning message if saving an expense in the current month
  /// causes the overall monthly budget or the category's budget to reach >= 80% or > 100%.
  Future<String?> saveTransaction(TransactionModel tx) async {
    if (tx.id == null) {
      await _repository.insertTransaction(tx);
    } else {
      await _repository.updateTransaction(tx);
    }
    await refreshAll();

    if (tx.type == TransactionTypes.expense && !tx.isAdjustment) {
      final now = DateTime.now();
      final monthRange = currentMonthRange(now: now);
      final int txMillis = tx.date;
      if (txMillis >= monthRange.startMillis! &&
          txMillis < monthRange.endExclusiveMillis!) {
        return _buildBudgetWarningForCategory(tx.categoryId);
      }
    }
    return null;
  }

  String? _buildBudgetWarningForCategory(int? categoryId) {
    final List<String> exceeded = <String>[];
    final List<String> warnings = <String>[];

    for (final bp in _budgetProgressList) {
      final bool isRelevant =
          bp.budget.isOverall || bp.budget.categoryId == categoryId;
      if (!isRelevant) continue;
      final String label = bp.budget.isOverall
          ? 'Hạn mức tổng tháng'
          : 'Hạn mức ${bp.category?.name ?? 'hạng mục'}';
      final String pct = bp.percent.toStringAsFixed(0);
      if (bp.status == BudgetStatus.exceeded) {
        exceeded.add('$label đã vượt $pct%');
      } else if (bp.status == BudgetStatus.warning) {
        warnings.add('$label đã đạt $pct%');
      }
    }

    if (exceeded.isEmpty && warnings.isEmpty) return null;
    final List<String> parts = <String>[...exceeded, ...warnings];
    return 'Cảnh báo: ${parts.join('; ')}.';
  }

  Future<void> deleteTransaction(int id) async {
    await _repository.deleteTransaction(id);
    await refreshAll();
  }

  Future<void> saveBudget({int? categoryId, required int amount}) async {
    await _repository.upsertBudget(categoryId: categoryId, amount: amount);
    await refreshAll();
  }

  Future<void> deleteBudget(int id) async {
    await _repository.deleteBudget(id);
    await refreshAll();
  }

  Future<BackupData> exportBackup({
    required String userName,
    required bool hideBalance,
  }) {
    return _repository.exportBackup(
      userName: userName,
      hideBalance: hideBalance,
    );
  }

  Future<void> restoreBackup(BackupData data) async {
    await _repository.restoreBackup(data);
    await refreshAll();
  }

  Future<void> resetAllData() async {
    await _repository.resetAllData();
    await refreshAll();
  }
}
