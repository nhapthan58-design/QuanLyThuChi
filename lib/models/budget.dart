import '../utils/accounting_helpers.dart';
import 'category.dart';

class BudgetModel {
  const BudgetModel({
    this.id,
    this.categoryId,
    required this.amount,
  });

  final int? id;

  /// `null` means overall monthly budget; otherwise specific expense category id.
  final int? categoryId;
  final int amount;

  bool get isOverall => categoryId == null;

  BudgetModel copyWith({
    int? id,
    int? categoryId,
    bool clearCategoryId = false,
    int? amount,
  }) {
    return BudgetModel(
      id: id ?? this.id,
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      amount: amount ?? this.amount,
    );
  }

  Map<String, Object?> toDbMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'category_id': categoryId,
      'amount': amount,
    };
  }

  Map<String, Object?> toJson() => toDbMap();

  factory BudgetModel.fromDbMap(Map<String, Object?> map) {
    return BudgetModel(
      id: map['id'] as int?,
      categoryId: (map['category_id'] as num?)?.toInt(),
      amount: (map['amount'] as num).toInt(),
    );
  }

  factory BudgetModel.fromJson(Map<String, Object?> json) =>
      BudgetModel.fromDbMap(json);
}

class BudgetProgress {
  const BudgetProgress({
    required this.budget,
    this.category,
    required this.spent,
    required this.remaining,
    required this.percent,
    required this.status,
  });

  final BudgetModel budget;
  final CategoryModel? category;
  final int spent;
  final int remaining;
  final double percent;
  final BudgetStatus status;

  String get title =>
      budget.isOverall ? 'Hạn mức tổng tháng' : (category?.name ?? 'Hạng mục');
}

class CategoryBreakdownItem {
  const CategoryBreakdownItem({
    required this.categoryId,
    required this.name,
    required this.icon,
    required this.color,
    required this.total,
    required this.percent,
  });

  final int categoryId;
  final String name;
  final String icon;
  final int color;
  final int total;
  final double percent;
}
