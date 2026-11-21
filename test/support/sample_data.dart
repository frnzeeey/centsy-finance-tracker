import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/view_models.dart';

Money _p(int minor) => Money(minor, Currencies.php);

/// Realistic sample data for the M1.4 prototypes: "Mika", a salaried
/// employee in Manila (PRODUCT_REQUIREMENTS §3). Fixed "today" keeps
/// golden images deterministic. Replaced by ledger-backed providers in
/// Phase 3; screens are unchanged.
abstract final class SampleData {
  static final today = CalendarDate(2026, 11, 21);

  static final accounts = [
    AccountSummary(
      id: 'cash',
      name: 'Cash',
      kind: AccountKind.cash,
      balance: _p(235000),
    ),
    AccountSummary(
      id: 'gcash',
      name: 'GCash',
      kind: AccountKind.ewallet,
      balance: _p(482050),
      institution: 'GCash',
    ),
    AccountSummary(
      id: 'maya',
      name: 'Maya',
      kind: AccountKind.ewallet,
      balance: _p(120000),
      institution: 'Maya',
    ),
    AccountSummary(
      id: 'bpi',
      name: 'BPI Savings',
      kind: AccountKind.bank,
      balance: _p(4362950),
      institution: 'BPI',
    ),
    AccountSummary(
      id: 'bdo-card',
      name: 'BDO Credit Card',
      kind: AccountKind.creditCard,
      balance: _p(874000),
      institution: 'BDO',
      creditLimit: _p(5000000),
      dueOn: CalendarDate(2026, 12, 5),
    ),
  ];

  static TransactionListItem _t(
    String id,
    int day,
    String title,
    String category,
    String icon,
    String account,
    int minor,
    TxKind kind, {
    String? note,
  }) => TransactionListItem(
    id: id,
    date: CalendarDate(2026, 11, day),
    title: title,
    category: category,
    categoryIcon: icon,
    account: account,
    amount: _p(minor),
    kind: kind,
    note: note,
  );

  static final transactions = [
    _t(
      't01',
      21,
      'Jollibee',
      'Dining Out',
      'lunch_dining',
      'GCash',
      28900,
      TxKind.expense,
    ),
    _t(
      't02',
      21,
      'Grab',
      'Ride-hailing',
      'local_taxi',
      'GCash',
      21400,
      TxKind.expense,
    ),
    _t(
      't03',
      20,
      'SM Supermarket',
      'Groceries',
      'local_grocery_store',
      'BDO Credit Card',
      234675,
      TxKind.expense,
      note: 'Weekly groceries',
    ),
    _t(
      't04',
      20,
      'BPI → GCash',
      'Transfer',
      'swap_horiz',
      'BPI Savings',
      200000,
      TxKind.transfer,
    ),
    _t(
      't05',
      19,
      'Meralco',
      'Electricity',
      'bolt',
      'BPI Savings',
      241000,
      TxKind.expense,
    ),
    _t(
      't06',
      18,
      'Lazada refund',
      'Shopping',
      'shopping_bag',
      'BDO Credit Card',
      49900,
      TxKind.refund,
      note: 'Returned headphones',
    ),
    _t(
      't07',
      18,
      'Shopee',
      'Shopping',
      'shopping_bag',
      'BDO Credit Card',
      189900,
      TxKind.expense,
    ),
    _t(
      't08',
      17,
      'Freelance client',
      'Freelance',
      'work',
      'BPI Savings',
      650000,
      TxKind.income,
    ),
    _t(
      't09',
      16,
      'Globe load',
      'Internet & Mobile Load',
      'wifi',
      'GCash',
      29900,
      TxKind.expense,
    ),
    _t(
      't10',
      15,
      'Salary',
      'Salary',
      'payments',
      'BPI Savings',
      3000000,
      TxKind.income,
    ),
    _t(
      't11',
      15,
      'BDO card payment',
      'Card payment',
      'credit_card',
      'BPI Savings',
      500000,
      TxKind.transfer,
    ),
    _t(
      't12',
      14,
      'Mercury Drug',
      'Health & Medicine',
      'medical_services',
      'Cash',
      35600,
      TxKind.expense,
    ),
  ];

  static final budgets = [
    BudgetLine(
      category: 'Food',
      icon: 'restaurant',
      spent: _p(685000),
      limit: _p(1000000),
    ),
    BudgetLine(
      category: 'Transportation',
      icon: 'directions_bus',
      spent: _p(258000),
      limit: _p(300000),
    ),
    BudgetLine(
      category: 'Shopping',
      icon: 'shopping_bag',
      spent: _p(560000),
      limit: _p(500000),
    ),
    BudgetLine(
      category: 'Bills & Utilities',
      icon: 'receipt_long',
      spent: _p(321000),
      limit: _p(450000),
    ),
    BudgetLine(
      category: 'Entertainment',
      icon: 'movie',
      spent: _p(18000),
      limit: _p(150000),
    ),
  ];

  static DashboardViewModel dashboard() {
    final assets = accounts.where((a) => !a.isLiability);
    final owed = Money.sum(
      accounts.where((a) => a.isLiability).map((a) => a.balance),
      Currencies.php,
    );
    final available = Money.sum(assets.map((a) => a.balance), Currencies.php);
    return DashboardViewModel(
      today: today,
      availableToSpend: available,
      assets: available,
      netWorth: available - owed,
      owed: owed,
      monthIncome: _p(3650000),
      monthExpenses: _p(1877600),
      spendingByCategory: [
        CategorySlice('Food', _p(685000)),
        CategorySlice('Shopping', _p(560000)),
        CategorySlice('Bills & Utilities', _p(321000)),
        CategorySlice('Transportation', _p(258000)),
        CategorySlice('Other', _p(53600)),
      ],
      accounts: accounts,
      budgets: [...budgets]..sort((a, b) => _ratio(b).compareTo(_ratio(a))),
      upcoming: [
        UpcomingBill(
          title: 'PLDT Fibr',
          dueOn: CalendarDate(2026, 11, 25),
          amount: _p(169900),
          icon: 'wifi',
        ),
        UpcomingBill(
          title: 'Rent',
          dueOn: CalendarDate(2026, 12, 1),
          amount: _p(800000),
          icon: 'home',
        ),
        UpcomingBill(
          title: 'BDO Credit Card',
          dueOn: CalendarDate(2026, 12, 5),
          amount: _p(874000),
          icon: 'credit_card',
        ),
      ],
      recent: transactions.take(6).toList(),
    );
  }

  /// Spent/limit in basis points for sorting (integers only).
  static int _ratio(BudgetLine l) =>
      l.spent.minorUnits * 10000 ~/ l.limit.minorUnits;

  /// Effect of [t] on [account]'s display balance (money held, or owed
  /// for liabilities). Sample transfers listed under an account are
  /// outgoing from it.
  static Money displayEffect(TransactionListItem t, AccountSummary account) {
    final a = t.amount;
    if (account.isLiability) {
      return switch (t.kind) {
        TxKind.expense || TxKind.balance => a, // more owed
        TxKind.refund || TxKind.income || TxKind.transfer => -a,
      };
    }
    return switch (t.kind) {
      TxKind.income || TxKind.refund || TxKind.balance => a,
      TxKind.expense || TxKind.transfer => -a,
    };
  }

  static AccountDetailViewModel? accountDetail(String id) {
    final account = accounts.where((a) => a.id == id).firstOrNull;
    if (account == null) return null;
    final rows = <RegisterRow>[];
    var balance = account.balance;
    for (final t in transactions.where((t) => t.account == account.name)) {
      rows.add(RegisterRow(t, balance));
      // Walk back in time: balance before = balance after − effect.
      balance -= displayEffect(t, account);
    }
    return AccountDetailViewModel(account, rows);
  }

  static BudgetsViewModel budgetsFor(int year, int month) => BudgetsViewModel(
    year: year,
    month: month,
    lines: year == 2026 && month == 11 ? budgets : const [],
  );
}
