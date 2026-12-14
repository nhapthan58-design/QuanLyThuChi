import 'package:material_ui/material_ui.dart';

/// Maps persisted icon keys to compile-time constant [IconData]s
/// so Flutter release icon tree-shaking works cleanly.
const Map<String, IconData> kAppIcons = <String, IconData>{
  // Wallets
  'payments': Icons.payments_rounded,
  'account_balance': Icons.account_balance_rounded,
  'account_balance_wallet': Icons.account_balance_wallet_rounded,
  'savings': Icons.savings_rounded,
  'credit_card': Icons.credit_card_rounded,
  'qr_code_2': Icons.qr_code_2_rounded,
  'currency_exchange': Icons.currency_exchange_rounded,
  'wallet_more': Icons.more_horiz_rounded,

  // Expense categories
  'restaurant': Icons.restaurant_rounded,
  'directions_car': Icons.directions_car_rounded,
  'shopping_bag': Icons.shopping_bag_rounded,
  'receipt_long': Icons.receipt_long_rounded,
  'home': Icons.home_rounded,
  'favorite': Icons.favorite_rounded,
  'sports_esports': Icons.sports_esports_rounded,
  'card_giftcard': Icons.card_giftcard_rounded,
  'school': Icons.school_rounded,
  'category': Icons.category_rounded,

  // Income categories
  'work': Icons.work_rounded,
  'emoji_events': Icons.emoji_events_rounded,
  'storefront': Icons.storefront_rounded,
  'trending_up': Icons.trending_up_rounded,
  'redeem': Icons.redeem_rounded,

  // Extra custom category icons (~30 total in kCategoryIconKeys)
  'local_cafe': Icons.local_cafe_rounded,
  'local_gas_station': Icons.local_gas_station_rounded,
  'flight': Icons.flight_rounded,
  'medical_services': Icons.medical_services_rounded,
  'pets': Icons.pets_rounded,
  'child_care': Icons.child_care_rounded,
  'phone_android': Icons.phone_android_rounded,
  'wifi': Icons.wifi_rounded,
  'bolt': Icons.bolt_rounded,
  'water_drop': Icons.water_drop_rounded,
  'fitness_center': Icons.fitness_center_rounded,
  'movie': Icons.movie_rounded,
  'music_note': Icons.music_note_rounded,
  'book': Icons.menu_book_rounded,
  'build': Icons.build_rounded,
  'checkroom': Icons.checkroom_rounded,
  'local_grocery_store': Icons.local_grocery_store_rounded,
  'volunteer_activism': Icons.volunteer_activism_rounded,
  'attach_money': Icons.attach_money_rounded,
  'monetization_on': Icons.monetization_on_rounded,
  'diamond': Icons.diamond_rounded,
};

const List<String> kWalletIconKeys = <String>[
  'payments',
  'account_balance',
  'account_balance_wallet',
  'savings',
  'credit_card',
  'qr_code_2',
  'currency_exchange',
  'wallet_more',
];

const List<String> kCategoryIconKeys = <String>[
  'restaurant',
  'local_cafe',
  'local_grocery_store',
  'directions_car',
  'local_gas_station',
  'flight',
  'shopping_bag',
  'checkroom',
  'receipt_long',
  'bolt',
  'water_drop',
  'wifi',
  'phone_android',
  'home',
  'build',
  'favorite',
  'medical_services',
  'fitness_center',
  'sports_esports',
  'movie',
  'music_note',
  'card_giftcard',
  'volunteer_activism',
  'school',
  'book',
  'pets',
  'child_care',
  'work',
  'emoji_events',
  'storefront',
  'trending_up',
  'redeem',
  'attach_money',
  'monetization_on',
  'diamond',
  'category',
];

IconData iconFromKey(String key) {
  return kAppIcons[key] ?? Icons.category_rounded;
}
