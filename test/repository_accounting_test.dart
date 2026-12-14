import 'package:flutter_test/flutter_test.dart';
import 'package:so_thu_chi/database/database_helper.dart';
import 'package:so_thu_chi/database/finance_repository.dart';
import 'package:so_thu_chi/models/backup_data.dart';
import 'package:so_thu_chi/models/category.dart';
import 'package:so_thu_chi/models/transaction_item.dart';
import 'package:so_thu_chi/providers/finance_provider.dart';
import 'package:so_thu_chi/utils/accounting_helpers.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late DatabaseHelper dbHelper;
  late FinanceRepository repo;

  setUp(() async {
    dbHelper = DatabaseHelper(
      databaseFactoryOverride: databaseFactoryFfi,
      dbPathOverride: inMemoryDatabasePath,
    );
    repo = FinanceRepository(dbHelper);
    await dbHelper.database;
  });

  tearDown(() async {
    await dbHelper.close();
  });

  test('Default seeding & SQL wallet balance across income, expense, transfer', () async {
    await repo.initializeOnboardingCashBalance(500000);
    var wallets = await repo.getWalletsWithBalances();
    expect(wallets.length, 2);
    final cashId = wallets[0].id!;
    final bankId = wallets[1].id!;
    expect(wallets[0].balance, 500000);
    expect(wallets[1].balance, 0);

    final expCats = await repo.getCategories(type: CategoryTypes.expense);
    final incCats = await repo.getCategories(type: CategoryTypes.income);
    expect(expCats.length, 10);
    expect(incCats.length, 6);

    final now = DateTime(2026, 12, 14, 10, 0).millisecondsSinceEpoch;

    // Income 2.000.000 into Bank
    final incTxId = await repo.insertTransaction(
      TransactionModel(
        type: TransactionTypes.income,
        amount: 2000000,
        walletId: bankId,
        categoryId: incCats.first.id,
        note: 'Lương',
        date: now,
        isAdjustment: false,
        createdAt: now,
      ),
    );

    // Expense 650.000 from Cash (drives Cash negative: 500k - 650k = -150k)
    final expTxId = await repo.insertTransaction(
      TransactionModel(
        type: TransactionTypes.expense,
        amount: 650000,
        walletId: cashId,
        categoryId: expCats.first.id,
        note: 'Ăn tối',
        date: now,
        isAdjustment: false,
        createdAt: now,
      ),
    );

    // Transfer 300.000 from Bank -> Cash
    await repo.insertTransaction(
      TransactionModel(
        type: TransactionTypes.transfer,
        amount: 300000,
        walletId: bankId,
        toWalletId: cashId,
        note: 'Rút tiền',
        date: now,
        isAdjustment: false,
        createdAt: now,
      ),
    );

    wallets = await repo.getWalletsWithBalances();
    expect(wallets[0].balance, 150000); // 500k - 650k + 300k
    expect(wallets[1].balance, 1700000); // 0 + 2M - 300k

    // Period totals ignore transfers
    final totals = await repo.getPeriodTotals();
    expect(totals.income, 2000000);
    expect(totals.expense, 650000);

    // Edit expense to 150.000 and delete income -> balances recompute accurately
    await repo.updateTransaction(
      TransactionModel(
        id: expTxId,
        type: TransactionTypes.expense,
        amount: 150000,
        walletId: cashId,
        categoryId: expCats.first.id,
        note: 'Ăn tối',
        date: now,
        isAdjustment: false,
        createdAt: now,
      ),
    );
    await repo.deleteTransaction(incTxId);

    wallets = await repo.getWalletsWithBalances();
    expect(wallets[0].balance, 650000); // 500k - 150k + 300k
    expect(wallets[1].balance, -300000); // 0 - 300k
  });

  test('Balance adjustment updates wallet balance but is excluded from reports & budgets', () async {
    await repo.initializeOnboardingCashBalance(100000);
    final wallets = await repo.getWalletsWithBalances();
    final cashId = wallets.first.id!;

    final adjId = await repo.adjustWalletBalance(
      walletId: cashId,
      actualBalance: 250000,
      now: DateTime(2026, 12, 14, 12, 0),
    );
    expect(adjId, isNotNull);

    final updated = await repo.getWalletWithBalance(cashId);
    expect(updated!.balance, 250000);

    // Excluded from totals & monthly expenses
    final totals = await repo.getPeriodTotals();
    expect(totals.income, 0);
    expect(totals.expense, 0);

    // Cannot edit adjustment transaction, can delete it
    final allTx = await repo.getTransactions();
    expect(allTx.length, 1);
    expect(allTx.first.isAdjustment, isTrue);

    await expectLater(
      repo.updateTransaction(allTx.first),
      throwsStateError,
    );

    await repo.deleteTransaction(adjId!);
    final afterDelete = await repo.getWalletWithBalance(cashId);
    expect(afterDelete!.balance, 100000);
  });

  test('Wallet deletion guard and cascade delete', () async {
    var wallets = await repo.getWalletsWithBalances();
    final cashId = wallets[0].id!;
    final bankId = wallets[1].id!;
    final now = DateTime.now().millisecondsSinceEpoch;

    await repo.insertTransaction(
      TransactionModel(
        type: TransactionTypes.transfer,
        amount: 100000,
        walletId: cashId,
        toWalletId: bankId,
        note: '',
        date: now,
        isAdjustment: false,
        createdAt: now,
      ),
    );

    expect(await repo.countTransactionsForWallet(bankId), 1);
    await repo.deleteWallet(bankId);

    wallets = await repo.getWalletsWithBalances();
    expect(wallets.length, 1);
    expect(await repo.getTransactions(), isEmpty);

    // Cannot delete last remaining wallet
    await expectLater(repo.deleteWallet(cashId), throwsStateError);
  });

  test('Category deletion moves transactions to Khác and deletes budget', () async {
    final wallets = await repo.getWalletsWithBalances();
    final expCats = await repo.getCategories(type: CategoryTypes.expense);
    final foodCat = expCats.firstWhere((c) => c.name == 'Ăn uống');
    final otherCat = expCats.firstWhere((c) => c.isProtectedOther);
    final now = DateTime.now().millisecondsSinceEpoch;

    await repo.insertTransaction(
      TransactionModel(
        type: TransactionTypes.expense,
        amount: 50000,
        walletId: wallets.first.id!,
        categoryId: foodCat.id,
        note: 'Bún bò',
        date: now,
        isAdjustment: false,
        createdAt: now,
      ),
    );
    await repo.upsertBudget(categoryId: foodCat.id, amount: 500000);

    // Cannot delete protected Khác
    await expectLater(repo.deleteCategory(otherCat.id!), throwsStateError);

    // Deleting Food moves tx to Khác and removes Food budget
    await repo.deleteCategory(foodCat.id!);
    final txs = await repo.getTransactions();
    expect(txs.first.categoryId, otherCat.id);
    expect(await repo.getBudgets(), isEmpty);
  });

  test('Backup export -> validate -> restore roundtrip preserves data', () async {
    await repo.initializeOnboardingCashBalance(1000000);
    final wallets = await repo.getWalletsWithBalances();
    final expCats = await repo.getCategories(type: CategoryTypes.expense);
    final now = DateTime(2026, 12, 14, 9, 0).millisecondsSinceEpoch;

    await repo.insertTransaction(
      TransactionModel(
        type: TransactionTypes.expense,
        amount: 200000,
        walletId: wallets.first.id!,
        categoryId: expCats.first.id,
        note: 'Siêu thị',
        date: now,
        isAdjustment: false,
        createdAt: now,
      ),
    );
    await repo.upsertBudget(categoryId: null, amount: 3000000);

    final exported = await repo.exportBackup(
      userName: 'Minh Anh',
      hideBalance: true,
    );
    final jsonStr = exported.toJsonString();

    // Wipe DB and restore from JSON
    await repo.resetAllData();
    expect(await repo.getTransactions(), isEmpty);

    final parsed = BackupData.parseAndValidate(jsonStr);
    await repo.restoreBackup(parsed);

    final restoredWallets = await repo.getWalletsWithBalances();
    expect(restoredWallets.first.balance, 800000);
    expect((await repo.getTransactions()).length, 1);
    expect((await repo.getBudgets()).length, 1);
    expect(evaluateBudgetStatus(spent: 2400000, limit: 3000000), BudgetStatus.warning);
  });

  test('getMonthlyTotalsForYear aggregates 12 months excluding transfers and adjustments', () async {
    final wallets = await repo.getWalletsWithBalances();
    final cashId = wallets[0].id!;
    final bankId = wallets[1].id!;
    final expCats = await repo.getCategories(type: CategoryTypes.expense);
    final incCats = await repo.getCategories(type: CategoryTypes.income);

    final jan = DateTime(2026, 1, 15, 10, 0).millisecondsSinceEpoch;
    final dec = DateTime(2026, 12, 5, 14, 0).millisecondsSinceEpoch;

    await repo.insertTransaction(
      TransactionModel(
        type: TransactionTypes.income,
        amount: 5000000,
        walletId: bankId,
        categoryId: incCats.first.id,
        note: 'Lương T1',
        date: jan,
        isAdjustment: false,
        createdAt: jan,
      ),
    );
    await repo.insertTransaction(
      TransactionModel(
        type: TransactionTypes.expense,
        amount: 1200000,
        walletId: cashId,
        categoryId: expCats.first.id,
        note: 'Chi T12',
        date: dec,
        isAdjustment: false,
        createdAt: dec,
      ),
    );
    // Transfer and adjustment must be excluded
    await repo.insertTransaction(
      TransactionModel(
        type: TransactionTypes.transfer,
        amount: 900000,
        walletId: bankId,
        toWalletId: cashId,
        note: '',
        date: dec,
        isAdjustment: false,
        createdAt: dec,
      ),
    );
    await repo.adjustWalletBalance(
      walletId: cashId,
      actualBalance: 9999999,
      now: DateTime(2026, 12, 10),
    );

    final series = await repo.getMonthlyTotalsForYear(2026);
    expect(series.length, 12);
    expect(series[0].month, 1);
    expect(series[0].income, 5000000);
    expect(series[0].expense, 0);
    expect(series[11].month, 12);
    expect(series[11].income, 0);
    expect(series[11].expense, 1200000);
  });

  test('Invalid backup JSON or broken FK is rejected and preserves existing data', () async {
    await repo.initializeOnboardingCashBalance(750000);

    // Wrong app id
    expect(
      () => BackupData.parseAndValidate('{"app":"other.app"}'),
      throwsA(isA<BackupValidationException>()),
    );

    // Broken FK in transaction
    final exported = await repo.exportBackup(userName: 'An', hideBalance: false);
    final badJson = exported.toJsonString().replaceFirst(
      '"budgets": []',
      '"budgets": [{"id": 1, "category_id": 99999, "amount": 500000}]',
    );
    expect(
      () => BackupData.parseAndValidate(badJson),
      throwsA(isA<BackupValidationException>()),
    );

    // Existing DB untouched
    final wallets = await repo.getWalletsWithBalances();
    expect(wallets.first.balance, 750000);
  });

  test('FinanceProvider.saveTransaction triggers budget warnings at >=80% and >100%', () async {
    final provider = FinanceProvider(repo);
    await provider.refreshAll();

    final cashId = provider.wallets.first.id!;
    final bankId = provider.wallets[1].id!;
    final foodCatId = provider.expenseCategories.first.id!;

    await provider.saveBudget(categoryId: null, amount: 1000000);
    await provider.saveBudget(categoryId: foodCatId, amount: 500000);

    final now = DateTime.now().millisecondsSinceEpoch;

    // 300k: 30% overall, 60% food -> no warning
    final w1 = await provider.saveTransaction(
      TransactionModel(
        type: TransactionTypes.expense,
        amount: 300000,
        walletId: cashId,
        categoryId: foodCatId,
        note: 'Ăn trưa',
        date: now,
        isAdjustment: false,
        createdAt: now,
      ),
    );
    expect(w1, isNull);

    // +100k = 400k: 40% overall, 80% food -> warning on food
    final w2 = await provider.saveTransaction(
      TransactionModel(
        type: TransactionTypes.expense,
        amount: 100000,
        walletId: cashId,
        categoryId: foodCatId,
        note: 'Cà phê',
        date: now,
        isAdjustment: false,
        createdAt: now,
      ),
    );
    expect(w2, isNotNull);
    expect(w2!, contains('80%'));

    // +700k = 1.1M: 110% overall, 220% food -> exceeded on both
    final w3 = await provider.saveTransaction(
      TransactionModel(
        type: TransactionTypes.expense,
        amount: 700000,
        walletId: cashId,
        categoryId: foodCatId,
        note: 'Tiệc',
        date: now,
        isAdjustment: false,
        createdAt: now,
      ),
    );
    expect(w3, isNotNull);
    expect(w3!, contains('đã vượt'));

    // Transfer does not trigger budget warning
    final wTransfer = await provider.saveTransaction(
      TransactionModel(
        type: TransactionTypes.transfer,
        amount: 500000,
        walletId: bankId,
        toWalletId: cashId,
        note: '',
        date: now,
        isAdjustment: false,
        createdAt: now,
      ),
    );
    expect(wTransfer, isNull);
  });
}
