enum BudgetStatus {
  normal,
  warning,
  exceeded,
}

/// Computes wallet balance from initial balance and transaction aggregates.
/// Note: [totalIncome] and [totalExpense] include balance adjustment transactions (`is_adjustment = 1`).
int computeWalletBalance({
  required int initialBalance,
  required int totalIncome,
  required int totalExpense,
  required int totalTransferIn,
  required int totalTransferOut,
}) {
  return initialBalance +
      totalIncome -
      totalExpense +
      totalTransferIn -
      totalTransferOut;
}

/// Computes the adjustment transaction `(type, amount)` needed so a wallet's
/// balance matches [actualBalance]. Returns `null` if no adjustment is needed.
({String type, int amount})? computeBalanceAdjustment({
  required int currentBalance,
  required int actualBalance,
}) {
  final int diff = actualBalance - currentBalance;
  if (diff == 0) return null;
  if (diff > 0) {
    return (type: 'income', amount: diff);
  }
  return (type: 'expense', amount: -diff);
}

/// Evaluates budget status using exact integer arithmetic:
/// - `> 100%` (`spent > limit`) -> [BudgetStatus.exceeded]
/// - `>= 80%` (`spent * 100 >= limit * 80`) -> [BudgetStatus.warning]
/// - otherwise -> [BudgetStatus.normal]
BudgetStatus evaluateBudgetStatus({
  required int spent,
  required int limit,
}) {
  if (limit <= 0) return BudgetStatus.exceeded;
  if (spent > limit) return BudgetStatus.exceeded;
  if (spent * 100 >= limit * 80) return BudgetStatus.warning;
  return BudgetStatus.normal;
}
