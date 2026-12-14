import 'package:sqflite/sqflite.dart';

import '../models/backup_data.dart';
import '../models/budget.dart';
import '../models/category.dart';
import '../models/transaction_item.dart';
import '../models/wallet.dart';
import '../utils/accounting_helpers.dart';
import '../utils/currency_formatter.dart';
import '../utils/date_utils_vn.dart';
import 'database_helper.dart';

class FinanceRepository {
  FinanceRepository(this._dbHelper);

  final DatabaseHelper _dbHelper;

  Future<Database> get _db => _dbHelper.database;

  // ---------------------------------------------------------------------------
  // WALLETS & SQL BALANCE
  // ---------------------------------------------------------------------------

  static const String _walletWithBalanceSql = '''
    SELECT
      w.id,
      w.name,
      w.type,
      w.icon,
      w.color,
      w.initial_balance,
      w.sort_order,
      w.created_at,
      (
        w.initial_balance
        + COALESCE((
            SELECT SUM(t.amount)
            FROM transactions t
            WHERE t.wallet_id = w.id AND t.type = 'income'
          ), 0)
        - COALESCE((
            SELECT SUM(t.amount)
            FROM transactions t
            WHERE t.wallet_id = w.id AND t.type = 'expense'
          ), 0)
        + COALESCE((
            SELECT SUM(t.amount)
            FROM transactions t
            WHERE t.to_wallet_id = w.id AND t.type = 'transfer'
          ), 0)
        - COALESCE((
            SELECT SUM(t.amount)
            FROM transactions t
            WHERE t.wallet_id = w.id AND t.type = 'transfer'
          ), 0)
      ) AS balance
    FROM wallets w
  ''';

  Future<List<WalletModel>> getWalletsWithBalances() async {
    final db = await _db;
    final rows = await db.rawQuery(
      '$_walletWithBalanceSql ORDER BY w.sort_order ASC, w.id ASC',
    );
    return rows.map(WalletModel.fromDbMap).toList();
  }

  Future<WalletModel?> getWalletWithBalance(int walletId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '$_walletWithBalanceSql WHERE w.id = ?',
      <Object?>[walletId],
    );
    if (rows.isEmpty) return null;
    return WalletModel.fromDbMap(rows.first);
  }

  Future<int> _getWalletBalanceInTx(Transaction txn, int walletId) async {
    final rows = await txn.rawQuery(
      '$_walletWithBalanceSql WHERE w.id = ?',
      <Object?>[walletId],
    );
    if (rows.isEmpty) {
      throw StateError('Không tìm thấy ví.');
    }
    return (rows.first['balance'] as num).toInt();
  }

  Future<void> initializeOnboardingCashBalance(int initialCashBalance) async {
    if (initialCashBalance < 0 || initialCashBalance > kMaxTransactionAmount) {
      throw ArgumentError('Số dư ban đầu không hợp lệ.');
    }
    final db = await _db;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'wallets',
        orderBy: 'sort_order ASC, id ASC',
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final int cashId = (rows.first['id'] as num).toInt();
        await txn.update(
          'wallets',
          <String, Object?>{'initial_balance': initialCashBalance},
          where: 'id = ?',
          whereArgs: <Object?>[cashId],
        );
      }
    });
  }

  Future<int> countTransactionsForWallet(int walletId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      'SELECT COUNT(*) AS cnt FROM transactions WHERE wallet_id = ? OR to_wallet_id = ?',
      <Object?>[walletId, walletId],
    );
    return (rows.first['cnt'] as num).toInt();
  }

  Future<int> insertWallet({
    required String name,
    required String type,
    required String icon,
    required int color,
    required int initialBalance,
  }) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Tên ví không được để trống.');
    }
    if (initialBalance < 0 || initialBalance > kMaxTransactionAmount) {
      throw ArgumentError('Số dư ban đầu không hợp lệ.');
    }
    final db = await _db;
    return db.transaction((txn) async {
      final existing = await txn.query(
        'wallets',
        where: 'LOWER(TRIM(name)) = LOWER(?)',
        whereArgs: <Object?>[trimmed],
      );
      if (existing.isNotEmpty) {
        throw StateError('Tên ví đã tồn tại.');
      }
      final maxOrderRows = await txn.rawQuery(
        'SELECT COALESCE(MAX(sort_order), -1) AS max_order FROM wallets',
      );
      final int nextOrder = (maxOrderRows.first['max_order'] as num).toInt() + 1;
      return txn.insert(
        'wallets',
        WalletModel(
          name: trimmed,
          type: type,
          icon: icon,
          color: color,
          initialBalance: initialBalance,
          sortOrder: nextOrder,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ).toDbMap(),
      );
    });
  }

  Future<void> updateWallet(WalletModel wallet) async {
    final int? id = wallet.id;
    if (id == null) throw ArgumentError('Thiếu mã ví.');
    final String trimmed = wallet.name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Tên ví không được để trống.');
    }
    if (wallet.initialBalance < 0 ||
        wallet.initialBalance > kMaxTransactionAmount) {
      throw ArgumentError('Số dư ban đầu không hợp lệ.');
    }
    final db = await _db;
    await db.transaction((txn) async {
      final dup = await txn.query(
        'wallets',
        where: 'LOWER(TRIM(name)) = LOWER(?) AND id != ?',
        whereArgs: <Object?>[trimmed, id],
      );
      if (dup.isNotEmpty) {
        throw StateError('Tên ví đã tồn tại.');
      }
      await txn.update(
        'wallets',
        <String, Object?>{
          'name': trimmed,
          'type': wallet.type,
          'icon': wallet.icon,
          'color': wallet.color,
          'initial_balance': wallet.initialBalance,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    });
  }

  Future<void> deleteWallet(int walletId) async {
    final db = await _db;
    await db.transaction((txn) async {
      final countRows = await txn.rawQuery(
        'SELECT COUNT(*) AS cnt FROM wallets',
      );
      final int totalWallets = (countRows.first['cnt'] as num).toInt();
      if (totalWallets <= 1) {
        throw StateError('Luôn phải có ít nhất 1 ví.');
      }
      await txn.delete(
        'transactions',
        where: 'wallet_id = ? OR to_wallet_id = ?',
        whereArgs: <Object?>[walletId, walletId],
      );
      await txn.delete(
        'wallets',
        where: 'id = ?',
        whereArgs: <Object?>[walletId],
      );
    });
  }

  /// Creates an adjustment transaction (`is_adjustment = 1`, `category_id = null`)
  /// so the wallet's SQL-computed balance matches [actualBalance].
  Future<int?> adjustWalletBalance({
    required int walletId,
    required int actualBalance,
    DateTime? now,
  }) async {
    final db = await _db;
    return db.transaction((txn) async {
      final int currentBalance = await _getWalletBalanceInTx(txn, walletId);
      final adj = computeBalanceAdjustment(
        currentBalance: currentBalance,
        actualBalance: actualBalance,
      );
      if (adj == null) return null;
      if (adj.amount > kMaxTransactionAmount) {
        throw ArgumentError('Số tiền điều chỉnh vượt quá giới hạn 12 chữ số.');
      }
      final int ts = (now ?? DateTime.now()).millisecondsSinceEpoch;
      return txn.insert(
        'transactions',
        TransactionModel(
          type: adj.type,
          amount: adj.amount,
          walletId: walletId,
          toWalletId: null,
          categoryId: null,
          note: 'Điều chỉnh số dư',
          date: ts,
          isAdjustment: true,
          createdAt: ts,
        ).toDbMap(),
      );
    });
  }

  // ---------------------------------------------------------------------------
  // CATEGORIES
  // ---------------------------------------------------------------------------

  Future<List<CategoryModel>> getCategories({String? type}) async {
    final db = await _db;
    final rows = await db.query(
      'categories',
      where: type != null ? 'type = ?' : null,
      whereArgs: type != null ? <Object?>[type] : null,
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(CategoryModel.fromDbMap).toList();
  }

  Future<int> insertCategory({
    required String name,
    required String type,
    required String icon,
    required int color,
  }) async {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Tên hạng mục không được để trống.');
    }
    final db = await _db;
    return db.transaction((txn) async {
      final dup = await txn.query(
        'categories',
        where: 'type = ? AND LOWER(TRIM(name)) = LOWER(?)',
        whereArgs: <Object?>[type, trimmed],
      );
      if (dup.isNotEmpty) {
        throw StateError('Hạng mục đã tồn tại.');
      }
      final maxOrderRows = await txn.rawQuery(
        'SELECT COALESCE(MAX(sort_order), -1) AS max_order FROM categories WHERE type = ?',
        <Object?>[type],
      );
      final int nextOrder = (maxOrderRows.first['max_order'] as num).toInt() + 1;
      return txn.insert(
        'categories',
        CategoryModel(
          name: trimmed,
          type: type,
          icon: icon,
          color: color,
          isDefault: false,
          sortOrder: nextOrder,
        ).toDbMap(),
      );
    });
  }

  Future<void> updateCategory(CategoryModel category) async {
    final int? id = category.id;
    if (id == null) throw ArgumentError('Thiếu mã hạng mục.');
    final String trimmed = category.name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('Tên hạng mục không được để trống.');
    }
    final db = await _db;
    await db.transaction((txn) async {
      final existingRows = await txn.query(
        'categories',
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      if (existingRows.isEmpty) {
        throw StateError('Không tìm thấy hạng mục.');
      }
      final existing = CategoryModel.fromDbMap(existingRows.first);
      final String finalName = existing.isProtectedOther ? 'Khác' : trimmed;
      final dup = await txn.query(
        'categories',
        where: 'type = ? AND LOWER(TRIM(name)) = LOWER(?) AND id != ?',
        whereArgs: <Object?>[existing.type, finalName, id],
      );
      if (dup.isNotEmpty) {
        throw StateError('Hạng mục đã tồn tại.');
      }
      await txn.update(
        'categories',
        <String, Object?>{
          'name': finalName,
          'icon': category.icon,
          'color': category.color,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    });
  }

  /// Deletes a non-protected category: moves its transactions to same-type "Khác",
  /// deletes its budget, and deletes the category inside one transaction.
  Future<void> deleteCategory(int categoryId) async {
    final db = await _db;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'categories',
        where: 'id = ?',
        whereArgs: <Object?>[categoryId],
      );
      if (rows.isEmpty) {
        throw StateError('Không tìm thấy hạng mục.');
      }
      final target = CategoryModel.fromDbMap(rows.first);
      if (target.isProtectedOther) {
        throw StateError('Không thể xóa hạng mục "Khác" mặc định.');
      }
      final fallbackRows = await txn.query(
        'categories',
        where: 'type = ? AND is_default = 1 AND name = ?',
        whereArgs: <Object?>[target.type, 'Khác'],
        limit: 1,
      );
      if (fallbackRows.isEmpty) {
        throw StateError('Không tìm thấy hạng mục "Khác" mặc định.');
      }
      final int fallbackId = (fallbackRows.first['id'] as num).toInt();

      await txn.update(
        'transactions',
        <String, Object?>{'category_id': fallbackId},
        where: 'category_id = ?',
        whereArgs: <Object?>[categoryId],
      );
      await txn.delete(
        'budgets',
        where: 'category_id = ?',
        whereArgs: <Object?>[categoryId],
      );
      await txn.delete(
        'categories',
        where: 'id = ?',
        whereArgs: <Object?>[categoryId],
      );
    });
  }

  // ---------------------------------------------------------------------------
  // TRANSACTIONS
  // ---------------------------------------------------------------------------

  Future<int> insertTransaction(TransactionModel tx) async {
    _validateTransactionInput(tx);
    final db = await _db;
    return db.transaction((txn) async {
      return txn.insert('transactions', tx.toDbMap());
    });
  }

  Future<void> updateTransaction(TransactionModel tx) async {
    final int? id = tx.id;
    if (id == null) throw ArgumentError('Thiếu mã giao dịch.');
    if (tx.isAdjustment) {
      throw StateError('Không thể sửa giao dịch điều chỉnh số dư.');
    }
    _validateTransactionInput(tx);
    final db = await _db;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'transactions',
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
      if (rows.isEmpty) {
        throw StateError('Không tìm thấy giao dịch.');
      }
      final existing = TransactionModel.fromDbMap(rows.first);
      if (existing.isAdjustment) {
        throw StateError('Không thể sửa giao dịch điều chỉnh số dư.');
      }
      if (existing.type != tx.type) {
        throw StateError('Không thể đổi loại giao dịch khi chỉnh sửa.');
      }
      await txn.update(
        'transactions',
        <String, Object?>{
          'amount': tx.amount,
          'wallet_id': tx.walletId,
          'to_wallet_id': tx.toWalletId,
          'category_id': tx.categoryId,
          'note': tx.note.trim(),
          'date': tx.date,
        },
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    });
  }

  Future<void> deleteTransaction(int id) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete(
        'transactions',
        where: 'id = ?',
        whereArgs: <Object?>[id],
      );
    });
  }

  void _validateTransactionInput(TransactionModel tx) {
    if (tx.amount <= 0 || tx.amount > kMaxTransactionAmount) {
      throw ArgumentError('Số tiền phải lớn hơn 0 và tối đa 12 chữ số.');
    }
    if (tx.type == TransactionTypes.transfer) {
      if (tx.toWalletId == null || tx.toWalletId == tx.walletId) {
        throw ArgumentError('Ví nguồn và ví đích phải khác nhau.');
      }
      if (tx.categoryId != null) {
        throw ArgumentError('Chuyển khoản không có hạng mục.');
      }
    } else if (!tx.isAdjustment) {
      if (tx.categoryId == null) {
        throw ArgumentError('Vui lòng chọn hạng mục.');
      }
      if (tx.toWalletId != null) {
        throw ArgumentError('Giao dịch thu/chi không có ví đích.');
      }
    }
  }

  Future<List<TransactionModel>> getTransactions({
    DateTime? start,
    DateTime? endExclusive,
    int? walletId,
    String? type,
    int? limit,
  }) async {
    final db = await _db;
    final List<String> whereParts = <String>[];
    final List<Object?> whereArgs = <Object?>[];

    if (start != null) {
      whereParts.add('t.date >= ?');
      whereArgs.add(start.millisecondsSinceEpoch);
    }
    if (endExclusive != null) {
      whereParts.add('t.date < ?');
      whereArgs.add(endExclusive.millisecondsSinceEpoch);
    }
    if (walletId != null) {
      whereParts.add('(t.wallet_id = ? OR t.to_wallet_id = ?)');
      whereArgs.add(walletId);
      whereArgs.add(walletId);
    }
    if (type != null) {
      whereParts.add('t.type = ?');
      whereArgs.add(type);
    }

    final String whereClause =
        whereParts.isEmpty ? '' : 'WHERE ${whereParts.join(' AND ')}';
    final String limitClause = limit != null ? 'LIMIT $limit' : '';

    final rows = await db.rawQuery('''
      SELECT
        t.*,
        w.name AS wallet_name,
        tw.name AS to_wallet_name,
        c.name AS category_name,
        c.icon AS category_icon,
        c.color AS category_color
      FROM transactions t
      LEFT JOIN wallets w ON w.id = t.wallet_id
      LEFT JOIN wallets tw ON tw.id = t.to_wallet_id
      LEFT JOIN categories c ON c.id = t.category_id
      $whereClause
      ORDER BY t.date DESC, t.id DESC
      $limitClause
    ''', whereArgs);

    return rows.map(TransactionModel.fromDbMap).toList();
  }

  // ---------------------------------------------------------------------------
  // REPORTS & AGGREGATIONS (EXCLUDES TRANSFER AND ADJUSTMENT)
  // ---------------------------------------------------------------------------

  Future<({int income, int expense})> getPeriodTotals({
    DateTime? start,
    DateTime? endExclusive,
  }) async {
    final db = await _db;
    final List<String> whereParts = <String>[
      'is_adjustment = 0',
      "type IN ('income', 'expense')",
    ];
    final List<Object?> whereArgs = <Object?>[];
    if (start != null) {
      whereParts.add('date >= ?');
      whereArgs.add(start.millisecondsSinceEpoch);
    }
    if (endExclusive != null) {
      whereParts.add('date < ?');
      whereArgs.add(endExclusive.millisecondsSinceEpoch);
    }
    final rows = await db.rawQuery('''
      SELECT
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE 0 END), 0) AS total_income,
        COALESCE(SUM(CASE WHEN type = 'expense' THEN amount ELSE 0 END), 0) AS total_expense
      FROM transactions
      WHERE ${whereParts.join(' AND ')}
    ''', whereArgs);

    final row = rows.first;
    return (
      income: (row['total_income'] as num).toInt(),
      expense: (row['total_expense'] as num).toInt(),
    );
  }

  Future<List<CategoryBreakdownItem>> getCategoryBreakdown({
    required String type,
    DateTime? start,
    DateTime? endExclusive,
  }) async {
    final db = await _db;
    final List<String> whereParts = <String>[
      't.is_adjustment = 0',
      't.type = ?',
      't.category_id IS NOT NULL',
    ];
    final List<Object?> whereArgs = <Object?>[type];
    if (start != null) {
      whereParts.add('t.date >= ?');
      whereArgs.add(start.millisecondsSinceEpoch);
    }
    if (endExclusive != null) {
      whereParts.add('t.date < ?');
      whereArgs.add(endExclusive.millisecondsSinceEpoch);
    }

    final rows = await db.rawQuery('''
      SELECT
        c.id AS category_id,
        c.name AS name,
        c.icon AS icon,
        c.color AS color,
        COALESCE(SUM(t.amount), 0) AS total
      FROM transactions t
      INNER JOIN categories c ON c.id = t.category_id
      WHERE ${whereParts.join(' AND ')}
      GROUP BY c.id, c.name, c.icon, c.color
      ORDER BY total DESC, c.id ASC
    ''', whereArgs);

    int grandTotal = 0;
    for (final r in rows) {
      grandTotal += (r['total'] as num).toInt();
    }
    if (grandTotal == 0) return <CategoryBreakdownItem>[];

    return rows.map((r) {
      final int total = (r['total'] as num).toInt();
      return CategoryBreakdownItem(
        categoryId: (r['category_id'] as num).toInt(),
        name: r['name'] as String,
        icon: r['icon'] as String,
        color: (r['color'] as num).toInt(),
        total: total,
        percent: (total * 100.0) / grandTotal,
      );
    }).toList();
  }

  /// Returns 12 entries (month 1..12) for [year] in local time,
  /// excluding transfers and balance adjustments.
  Future<List<({int month, int income, int expense})>> getMonthlyTotalsForYear(
    int year,
  ) async {
    final db = await _db;
    final DateTime yearStart = DateTime(year, 1, 1);
    final DateTime nextYearStart = DateTime(year + 1, 1, 1);
    final rows = await db.query(
      'transactions',
      columns: <String>['type', 'amount', 'date'],
      where: "is_adjustment = 0 AND type IN ('income', 'expense') AND date >= ? AND date < ?",
      whereArgs: <Object?>[
        yearStart.millisecondsSinceEpoch,
        nextYearStart.millisecondsSinceEpoch,
      ],
    );

    final List<int> incomeByMonth = List<int>.filled(12, 0);
    final List<int> expenseByMonth = List<int>.filled(12, 0);

    for (final r in rows) {
      final int millis = (r['date'] as num).toInt();
      final int m = DateTime.fromMillisecondsSinceEpoch(millis).month - 1;
      final int amount = (r['amount'] as num).toInt();
      if (r['type'] == TransactionTypes.income) {
        incomeByMonth[m] += amount;
      } else {
        expenseByMonth[m] += amount;
      }
    }

    return List<({int month, int income, int expense})>.generate(
      12,
      (i) => (
        month: i + 1,
        income: incomeByMonth[i],
        expense: expenseByMonth[i],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BUDGETS
  // ---------------------------------------------------------------------------

  Future<List<BudgetModel>> getBudgets() async {
    final db = await _db;
    final rows = await db.query(
      'budgets',
      orderBy: 'CASE WHEN category_id IS NULL THEN 0 ELSE 1 END, id ASC',
    );
    return rows.map(BudgetModel.fromDbMap).toList();
  }

  Future<void> upsertBudget({int? categoryId, required int amount}) async {
    if (amount <= 0 || amount > kMaxTransactionAmount) {
      throw ArgumentError('Hạn mức phải lớn hơn 0 và tối đa 12 chữ số.');
    }
    final db = await _db;
    await db.transaction((txn) async {
      final existing = await txn.query(
        'budgets',
        where: categoryId == null ? 'category_id IS NULL' : 'category_id = ?',
        whereArgs: categoryId == null ? null : <Object?>[categoryId],
      );
      if (existing.isEmpty) {
        await txn.insert(
          'budgets',
          BudgetModel(categoryId: categoryId, amount: amount).toDbMap(),
        );
      } else {
        final int id = (existing.first['id'] as num).toInt();
        await txn.update(
          'budgets',
          <String, Object?>{'amount': amount},
          where: 'id = ?',
          whereArgs: <Object?>[id],
        );
      }
    });
  }

  Future<void> deleteBudget(int id) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete('budgets', where: 'id = ?', whereArgs: <Object?>[id]);
    });
  }

  Future<({int totalExpense, Map<int, int> byCategory})>
      getCurrentMonthExpenseTotals({DateTime? now}) async {
    final db = await _db;
    final range = currentMonthRange(now: now);
    final rows = await db.rawQuery('''
      SELECT category_id, COALESCE(SUM(amount), 0) AS total
      FROM transactions
      WHERE is_adjustment = 0
        AND type = 'expense'
        AND date >= ?
        AND date < ?
      GROUP BY category_id
    ''', <Object?>[range.startMillis, range.endExclusiveMillis]);

    int total = 0;
    final Map<int, int> byCat = <int, int>{};
    for (final r in rows) {
      final int sub = (r['total'] as num).toInt();
      total += sub;
      final int? catId = (r['category_id'] as num?)?.toInt();
      if (catId != null) {
        byCat[catId] = sub;
      }
    }
    return (totalExpense: total, byCategory: byCat);
  }

  // ---------------------------------------------------------------------------
  // BACKUP, RESTORE & WIPE ALL DATA
  // ---------------------------------------------------------------------------

  Future<BackupData> exportBackup({
    required String userName,
    required bool hideBalance,
  }) async {
    final db = await _db;
    final walletRows = await db.query('wallets', orderBy: 'sort_order ASC, id ASC');
    final categoryRows = await db.query('categories', orderBy: 'sort_order ASC, id ASC');
    final txRows = await db.query('transactions', orderBy: 'id ASC');
    final budgetRows = await db.query('budgets', orderBy: 'id ASC');

    return BackupData(
      app: kBackupAppId,
      schemaVersion: kBackupSchemaVersion,
      exportedAt: DateTime.now().millisecondsSinceEpoch,
      settings: BackupSettings(userName: userName, hideBalance: hideBalance),
      wallets: walletRows.map(WalletModel.fromDbMap).toList(),
      categories: categoryRows.map(CategoryModel.fromDbMap).toList(),
      transactions: txRows.map(TransactionModel.fromDbMap).toList(),
      budgets: budgetRows.map(BudgetModel.fromDbMap).toList(),
    );
  }

  Future<void> restoreBackup(BackupData data) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete('budgets');
      await txn.delete('transactions');
      await txn.delete('categories');
      await txn.delete('wallets');

      for (final w in data.wallets) {
        await txn.insert('wallets', w.toDbMap());
      }
      for (final c in data.categories) {
        await txn.insert('categories', c.toDbMap());
      }
      for (final t in data.transactions) {
        await txn.insert('transactions', t.toDbMap());
      }
      for (final b in data.budgets) {
        await txn.insert('budgets', b.toDbMap());
      }
    });
  }

  Future<void> resetAllData() async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete('budgets');
      await txn.delete('transactions');
      await txn.delete('categories');
      await txn.delete('wallets');
      await _dbHelper.seedDefaults(txn);
    });
  }
}
