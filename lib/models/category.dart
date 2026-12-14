class CategoryTypes {
  CategoryTypes._();

  static const String expense = 'expense';
  static const String income = 'income';
}

class CategoryModel {
  const CategoryModel({
    this.id,
    required this.name,
    required this.type,
    required this.icon,
    required this.color,
    required this.isDefault,
    required this.sortOrder,
  });

  final int? id;
  final String name;
  final String type; // 'expense' | 'income'
  final String icon;
  final int color;
  final bool isDefault;
  final int sortOrder;

  /// The protected default "Khác" category cannot be deleted.
  bool get isProtectedOther => isDefault && name == 'Khác';

  CategoryModel copyWith({
    int? id,
    String? name,
    String? type,
    String? icon,
    int? color,
    bool? isDefault,
    int? sortOrder,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      isDefault: isDefault ?? this.isDefault,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, Object?> toDbMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'name': name,
      'type': type,
      'icon': icon,
      'color': color,
      'is_default': isDefault ? 1 : 0,
      'sort_order': sortOrder,
    };
  }

  Map<String, Object?> toJson() => toDbMap();

  factory CategoryModel.fromDbMap(Map<String, Object?> map) {
    final Object? rawDefault = map['is_default'];
    final bool parsedDefault = rawDefault is bool
        ? rawDefault
        : (rawDefault as num).toInt() == 1;
    return CategoryModel(
      id: map['id'] as int?,
      name: map['name'] as String,
      type: map['type'] as String,
      icon: map['icon'] as String,
      color: (map['color'] as num).toInt(),
      isDefault: parsedDefault,
      sortOrder: (map['sort_order'] as num).toInt(),
    );
  }

  factory CategoryModel.fromJson(Map<String, Object?> json) =>
      CategoryModel.fromDbMap(json);
}
