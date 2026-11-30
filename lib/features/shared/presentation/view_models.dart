import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

/// Presentation models consumed by screens. Screens never see database
/// rows or postings; they come from the ledger services
/// (providers.dart, live_view_models.dart).
///
/// All amounts are **display amounts** (positive spent/earned/owed).

/// How a transaction reads in lists. [balance] covers opening balances and
/// balance adjustments: neither income nor spending, shown neutrally.
enum TxKind { expense, income, transfer, refund, balance }

@immutable
class AccountSummary {
  const AccountSummary({
    required this.id,
    required this.name,
    required this.kind,
    required this.balance,
    this.institution,
    this.cardColor,
    this.creditLimit,
    this.dueOn,
    this.isArchived = false,
  });

  final String id;
  final String name;
  final AccountKind kind;

  /// Display balance: money held, or amount owed for liabilities.
  final Money balance;
  final String? institution;

  /// The card colour the person chose (ARGB); null: automatic
  /// (accountCardColor in account_style.dart).
  final int? cardColor;
  final Money? creditLimit;
  final CalendarDate? dueOn;

  /// Kept with its history but out of the main lists and pickers.
  final bool isArchived;

  bool get isLiability => kind.accountClass == AccountClass.liability;
}

@immutable
class TransactionListItem {
  const TransactionListItem({
    required this.id,
    required this.date,
    required this.title,
    required this.category,
    required this.categoryIcon,
    required this.account,
    required this.amount,
    required this.kind,
    this.note,
    this.editable = false,
  });

  final String id;
  final CalendarDate date;

  /// Payee, or a description like "BPI → GCash".
  final String title;
  final String category;
  final String categoryIcon;
  final String account;

  /// Positive display amount.
  final Money amount;
  final TxKind kind;
  final String? note;

  /// Whether it can be opened in the editor (expenses, income, refunds
  /// and transfers, splits included; not opening balances or adjustments).
  final bool editable;
}

/// One category's limit and its spending in a month.
@immutable
class BudgetLine {
  const BudgetLine({
    required this.category,
    required this.icon,
    required this.spent,
    required this.limit,
    this.categoryId = '',
    this.otherCurrencies = const [],
  });

  final String categoryId;
  final String category;
  final String? icon;

  /// Net of refunds, subcategories included; in the budget's currency.
  final Money spent;
  final Money limit;

  /// Spending in other currencies: shown, not counted against the limit.
  final List<Money> otherCurrencies;

  BudgetStatus get status => BudgetCalculator.statusOf(spent, limit);
  int get usedBasisPoints =>
      spent.isPositive ? BudgetCalculator.basisPoints(spent, limit) : 0;
}

@immutable
class UpcomingBill {
  const UpcomingBill({
    required this.title,
    required this.dueOn,
    required this.amount,
    required this.icon,
    this.templateId,
    this.kind = TxKind.expense,
    this.caption,
    this.needsAction = false,
  });

  final String title;
  final CalendarDate dueOn;
  final Money amount;
  final String icon;

  /// The recurring template it comes from (null in the prototype data).
  final String? templateId;

  /// Expense, income or transfer (the amount's sign and colour).
  final TxKind kind;

  /// When it is due, in words; null shows the date and days to go.
  final String? caption;

  /// Due and waiting to be recorded or skipped.
  final bool needsAction;
}

@immutable
class CategorySlice {
  const CategorySlice(this.category, this.amount);
  final String category;
  final Money amount;
}

@immutable
class DashboardViewModel {
  const DashboardViewModel({
    required this.today,
    required this.availableToSpend,
    required this.assets,
    required this.netWorth,
    required this.owed,
    required this.monthIncome,
    required this.monthExpenses,
    required this.spendingByCategory,
    required this.accounts,
    required this.budgets,
    required this.upcoming,
    required this.recent,
    this.otherCurrencies = const [],
  });

  final CalendarDate today;

  /// PRODUCT_REQUIREMENTS §6, each with its own label: spendable assets,
  /// total tracked assets ("What you have"), net worth, and outstanding
  /// liabilities ("Owed on cards & loans"). In the base currency.
  final Money availableToSpend;
  final Money assets;
  final Money netWorth;
  final Money owed;

  /// Net worth held in currencies without a rate, shown separately:
  /// amounts are never added across currencies without one; those with a
  /// rate are converted into the figures above (FINANCIAL_ENGINE §6).
  final List<Money> otherCurrencies;
  final Money monthIncome;
  final Money monthExpenses;
  final List<CategorySlice> spendingByCategory;
  final List<AccountSummary> accounts;
  final List<BudgetLine> budgets;
  final List<UpcomingBill> upcoming;
  final List<TransactionListItem> recent;

  Money get monthNet => monthIncome - monthExpenses;
}

@immutable
class RegisterRow {
  const RegisterRow(this.transaction, this.balanceAfter);
  final TransactionListItem transaction;

  /// Display balance of the account after this transaction.
  final Money balanceAfter;
}

@immutable
class AccountDetailViewModel {
  const AccountDetailViewModel(
    this.account,
    this.register, {
    this.hasMore = false,
  });
  final AccountSummary account;

  /// Newest first.
  final List<RegisterRow> register;

  /// Whether older transactions exist beyond [register] (it pages).
  final bool hasMore;
}

/// The Budgets screen for one month.
@immutable
class BudgetsViewModel {
  const BudgetsViewModel({
    required this.year,
    required this.month,
    required this.currency,
    required this.lines,
    required this.totalLimit,
    required this.totalSpent,
    this.hasBudget = true,
    this.startsOn,
  });

  final int year;
  final int month;

  /// The budget's currency (the base currency before one exists).
  final Currency currency;

  /// By category name.
  final List<BudgetLine> lines;
  final Money totalLimit;
  final Money totalSpent;

  /// False until the first limit is set.
  final bool hasBudget;

  /// First day the budget applies; earlier months show no figures.
  final CalendarDate? startsOn;

  bool get beforeStart =>
      startsOn != null && DatePeriod.month(year, month).end.isBefore(startsOn!);
}
