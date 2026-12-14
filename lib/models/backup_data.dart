import 'dart:convert';

import '../utils/currency_formatter.dart';
import 'budget.dart';
import 'category.dart';
import 'transaction_item.dart';
import 'wallet.dart';

const String kBackupAppId = 'vn.sothuchi.so_thu_chi';
const int kBackupSchemaVersion = 1;

class BackupValidationException implements Exception {
  const BackupValidationException(this.message);
  final String message;

  @override
  String toString() => message;
}

class BackupSettings {
  const BackupSettings({
    required this.userName,
    required this.hideBalance,
  });

  final String userName;
  final bool hideBalance;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'user_name': userName,
      'hide_balance': hideBalance,
    };
  }

  factory BackupSettings.fromJson(Map<String, Object?> json) {
    final Object? rawName = json['user_name'];
    if (rawName is! String || rawName.trim().isEmpty) {
      throw const BackupValidationException(
        'File sao lưu thiếu tên người dùng hợp lệ.',
      );
    }
    final Object? rawHide = json['hide_balance'];
    if (rawHide is! bool) {
      throw const BackupValidationException(
        'File sao lưu có cài đặt ẩn số dư không hợp lệ.',
      );
    }
    return BackupSettings(
      userName: rawName.trim(),
      hideBalance: rawHide,
    );
  }
}

class BackupData {
  const BackupData({
    required this.app,
    required this.schemaVersion,
    required this.exportedAt,
    required this.settings,
    required this.wallets,
    required this.categories,
    required this.transactions,
    required this.budgets,
  });

  final String app;
  final int schemaVersion;
  final int exportedAt;
  final BackupSettings settings;
  final List<WalletModel> wallets;
  final List<CategoryModel> categories;
  final List<TransactionModel> transactions;
  final List<BudgetModel> budgets;

  String toJsonString() {
    final Map<String, Object?> payload = <String, Object?>{
      'app': app,
      'schema_version': schemaVersion,
      'exported_at': exportedAt,
      'settings': settings.toJson(),
      'wallets': wallets.map((w) => w.toJson()).toList(),
      'categories': categories.map((c) => c.toJson()).toList(),
      'transactions': transactions.map((t) => t.toJson()).toList(),
      'budgets': budgets.map((b) => b.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Parses and validates a JSON backup string, throwing [BackupValidationException]
  /// with a clear Vietnamese message if any structure, type, amount, or FK fails.
  static BackupData parseAndValidate(String rawJson) {
    final Object? decoded;
    try {
      decoded = jsonDecode(rawJson);
    } catch (_) {
      throw const BackupValidationException(
        'File không phải định dạng JSON hợp lệ.',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const BackupValidationException(
        'Cấu trúc file sao lưu không hợp lệ.',
      );
    }

    if (decoded['app'] != kBackupAppId) {
      throw const BackupValidationException(
        'File này không phải bản sao lưu của ứng dụng Sổ Thu Chi.',
      );
    }

    final Object? rawVersion = decoded['schema_version'];
    if (rawVersion is! int || rawVersion != kBackupSchemaVersion) {
      throw const BackupValidationException(
        'Phiên bản dữ liệu sao lưu không được hỗ trợ.',
      );
    }

    final Object? rawExportedAt = decoded['exported_at'];
    if (rawExportedAt is! int || rawExportedAt <= 0) {
      throw const BackupValidationException(
        'Thời gian xuất bản sao lưu không hợp lệ.',
      );
    }

    final Object? rawSettings = decoded['settings'];
    if (rawSettings is! Map<String, dynamic>) {
      throw const BackupValidationException(
        'File sao lưu thiếu thông tin cài đặt.',
      );
    }
    final BackupSettings settings = BackupSettings.fromJson(
      Map<String, Object?>.from(rawSettings),
    );

    final List<WalletModel> wallets = _parseList(
      decoded['wallets'],
      'danh sách ví',
      (item) {
        final int? id = _requirePositiveInt(item['id'], 'Mã ví');
        final String name = _requireNonEmptyString(item['name'], 'Tên ví');
        final String type = _requireNonEmptyString(item['type'], 'Loại ví');
        if (!WalletTypes.all.contains(type)) {
          throw BackupValidationException('Loại ví "$type" không hợp lệ.');
        }
        final String icon = _requireNonEmptyString(item['icon'], 'Icon ví');
        final int color = _requireInt(item['color'], 'Màu ví');
        final int initialBalance =
            _requireInt(item['initial_balance'], 'Số dư ban đầu ví');
        if (initialBalance < 0 || initialBalance > kMaxTransactionAmount) {
          throw const BackupValidationException(
            'Số dư ban đầu của ví không hợp lệ.',
          );
        }
        final int sortOrder = _requireInt(item['sort_order'], 'Thứ tự ví');
        final int createdAt = _requireInt(item['created_at'], 'Ngày tạo ví');
        return WalletModel(
          id: id,
          name: name,
          type: type,
          icon: icon,
          color: color,
          initialBalance: initialBalance,
          sortOrder: sortOrder,
          createdAt: createdAt,
        );
      },
    );

    if (wallets.isEmpty) {
      throw const BackupValidationException(
        'File sao lưu phải có ít nhất 1 ví.',
      );
    }

    final Set<int> walletIds = <int>{};
    for (final w in wallets) {
      if (!walletIds.add(w.id!)) {
        throw const BackupValidationException(
          'File sao lưu có mã ví bị trùng lặp.',
        );
      }
    }

    final List<CategoryModel> categories = _parseList(
      decoded['categories'],
      'danh sách hạng mục',
      (item) {
        final int id = _requirePositiveInt(item['id'], 'Mã hạng mục')!;
        final String name =
            _requireNonEmptyString(item['name'], 'Tên hạng mục');
        final String type =
            _requireNonEmptyString(item['type'], 'Loại hạng mục');
        if (type != CategoryTypes.expense && type != CategoryTypes.income) {
          throw BackupValidationException(
            'Loại hạng mục "$type" không hợp lệ.',
          );
        }
        final String icon =
            _requireNonEmptyString(item['icon'], 'Icon hạng mục');
        final int color = _requireInt(item['color'], 'Màu hạng mục');
        final Object? rawDef = item['is_default'];
        final bool isDefault = rawDef is bool
            ? rawDef
            : (_requireInt(rawDef, 'is_default') == 1);
        final int sortOrder =
            _requireInt(item['sort_order'], 'Thứ tự hạng mục');
        return CategoryModel(
          id: id,
          name: name,
          type: type,
          icon: icon,
          color: color,
          isDefault: isDefault,
          sortOrder: sortOrder,
        );
      },
    );

    final Map<int, CategoryModel> categoryMap = <int, CategoryModel>{};
    bool hasDefaultOtherExpense = false;
    bool hasDefaultOtherIncome = false;
    for (final c in categories) {
      if (categoryMap.containsKey(c.id)) {
        throw const BackupValidationException(
          'File sao lưu có mã hạng mục bị trùng lặp.',
        );
      }
      categoryMap[c.id!] = c;
      if (c.isProtectedOther && c.type == CategoryTypes.expense) {
        hasDefaultOtherExpense = true;
      }
      if (c.isProtectedOther && c.type == CategoryTypes.income) {
        hasDefaultOtherIncome = true;
      }
    }

    if (!hasDefaultOtherExpense || !hasDefaultOtherIncome) {
      throw const BackupValidationException(
        'File sao lưu thiếu hạng mục mặc định "Khác".',
      );
    }

    final List<TransactionModel> transactions = _parseList(
      decoded['transactions'],
      'danh sách giao dịch',
      (item) {
        final int id = _requirePositiveInt(item['id'], 'Mã giao dịch')!;
        final String type =
            _requireNonEmptyString(item['type'], 'Loại giao dịch');
        if (type != TransactionTypes.expense &&
            type != TransactionTypes.income &&
            type != TransactionTypes.transfer) {
          throw BackupValidationException(
            'Loại giao dịch "$type" không hợp lệ.',
          );
        }
        final int amount = _requireInt(item['amount'], 'Số tiền giao dịch');
        if (amount <= 0 || amount > kMaxTransactionAmount) {
          throw const BackupValidationException(
            'File sao lưu chứa giao dịch có số tiền không hợp lệ.',
          );
        }
        final int walletId = _requirePositiveInt(item['wallet_id'], 'Mã ví')!;
        if (!walletIds.contains(walletId)) {
          throw const BackupValidationException(
            'Giao dịch tham chiếu đến ví không tồn tại trong bản sao lưu.',
          );
        }
        final int? toWalletId = item['to_wallet_id'] == null
            ? null
            : _requirePositiveInt(item['to_wallet_id'], 'Mã ví đích');
        final int? categoryId = item['category_id'] == null
            ? null
            : _requirePositiveInt(item['category_id'], 'Mã hạng mục');
        final Object? rawAdj = item['is_adjustment'];
        final bool isAdjustment = rawAdj is bool
            ? rawAdj
            : (_requireInt(rawAdj, 'is_adjustment') == 1);

        if (type == TransactionTypes.transfer) {
          if (toWalletId == null || !walletIds.contains(toWalletId)) {
            throw const BackupValidationException(
              'Giao dịch chuyển khoản thiếu ví đích hợp lệ.',
            );
          }
          if (toWalletId == walletId) {
            throw const BackupValidationException(
              'Giao dịch chuyển khoản có ví nguồn trùng ví đích.',
            );
          }
          if (categoryId != null || isAdjustment) {
            throw const BackupValidationException(
              'Dữ liệu giao dịch chuyển khoản không hợp lệ.',
            );
          }
        } else if (isAdjustment) {
          if (categoryId != null || toWalletId != null) {
            throw const BackupValidationException(
              'Dữ liệu giao dịch điều chỉnh số dư không hợp lệ.',
            );
          }
        } else {
          if (toWalletId != null) {
            throw const BackupValidationException(
              'Giao dịch thu/chi không được có ví đích.',
            );
          }
          if (categoryId == null || !categoryMap.containsKey(categoryId)) {
            throw const BackupValidationException(
              'Giao dịch tham chiếu đến hạng mục không tồn tại.',
            );
          }
          if (categoryMap[categoryId]!.type != type) {
            throw const BackupValidationException(
              'Giao dịch có hạng mục không khớp loại thu/chi.',
            );
          }
        }

        final String note = (item['note'] as String?) ?? '';
        final int date = _requireInt(item['date'], 'Ngày giao dịch');
        final int createdAt =
            _requireInt(item['created_at'], 'Ngày tạo giao dịch');
        return TransactionModel(
          id: id,
          type: type,
          amount: amount,
          walletId: walletId,
          toWalletId: toWalletId,
          categoryId: categoryId,
          note: note,
          date: date,
          isAdjustment: isAdjustment,
          createdAt: createdAt,
        );
      },
    );

    final Set<int> txIds = <int>{};
    for (final t in transactions) {
      if (!txIds.add(t.id!)) {
        throw const BackupValidationException(
          'File sao lưu có mã giao dịch bị trùng lặp.',
        );
      }
    }

    final List<BudgetModel> budgets = _parseList(
      decoded['budgets'],
      'danh sách hạn mức',
      (item) {
        final int id = _requirePositiveInt(item['id'], 'Mã hạn mức')!;
        final int? categoryId = item['category_id'] == null
            ? null
            : _requirePositiveInt(item['category_id'], 'Hạng mục hạn mức');
        if (categoryId != null) {
          final CategoryModel? cat = categoryMap[categoryId];
          if (cat == null || cat.type != CategoryTypes.expense) {
            throw const BackupValidationException(
              'Hạn mức tham chiếu đến hạng mục chi không hợp lệ.',
            );
          }
        }
        final int amount = _requireInt(item['amount'], 'Số tiền hạn mức');
        if (amount <= 0 || amount > kMaxTransactionAmount) {
          throw const BackupValidationException(
            'Số tiền hạn mức trong file sao lưu không hợp lệ.',
          );
        }
        return BudgetModel(
          id: id,
          categoryId: categoryId,
          amount: amount,
        );
      },
    );

    bool seenOverallBudget = false;
    final Set<int> seenBudgetCategories = <int>{};
    for (final b in budgets) {
      if (b.categoryId == null) {
        if (seenOverallBudget) {
          throw const BackupValidationException(
            'File sao lưu có nhiều hơn 1 hạn mức tổng tháng.',
          );
        }
        seenOverallBudget = true;
      } else {
        if (!seenBudgetCategories.add(b.categoryId!)) {
          throw const BackupValidationException(
            'File sao lưu có hạn mức hạng mục bị trùng.',
          );
        }
      }
    }

    return BackupData(
      app: kBackupAppId,
      schemaVersion: kBackupSchemaVersion,
      exportedAt: rawExportedAt,
      settings: settings,
      wallets: wallets,
      categories: categories,
      transactions: transactions,
      budgets: budgets,
    );
  }

  static List<T> _parseList<T>(
    Object? raw,
    String label,
    T Function(Map<String, Object?> item) mapper,
  ) {
    if (raw is! List<dynamic>) {
      throw BackupValidationException('File sao lưu thiếu $label.');
    }
    return raw.map((dynamic entry) {
      if (entry is! Map<String, dynamic>) {
        throw BackupValidationException('Dữ liệu trong $label không hợp lệ.');
      }
      return mapper(Map<String, Object?>.from(entry));
    }).toList();
  }

  static int? _requirePositiveInt(Object? value, String label) {
    if (value is! int || value <= 0) {
      throw BackupValidationException('$label không hợp lệ trong bản sao lưu.');
    }
    return value;
  }

  static int _requireInt(Object? value, String label) {
    if (value is! int) {
      throw BackupValidationException('$label không hợp lệ trong bản sao lưu.');
    }
    return value;
  }

  static String _requireNonEmptyString(Object? value, String label) {
    if (value is! String || value.trim().isEmpty) {
      throw BackupValidationException('$label bị trống trong bản sao lưu.');
    }
    return value.trim();
  }
}
