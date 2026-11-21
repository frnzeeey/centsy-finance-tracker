import 'package:material_ui/material_ui.dart';

/// Maps stored icon names (Material Icons names, e.g. in DefaultCategories)
/// to glyphs. Flutter cannot look icons up by name at runtime, so every
/// name the app stores must be listed here.
const _icons = <String, IconData>{
  'restaurant': Icons.restaurant,
  'local_grocery_store': Icons.local_grocery_store_outlined,
  'lunch_dining': Icons.lunch_dining_outlined,
  'local_cafe': Icons.local_cafe_outlined,
  'directions_bus': Icons.directions_bus_outlined,
  'commute': Icons.commute,
  'local_gas_station': Icons.local_gas_station_outlined,
  'local_taxi': Icons.local_taxi_outlined,
  'receipt_long': Icons.receipt_long_outlined,
  'bolt': Icons.bolt,
  'water_drop': Icons.water_drop_outlined,
  'wifi': Icons.wifi,
  'home': Icons.home_outlined,
  'shopping_bag': Icons.shopping_bag_outlined,
  'medical_services': Icons.medical_services_outlined,
  'school': Icons.school_outlined,
  'movie': Icons.movie_outlined,
  'spa': Icons.spa_outlined,
  'volunteer_activism': Icons.volunteer_activism_outlined,
  'shield': Icons.shield_outlined,
  'flight': Icons.flight,
  'favorite': Icons.favorite_outline,
  'account_balance': Icons.account_balance_outlined,
  'percent': Icons.percent,
  'more_horiz': Icons.more_horiz,
  'payments': Icons.payments_outlined,
  'storefront': Icons.storefront_outlined,
  'work': Icons.work_outline,
  'currency_exchange': Icons.currency_exchange,
  'wallet': Icons.wallet_outlined,
  'redeem': Icons.redeem,
  'savings': Icons.savings_outlined,
  'swap_horiz': Icons.swap_horiz,
  'credit_card': Icons.credit_card,
};

IconData categoryIcon(String? name) => _icons[name] ?? Icons.label_outline;

/// Every icon name the app may store (for tests).
Iterable<String> get knownCategoryIconNames => _icons.keys;
