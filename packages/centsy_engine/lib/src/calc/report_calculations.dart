import '../money/currency.dart';
import '../money/money.dart';
import '../money/rounding.dart';
import '../time/calendar_date.dart';
import 'currency_totals.dart';
import 'ledger_calculations.dart';
import 'rate_book.dart';

/// One calendar month of cash flow in one currency (FINANCIAL_ENGINE §6:
/// `income(period)`, `expenses(period)`, `netCashFlow(period)`).
final class MonthFlow {
  const MonthFlow({
    required this.year,
    required this.month,
    required this.income,
    required this.expenses,
  });

  final int year;
  final int month;

  /// Earned (positive). Transfers and equity never count.
  final Money income;

  /// Spent, net of refunds (negative if refunds exceed spending).
  final Money expenses;

  /// Income − expenses.
  Money get net => income - expenses;

  bool get isEmpty => income.isZero && expenses.isZero;

  DatePeriod get period => DatePeriod.month(year, month);

  @override
  bool operator ==(Object other) =>
      other is MonthFlow &&
      other.year == year &&
      other.month == month &&
      other.income == income &&
      other.expenses == expenses;

  @override
  int get hashCode => Object.hash(year, month, income, expenses);

  @override
  String toString() => 'MonthFlow($year-$month, in $income, out $expenses)';
}

/// One category's part of a month's income or spending (top-level
/// categories: children are rolled up into their parent).
final class CategoryShare {
  const CategoryShare({
    required this.categoryId,
    required this.amount,
    required this.previous,
    required this.shareBasisPoints,
  });

  final String categoryId;

  /// This month (display-positive; negative when refunds exceed spending).
  final Money amount;

  /// The month before, for comparison (zero when nothing was recorded).
  final Money previous;

  /// Part of the month's positive total in basis points (10000 = 100 %).
  /// The shares of a list add up to exactly 10000; categories with a zero
  /// or negative amount have 0.
  final int shareBasisPoints;

  /// More (positive) or less (negative) than the month before.
  Money get change => amount - previous;

  @override
  bool operator ==(Object other) =>
      other is CategoryShare &&
      other.categoryId == categoryId &&
      other.amount == amount &&
      other.previous == previous &&
      other.shareBasisPoints == shareBasisPoints;

  @override
  int get hashCode =>
      Object.hash(categoryId, amount, previous, shareBasisPoints);

  @override
  String toString() =>
      'CategoryShare($categoryId, $amount, $shareBasisPoints bp)';
}

/// The monthly report (PRODUCT_REQUIREMENTS §5, Analytics and Reports,
/// Free tier): a month's income, spending and cash flow, where the money
/// went and came from, the month before for comparison and a short trend.
///
/// Figures are in [currency]. Amounts in other currencies count at the
/// user's exchange rates when the report is built with them (M4.5,
/// [ReportCalculator.rateDate]); those without a rate are reported in
/// [otherIncome] and [otherExpenses], never added 1:1 or dropped
/// (FINANCIAL_ENGINE §6, multi-currency).
final class MonthlyReport {
  const MonthlyReport({
    required this.currency,
    required this.trend,
    required this.spending,
    required this.income,
    required this.dailyAverageSpending,
    required this.daysCounted,
    required this.savingsRateBasisPoints,
    required this.otherIncome,
    required this.otherExpenses,
  });

  final Currency currency;

  /// The report's month and the months before it, oldest first; the last
  /// one is the report's month.
  final List<MonthFlow> trend;

  /// Expense categories, largest first (ties by id).
  final List<CategoryShare> spending;

  /// Income categories, largest first (ties by id).
  final List<CategoryShare> income;

  /// Spending per day over [daysCounted]; null for a month that has not
  /// started yet.
  final Money? dailyAverageSpending;

  /// Days of the month so far (the whole month once it is over; 0 before
  /// it starts).
  final int daysCounted;

  /// Share of income kept ((income − expenses) ÷ income) in basis points;
  /// negative when more was spent than came in; null without income.
  final int? savingsRateBasisPoints;

  /// Income and spending recorded in other currencies (not in the totals).
  final CurrencyTotals otherIncome;
  final CurrencyTotals otherExpenses;

  MonthFlow get current => trend.last;

  /// The month before; null when the trend has a single month.
  MonthFlow? get previous => trend.length < 2 ? null : trend[trend.length - 2];

  /// Nothing recorded this month in any currency.
  bool get isEmpty =>
      current.isEmpty && otherIncome.isZero && otherExpenses.isZero;
}

/// Builds [MonthlyReport]s from the engine's [CashFlow] (the same totals
/// the dashboard and budgets use), so report totals equal the engine's by
/// construction. Pure.
final class ReportCalculator {
  const ReportCalculator();

  /// Months in a report's trend, the report's month included.
  static const trendMonths = 6;

  /// The report for the last month of [flows].
  ///
  /// [flows]: one [CashFlow] per consecutive month (category totals rolled
  /// up to top-level categories), oldest first, ending with the report's
  /// month ([year], [month]). [today] decides how many days of the month
  /// count towards the daily average. With [rates], each month's other
  /// currencies are converted at the rate on its [rateDate].
  MonthlyReport monthly({
    required int year,
    required int month,
    required Currency currency,
    required List<CashFlow> flows,
    required CalendarDate today,
    RateBook? rates,
  }) {
    if (flows.isEmpty) throw ArgumentError.value(flows, 'flows', 'Empty');
    final months = [
      for (var i = 0; i < flows.length; i++)
        _shift(year, month, i - flows.length + 1),
    ];
    if (rates != null) {
      flows = [
        for (final (i, f) in flows.indexed)
          f.convertedInto(
            currency,
            rates.on(
              rateDate(DatePeriod.month(months[i].$1, months[i].$2), today),
            ),
          ),
      ];
    }
    final trend = [
      for (final (i, f) in flows.indexed)
        MonthFlow(
          year: months[i].$1,
          month: months[i].$2,
          income: f.income.of(currency),
          expenses: f.expenses.of(currency),
        ),
    ];
    final now = flows.last;
    final before = flows.length < 2 ? null : flows[flows.length - 2];
    final current = trend.last;

    final days = daysCounted(year, month, today);
    return MonthlyReport(
      currency: currency,
      trend: List.unmodifiable(trend),
      spending: shares(
        now.expensesByCategory,
        before?.expensesByCategory ?? const {},
        currency,
      ),
      income: shares(
        now.incomeByCategory,
        before?.incomeByCategory ?? const {},
        currency,
      ),
      dailyAverageSpending: days == 0
          ? null
          : Money(
              roundDivide(
                BigInt.from(current.expenses.minorUnits),
                BigInt.from(days),
              ).toInt(),
              currency,
            ),
      daysCounted: days,
      savingsRateBasisPoints: savingsRate(current.income, current.expenses),
      otherIncome: _others(now.income, currency),
      otherExpenses: _others(now.expenses, currency),
    );
  }

  /// The day whose exchange rates convert figures for [period]: its last
  /// day, or [today] while that is still ahead (rates for days to come
  /// are not known yet).
  static CalendarDate rateDate(DatePeriod period, CalendarDate today) =>
      period.end.isAfter(today) ? today : period.end;

  /// Days of ([year], [month]) up to and including [today]: all of them
  /// once the month is over, none before it starts.
  static int daysCounted(int year, int month, CalendarDate today) {
    final period = DatePeriod.month(year, month);
    if (today.isBefore(period.start)) return 0;
    if (today.isAfter(period.end)) return period.end.day;
    return today.day;
  }

  /// (income − expenses) ÷ income in basis points, rounded half away from
  /// zero; null unless income is positive.
  static int? savingsRate(Money income, Money expenses) {
    if (!income.isPositive) return null;
    return roundDivide(
      BigInt.from((income - expenses).minorUnits) * BigInt.from(10000),
      BigInt.from(income.minorUnits),
    ).toInt();
  }

  /// How much [now] differs from [before] in basis points of [before],
  /// rounded half away from zero; null when [before] is not positive
  /// (no meaningful percentage).
  static int? changeBasisPoints(Money now, Money before) {
    if (!before.isPositive) return null;
    return roundDivide(
      BigInt.from((now - before).minorUnits) * BigInt.from(10000),
      BigInt.from(before.minorUnits),
    ).toInt();
  }

  /// One [CategoryShare] per category with an amount this month (in
  /// [currency]), largest first. Shares split 10000 basis points across
  /// the positive amounts by the largest-remainder method, so they always
  /// add up to 100 %.
  static List<CategoryShare> shares(
    Map<String, CurrencyTotals> now,
    Map<String, CurrencyTotals> before,
    Currency currency,
  ) {
    final rows =
        [
          for (final e in now.entries)
            if (!e.value.of(currency).isZero) (e.key, e.value.of(currency)),
        ]..sort((a, b) {
          final byAmount = b.$2.compareTo(a.$2);
          return byAmount != 0 ? byAmount : a.$1.compareTo(b.$1);
        });
    final positive = [
      for (final r in rows)
        if (r.$2.isPositive) r.$2.minorUnits,
    ];
    final split = positive.isEmpty
        ? const <Money>[]
        : Money(10000, currency).allocate(positive);
    return List.unmodifiable([
      for (final (i, r) in rows.indexed)
        CategoryShare(
          categoryId: r.$1,
          amount: r.$2,
          previous: before[r.$1]?.of(currency) ?? Money.zero(currency),
          shareBasisPoints: i < split.length ? split[i].minorUnits : 0,
        ),
    ]);
  }

  static CurrencyTotals _others(CurrencyTotals totals, Currency currency) =>
      CurrencyTotals({
        for (final e in totals.parts.entries)
          if (e.key != currency) e.key: e.value,
      });

  static (int, int) _shift(int year, int month, int delta) {
    final total = year * 12 + (month - 1) + delta;
    return (total ~/ 12, total % 12 + 1);
  }
}
