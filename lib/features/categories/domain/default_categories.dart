import 'package:centsy_engine/centsy_engine.dart';

/// A starter category. [icon] is a Material Symbols Rounded name
/// (BRAND_IDENTITY §7). Names are English until localization (ARB) lands.
final class DefaultCategory {
  const DefaultCategory(
    this.key,
    this.name,
    this.icon, {
    this.children = const [],
  });

  /// Stable identifier for onboarding selection ("pick starter categories").
  final String key;
  final String name;
  final String icon;
  final List<DefaultCategory> children;
}

/// Starter categories tuned for the Philippines (PRODUCT_REQUIREMENTS §3).
abstract final class DefaultCategories {
  static const expense = <DefaultCategory>[
    DefaultCategory(
      'food',
      'Food',
      'restaurant',
      children: [
        DefaultCategory('food.groceries', 'Groceries', 'local_grocery_store'),
        DefaultCategory('food.dining', 'Dining Out', 'lunch_dining'),
        DefaultCategory('food.coffee', 'Coffee & Snacks', 'local_cafe'),
      ],
    ),
    DefaultCategory(
      'transport',
      'Transportation',
      'directions_bus',
      children: [
        DefaultCategory('transport.fare', 'Commute & Fare', 'commute'),
        DefaultCategory('transport.fuel', 'Fuel', 'local_gas_station'),
        DefaultCategory('transport.ride', 'Ride-hailing', 'local_taxi'),
      ],
    ),
    DefaultCategory(
      'bills',
      'Bills & Utilities',
      'receipt_long',
      children: [
        DefaultCategory('bills.electricity', 'Electricity', 'bolt'),
        DefaultCategory('bills.water', 'Water', 'water_drop'),
        DefaultCategory('bills.internet', 'Internet & Mobile Load', 'wifi'),
      ],
    ),
    DefaultCategory('housing', 'Rent & Housing', 'home'),
    DefaultCategory('shopping', 'Shopping', 'shopping_bag'),
    DefaultCategory('health', 'Health & Medicine', 'medical_services'),
    DefaultCategory('education', 'Education', 'school'),
    DefaultCategory('entertainment', 'Entertainment', 'movie'),
    DefaultCategory('personal', 'Personal Care', 'spa'),
    DefaultCategory('family', 'Family & Gifts', 'volunteer_activism'),
    DefaultCategory('insurance', 'Insurance', 'shield'),
    DefaultCategory('travel', 'Travel', 'flight'),
    DefaultCategory('giving', 'Donations & Church', 'favorite'),
    DefaultCategory('fees', 'Bank Fees & Charges', 'account_balance'),
    DefaultCategory('interest', 'Interest & Finance Charges', 'percent'),
    DefaultCategory('other_expense', 'Other Expenses', 'more_horiz'),
  ];

  static const income = <DefaultCategory>[
    DefaultCategory('salary', 'Salary', 'payments'),
    DefaultCategory('business', 'Business', 'storefront'),
    DefaultCategory('freelance', 'Freelance', 'work'),
    DefaultCategory('remittance', 'Remittance', 'currency_exchange'),
    DefaultCategory('allowance', 'Allowance', 'wallet'),
    DefaultCategory('gifts_received', 'Gifts Received', 'redeem'),
    DefaultCategory('interest_rewards', 'Interest & Rewards', 'savings'),
    DefaultCategory('other_income', 'Other Income', 'more_horiz'),
  ];

  static List<DefaultCategory> of(CategoryKind kind) => switch (kind) {
    CategoryKind.expense => expense,
    CategoryKind.income => income,
    CategoryKind.equity => const [],
  };
}
