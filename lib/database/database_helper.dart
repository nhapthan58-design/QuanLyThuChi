import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'default_seed_data.dart';

class DatabaseHelper {
  DatabaseHelper({
    this.databaseFactoryOverride,
    this.dbPathOverride,
  });

  static const String _dbName = 'so_thu_chi.db';
  static const int _dbVersion = 1;

  final DatabaseFactory? databaseFactoryOverride;
  final String? dbPathOverride;

  Database? _database;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _database = await _open();
    return _database!;
  }

  Future<Database> _open() async {
    final DatabaseFactory factory = databaseFactoryOverride ?? databaseFactory;
    final String path;
    if (dbPathOverride != null) {
      path = dbPathOverride!;
    } else {
      final String dbDir = await factory.getDatabasesPath();
      path = p.join(dbDir, _dbName);
    }

    return factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: _dbVersion,
        onConfigure: (Database db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (Database db, int version) async {
          await _createSchema(db);
          await seedDefaults(db);
        },
      ),
    );
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE wallets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        icon TEXT NOT NULL,
        color INTEGER NOT NULL,
        initial_balance INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL CHECK (type IN ('expense', 'income')),
        icon TEXT NOT NULL,
        color INTEGER NOT NULL,
        is_default INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL CHECK (type IN ('expense', 'income', 'transfer')),
        amount INTEGER NOT NULL CHECK (amount > 0),
        wallet_id INTEGER NOT NULL,
        to_wallet_id INTEGER,
        category_id INTEGER,
        note TEXT NOT NULL DEFAULT '',
        date INTEGER NOT NULL,
        is_adjustment INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (wallet_id) REFERENCES wallets(id) ON DELETE CASCADE,
        FOREIGN KEY (to_wallet_id) REFERENCES wallets(id) ON DELETE CASCADE,
        FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE budgets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER UNIQUE,
        amount INTEGER NOT NULL CHECK (amount > 0),
        FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE UNIQUE INDEX idx_budgets_overall ON budgets ((1)) WHERE category_id IS NULL',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_date ON transactions(date)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_wallet_id ON transactions(wallet_id)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_to_wallet_id ON transactions(to_wallet_id)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_category_id ON transactions(category_id)',
    );
  }

  Future<void> seedDefaults(
    DatabaseExecutor executor, {
    int initialCashBalance = 0,
  }) async {
    final int now = DateTime.now().millisecondsSinceEpoch;
    for (final w in DefaultSeedData.defaultWallets(
      initialCashBalance: initialCashBalance,
      nowMillis: now,
    )) {
      await executor.insert('wallets', w.toDbMap());
    }
    for (final c in DefaultSeedData.defaultCategories()) {
      await executor.insert('categories', c.toDbMap());
    }
  }

  Future<void> close() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
      _database = null;
    }
  }
}
