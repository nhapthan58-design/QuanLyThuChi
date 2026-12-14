class WalletTypes {
  WalletTypes._();

  static const String cash = 'cash';
  static const String bank = 'bank';
  static const String ewallet = 'ewallet';
  static const String savings = 'savings';
  static const String other = 'other';

  static const List<String> all = <String>[
    cash,
    bank,
    ewallet,
    savings,
    other,
  ];

  static String label(String type) {
    switch (type) {
      case cash:
        return 'Tiền mặt';
      case bank:
        return 'Ngân hàng';
      case ewallet:
        return 'Ví điện tử';
      case savings:
        return 'Tiết kiệm';
      case other:
      default:
        return 'Khác';
    }
  }
}

class WalletModel {
  const WalletModel({
    this.id,
    required this.name,
    required this.type,
    required this.icon,
    required this.color,
    required this.initialBalance,
    required this.sortOrder,
    required this.createdAt,
    this.balance = 0,
  });

  final int? id;
  final String name;
  final String type;
  final String icon;
  final int color;
  final int initialBalance;
  final int sortOrder;
  final int createdAt;

  /// Computed dynamically via SQL; never stored in DB.
  final int balance;

  String get typeLabel => WalletTypes.label(type);

  WalletModel copyWith({
    int? id,
    String? name,
    String? type,
    String? icon,
    int? color,
    int? initialBalance,
    int? sortOrder,
    int? createdAt,
    int? balance,
  }) {
    return WalletModel(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      initialBalance: initialBalance ?? this.initialBalance,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAt: createdAt ?? this.createdAt,
      balance: balance ?? this.balance,
    );
  }

  Map<String, Object?> toDbMap() {
    return <String, Object?>{
      if (id != null) 'id': id,
      'name': name,
      'type': type,
      'icon': icon,
      'color': color,
      'initial_balance': initialBalance,
      'sort_order': sortOrder,
      'created_at': createdAt,
    };
  }

  Map<String, Object?> toJson() => toDbMap();

  factory WalletModel.fromDbMap(Map<String, Object?> map) {
    return WalletModel(
      id: map['id'] as int?,
      name: map['name'] as String,
      type: map['type'] as String,
      icon: map['icon'] as String,
      color: map['color'] as int,
      initialBalance: (map['initial_balance'] as num).toInt(),
      sortOrder: (map['sort_order'] as num).toInt(),
      createdAt: (map['created_at'] as num).toInt(),
      balance: map['balance'] != null ? (map['balance'] as num).toInt() : 0,
    );
  }

  factory WalletModel.fromJson(Map<String, Object?> json) =>
      WalletModel.fromDbMap(json);
}
