import '../models/category.dart';
import '../models/wallet.dart';

class DefaultSeedData {
  DefaultSeedData._();

  static List<WalletModel> defaultWallets({
    int initialCashBalance = 0,
    required int nowMillis,
  }) {
    return <WalletModel>[
      WalletModel(
        name: 'Tiền mặt',
        type: WalletTypes.cash,
        icon: 'payments',
        color: 0xFF16A34A,
        initialBalance: initialCashBalance,
        sortOrder: 0,
        createdAt: nowMillis,
      ),
      WalletModel(
        name: 'Ngân hàng',
        type: WalletTypes.bank,
        icon: 'account_balance',
        color: 0xFF0068FF,
        initialBalance: 0,
        sortOrder: 1,
        createdAt: nowMillis,
      ),
    ];
  }

  static List<CategoryModel> defaultCategories() {
    return const <CategoryModel>[
      // Expense categories (10)
      CategoryModel(
        name: 'Ăn uống',
        type: CategoryTypes.expense,
        icon: 'restaurant',
        color: 0xFFEA580C,
        isDefault: true,
        sortOrder: 0,
      ),
      CategoryModel(
        name: 'Di chuyển',
        type: CategoryTypes.expense,
        icon: 'directions_car',
        color: 0xFF0284C7,
        isDefault: true,
        sortOrder: 1,
      ),
      CategoryModel(
        name: 'Mua sắm',
        type: CategoryTypes.expense,
        icon: 'shopping_bag',
        color: 0xFFDB2777,
        isDefault: true,
        sortOrder: 2,
      ),
      CategoryModel(
        name: 'Hóa đơn & Tiện ích',
        type: CategoryTypes.expense,
        icon: 'receipt_long',
        color: 0xFFF59E0B,
        isDefault: true,
        sortOrder: 3,
      ),
      CategoryModel(
        name: 'Nhà cửa',
        type: CategoryTypes.expense,
        icon: 'home',
        color: 0xFF4F46E5,
        isDefault: true,
        sortOrder: 4,
      ),
      CategoryModel(
        name: 'Sức khỏe',
        type: CategoryTypes.expense,
        icon: 'favorite',
        color: 0xFFDC2626,
        isDefault: true,
        sortOrder: 5,
      ),
      CategoryModel(
        name: 'Giải trí',
        type: CategoryTypes.expense,
        icon: 'sports_esports',
        color: 0xFF9333EA,
        isDefault: true,
        sortOrder: 6,
      ),
      CategoryModel(
        name: 'Hiếu hỉ',
        type: CategoryTypes.expense,
        icon: 'card_giftcard',
        color: 0xFF0D9488,
        isDefault: true,
        sortOrder: 7,
      ),
      CategoryModel(
        name: 'Giáo dục',
        type: CategoryTypes.expense,
        icon: 'school',
        color: 0xFF0068FF,
        isDefault: true,
        sortOrder: 8,
      ),
      CategoryModel(
        name: 'Khác',
        type: CategoryTypes.expense,
        icon: 'category',
        color: 0xFF64748B,
        isDefault: true,
        sortOrder: 9,
      ),

      // Income categories (6)
      CategoryModel(
        name: 'Lương',
        type: CategoryTypes.income,
        icon: 'work',
        color: 0xFF16A34A,
        isDefault: true,
        sortOrder: 0,
      ),
      CategoryModel(
        name: 'Thưởng',
        type: CategoryTypes.income,
        icon: 'emoji_events',
        color: 0xFFF59E0B,
        isDefault: true,
        sortOrder: 1,
      ),
      CategoryModel(
        name: 'Kinh doanh',
        type: CategoryTypes.income,
        icon: 'storefront',
        color: 0xFF0068FF,
        isDefault: true,
        sortOrder: 2,
      ),
      CategoryModel(
        name: 'Lãi tiết kiệm',
        type: CategoryTypes.income,
        icon: 'trending_up',
        color: 0xFF0D9488,
        isDefault: true,
        sortOrder: 3,
      ),
      CategoryModel(
        name: 'Được tặng',
        type: CategoryTypes.income,
        icon: 'redeem',
        color: 0xFFDB2777,
        isDefault: true,
        sortOrder: 4,
      ),
      CategoryModel(
        name: 'Khác',
        type: CategoryTypes.income,
        icon: 'category',
        color: 0xFF64748B,
        isDefault: true,
        sortOrder: 5,
      ),
    ];
  }
}
