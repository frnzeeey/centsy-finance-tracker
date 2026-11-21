import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

/// Maps stored icon names (Material Icons names, e.g. in DefaultCategories)
/// to glyphs. Flutter cannot look icons up by name at runtime, so every
/// name the app stores must be listed here.
const _icons = <String, IconData>{
  'restaurant': Symbols.restaurant_rounded,
  'local_grocery_store': Symbols.local_grocery_store_rounded,
  'lunch_dining': Symbols.lunch_dining_rounded,
  'local_cafe': Symbols.local_cafe_rounded,
  'directions_bus': Symbols.directions_bus_rounded,
  'commute': Symbols.commute_rounded,
  'local_gas_station': Symbols.local_gas_station_rounded,
  'local_taxi': Symbols.local_taxi_rounded,
  'receipt_long': Symbols.receipt_long_rounded,
  'bolt': Symbols.bolt_rounded,
  'water_drop': Symbols.water_drop_rounded,
  'wifi': Symbols.wifi_rounded,
  'home': Symbols.home_rounded,
  'shopping_bag': Symbols.shopping_bag_rounded,
  'medical_services': Symbols.medical_services_rounded,
  'school': Symbols.school_rounded,
  'movie': Symbols.movie_rounded,
  'spa': Symbols.spa_rounded,
  'volunteer_activism': Symbols.volunteer_activism_rounded,
  'shield': Symbols.shield_rounded,
  'flight': Symbols.flight_rounded,
  'favorite': Symbols.favorite_rounded,
  'account_balance': Symbols.account_balance_rounded,
  'percent': Symbols.percent_rounded,
  'more_horiz': Symbols.more_horiz_rounded,
  'payments': Symbols.payments_rounded,
  'storefront': Symbols.storefront_rounded,
  'work': Symbols.work_rounded,
  'currency_exchange': Symbols.currency_exchange_rounded,
  'wallet': Symbols.wallet_rounded,
  'redeem': Symbols.redeem_rounded,
  'savings': Symbols.savings_rounded,
  'swap_horiz': Symbols.swap_horiz_rounded,
  'credit_card': Symbols.credit_card_rounded,
};

IconData categoryIcon(String? name) => _icons[name] ?? Symbols.label_rounded;

/// Every icon name the app may store (for tests).
Iterable<String> get knownCategoryIconNames => _icons.keys;
