class TransactionTypes {
  TransactionTypes._();

  static const String expense = 'expense';
  static const String income = 'income';
  static const String transfer = 'transfer';

  static String label(String type) {
    switch (type) {
      case expense:
        return 'Chi tiền';
      case income:
        return 'Thu tiền';
      case transfer:
        return 'Chuyển khoản';
      default:
        return type;
    }
  }
}

class TransactionModel {
  const TransactionModel({
    this.id,
    required this.type,
    required this.amount,
    required this.walletId,
    this.toWalletId,
    this.categoryId,
    required this.note,
    required this.date,
    required this.isAdjustment,
    required this.createdAt,
    this.walletName,
    this.toWalletName,
    this.categoryName,
    this.categoryIcon,
    this.categoryColor,
  });

  final int? id;
  final String type; // 'expense' | 'income' | 'transfer'
  final int amount;
  final int walletId;
  final int? toWalletId;
  final int? categoryId;
  final String note;
  final int date; // epoch millis in local time
  final bool isAdjustment;
  final int createdAt;

  // Hydrated JOIN fields for display (not persisted in transactions table).
  final String? walletName;
  final String? toWalletName;
  final String? categoryName;
  final String? categoryIcon;
  final int? categoryColor;

  bool get isTransfer => type == TransactionTypes.transfer;
  bool get isIncome => type == TransactionTypes.income;
  bool get isExpense => type == TransactionTypes.expense;

  TransactionModel copyWith({
    int? id,
    String? type,
    int? amount,
    int? walletId,
    int? toWalletId,
    bool clearToWalletId = false,
    int? categoryId,
    bool clearCategoryId = false,
    String? note,
    int? date,
    bool? isAdjustment,
    int? createdAt,
    String? walletName,
    String? toWalletName,
    String? categoryName,
    String? categoryIcon,
    int? categoryColor,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      walletId: walletId ?? this.walletId,
      toWalletId: clearToWalletId ? null : (toWalletId ?? this.toWalletId),
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      note: note ?? this.note,
      date: date ?? this.date,
      isAdjustment: isAdjustment ?? this.isAdjustment,
      createdAt: createdAt ?? this.createdAt,
      walletName: walletName ?? this.walletName,
      toWalletName: toWalletName ?? this.toWalletName,
      categoryName: categoryName ?? this.categoryName,
      categoryIcon: categoryIcon ?? this.categoryIcon,
      categoryColor: categoryColor ?? this.categoryColor,
    );
  }

  Map<String, Object?> toDbMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'type': type,
      'amount': amount,
      'wallet_id': walletId,
      'to_wallet_id': toWalletId,
      'category_id': categoryId,
      'note': note,
      'date': date,
      'is_adjustment': isAdjustment ? 1 : 0,
      'created_at': createdAt,
    };
  }

  Map<String, Object?> toJson() => toDbMap();

  factory TransactionModel.fromDbMap(Map<String, Object?> map) {
    final Object? rawAdj = map['is_adjustment'];
    final bool parsedAdj = rawAdj is bool
        ? rawAdj
        : (rawAdj as num).toInt() == 1;
    return TransactionModel(
      id: map['id'] as int?,
      type: map['type'] as String,
      amount: (map['amount'] as num).toInt(),
      walletId: (map['wallet_id'] as num).toInt(),
      toWalletId: (map['to_wallet_id'] as num?)?.toInt(),
      categoryId: (map['category_id'] as num?)?.toInt(),
      note: (map['note'] as String?) ?? '',
      date: (map['date'] as num).toInt(),
      isAdjustment: parsedAdj,
      createdAt: (map['created_at'] as num).toInt(),
      walletName: map['wallet_name'] as String?,
      toWalletName: map['to_wallet_name'] as String?,
      categoryName: map['category_name'] as String?,
      categoryIcon: map['category_icon'] as String?,
      categoryColor: (map['category_color'] as num?)?.toInt(),
    );
  }

  factory TransactionModel.fromJson(Map<String, Object?> json) =>
      TransactionModel.fromDbMap(json);
}
