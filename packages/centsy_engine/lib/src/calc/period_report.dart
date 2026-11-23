import '../money/currency.dart';
import '../money/money.dart';
import '../money/rounding.dart';
import '../time/calendar_date.dart';
import 'currency_totals.dart';
import 'ledger_calculations.dart';
import 'rate_book.dart';
import 'report_calculations.dart';

/// How a report's period is split for its chart.
enum ReportGrouping {
  /// One bar per day (periods of up to 31 days).
  day,

  /// One bar per calendar month (periods spanning up to 24 months).
  month,

  /// One bar per calendar year (longer periods).
  year,
}

/// The dates a report over [period] covers and compares with (M4.5,
/// PRODUCT_REQUIREMENTS §5: year over year, custom periods). Pure date
/// rules, decided here so the service and the screens never do date
/// arithmetic of their own.
///
/// - [previous]: the period just before. A period of whole calendar
///   months (a month, a quarter, a year) steps back by the same number of
///   whole months (November → October, 2026 → 2025); any other period by
///   the same number of days.
/// - [lastYear]: the same dates a year earlier. A month end stays a month
///   end (Feb 1–29, 2028 → Feb 1–28, 2027); other days that don't exist
///   become the month's last day.
/// - While [period] is under way, comparisons are like for like: both
///   cover only as much as has passed ([counted]). November 1–23 compares
///   with October 1–23 and with November 1–23 last year. Before the period
///   starts, and once it is over, they cover the whole period.
final class ReportPlan {
  ReportPlan._({
    required this.period,
    required this.counted,
    required this.previous,
    required this.lastYear,
    required this.grouping,
    required this.buckets,
    required this.lastYearBuckets,
  });

  factory ReportPlan.of(DatePeriod period, CalendarDate today) {
    final counted = today.isBefore(period.start)
        ? null
        : DatePeriod(
            period.start,
            today.isBefore(period.end) ? today : period.end,
          );
    final span = counted ?? period;
    final months = wholeMonthsIn(period);
    final days = daysIn(period);
    final DatePeriod previous = months != null
        ? DatePeriod(
            shiftMonths(span.start, -months),
            shiftMonths(span.end, -months, keepMonthEnd: true),
          )
        : DatePeriod(span.start.addDays(-days), span.end.addDays(-days));
    final grouping = groupingFor(period);
    final buckets = bucketsOf(period, grouping);
    return ReportPlan._(
      period: period,
      counted: counted,
      previous: previous,
      lastYear: yearEarlier(span),
      grouping: grouping,
      buckets: buckets,
      lastYearBuckets: List.unmodifiable([
        for (final b in buckets) yearEarlier(b),
      ]),
    );
  }

  /// What the report is about.
  final DatePeriod period;

  /// The part of [period] up to and including today; null before it
  /// starts, [period] itself once it is over.
  final DatePeriod? counted;

  /// The period before, over the same span as [counted] (whole when the
  /// period has not started or is over).
  final DatePeriod previous;

  /// The same dates a year earlier, over the same span as [counted].
  final DatePeriod lastYear;

  final ReportGrouping grouping;

  /// [period] split by [grouping], oldest first, the first and last
  /// clipped to the period.
  final List<DatePeriod> buckets;

  /// Each of [buckets] a year earlier (whole, even while under way).
  final List<DatePeriod> lastYearBuckets;

  bool get hasStarted => counted != null;

  /// Today is inside [period] (and not its last day).
  bool get isUnderWay => counted != null && counted != period;

  /// The period before is the same as last year (a whole year).
  bool get previousIsLastYear => previous == lastYear;

  /// Days in [period], both ends included.
  static int daysIn(DatePeriod p) => p.start.daysUntil(p.end) + 1;

  /// How many calendar months [p] covers when it starts on a 1st and
  /// ends on a month's last day; null otherwise.
  static int? wholeMonthsIn(DatePeriod p) {
    if (p.start.day != 1) return null;
    if (p.end.day != CalendarDate.daysInMonth(p.end.year, p.end.month)) {
      return null;
    }
    return _monthsSpanned(p);
  }

  /// [d] moved by [months] calendar months. A day the target month lacks
  /// becomes its last day (Mar 31 − 1 month → Feb 28); with
  /// [keepMonthEnd], a month's last day stays the last day (Feb 28, 2027
  /// − 12 months → Feb 29, 2026 is not a date, so Feb 28; Feb 28, 2025 −
  /// 12 months → Feb 29, 2024).
  static CalendarDate shiftMonths(
    CalendarDate d,
    int months, {
    bool keepMonthEnd = false,
  }) {
    final total = d.year * 12 + (d.month - 1) + months;
    final year = total ~/ 12;
    final month = total % 12 + 1;
    final last = CalendarDate.daysInMonth(year, month);
    final atEnd =
        keepMonthEnd && d.day == CalendarDate.daysInMonth(d.year, d.month);
    return CalendarDate(year, month, atEnd || d.day > last ? last : d.day);
  }

  /// [p] a year earlier (see [lastYear]).
  static DatePeriod yearEarlier(DatePeriod p) => DatePeriod(
    shiftMonths(p.start, -12),
    shiftMonths(p.end, -12, keepMonthEnd: true),
  );

  /// Days up to 31 days, months up to 24 months spanned, years beyond.
  static ReportGrouping groupingFor(DatePeriod p) {
    if (daysIn(p) <= 31) return ReportGrouping.day;
    if (_monthsSpanned(p) <= 24) return ReportGrouping.month;
    return ReportGrouping.year;
  }

  /// [p] split into days, calendar months or calendar years, oldest
  /// first; the first and last pieces are clipped to [p].
  static List<DatePeriod> bucketsOf(DatePeriod p, ReportGrouping grouping) {
    final out = <DatePeriod>[];
    var start = p.start;
    while (!start.isAfter(p.end)) {
      final CalendarDate end = switch (grouping) {
        ReportGrouping.day => start,
        ReportGrouping.month => CalendarDate(
          start.year,
          start.month,
          CalendarDate.daysInMonth(start.year, start.month),
        ),
        ReportGrouping.year => CalendarDate(start.year, 12, 31),
      };
      final clipped = end.isAfter(p.end) ? p.end : end;
      out.add(DatePeriod(start, clipped));
      start = clipped.addDays(1);
    }
    return List.unmodifiable(out);
  }

  static int _monthsSpanned(DatePeriod p) =>
      (p.end.year * 12 + p.end.month) - (p.start.year * 12 + p.start.month) + 1;
}

/// Income and spending over a [period] in one currency.
final class PeriodFlow {
  const PeriodFlow({
    required this.period,
    required this.income,
    required this.expenses,
  });

  final DatePeriod period;

  /// Earned (positive). Transfers and equity never count.
  final Money income;

  /// Spent, net of refunds (negative if refunds exceed spending).
  final Money expenses;

  Money get net => income - expenses;

  bool get isEmpty => income.isZero && expenses.isZero;

  @override
  bool operator ==(Object other) =>
      other is PeriodFlow &&
      other.period == period &&
      other.income == income &&
      other.expenses == expenses;

  @override
  int get hashCode => Object.hash(period, income, expenses);

  @override
  String toString() => 'PeriodFlow($period, in $income, out $expenses)';
}

/// One bar of a report's chart: a piece of the period and the same dates
/// a year earlier.
final class ReportBucket {
  const ReportBucket(this.current, this.lastYear);

  final PeriodFlow current;
  final PeriodFlow lastYear;

  @override
  bool operator ==(Object other) =>
      other is ReportBucket &&
      other.current == current &&
      other.lastYear == lastYear;

  @override
  int get hashCode => Object.hash(current, lastYear);
}

/// One top-level category of a period report, with what it compares with.
final class CategoryChange {
  const CategoryChange({
    required this.categoryId,
    required this.amount,
    required this.amountSoFar,
    required this.previous,
    required this.lastYear,
    required this.shareBasisPoints,
  });

  final String categoryId;

  /// The whole period (display-positive; negative when refunds exceed
  /// spending).
  final Money amount;

  /// Up to today: what the comparisons use (equal to [amount] once the
  /// period is over; zero before it starts).
  final Money amountSoFar;

  /// The period before and the same dates last year, over the same span
  /// as [amountSoFar] ([ReportPlan.previous], [ReportPlan.lastYear]).
  final Money previous;
  final Money lastYear;

  /// Part of the period's positive total (see [CategoryShare]).
  final int shareBasisPoints;

  Money get changeFromPrevious => amountSoFar - previous;
  Money get changeFromLastYear => amountSoFar - lastYear;

  @override
  bool operator ==(Object other) =>
      other is CategoryChange &&
      other.categoryId == categoryId &&
      other.amount == amount &&
      other.amountSoFar == amountSoFar &&
      other.previous == previous &&
      other.lastYear == lastYear &&
      other.shareBasisPoints == shareBasisPoints;

  @override
  int get hashCode => Object.hash(
    categoryId,
    amount,
    amountSoFar,
    previous,
    lastYear,
    shareBasisPoints,
  );

  @override
  String toString() => 'CategoryChange($categoryId, $amount)';
}

/// A report over any period (M4.5; PRODUCT_REQUIREMENTS §5, Analytics:
/// year over year and custom periods, Pro): income, spending and cash
/// flow, the period before and the same dates last year, where the money
/// went and came from, and a chart of the period with last year beside it.
///
/// Figures are in [currency]. Other currencies count at the user's rate on
/// the last day each figure covers, or today while that is ahead
/// ([ReportCalculator.rateDate]); amounts without a rate are kept apart in
/// [otherIncome] and [otherExpenses] (whole period), never added 1:1.
final class PeriodReport {
  const PeriodReport({
    required this.currency,
    required this.plan,
    required this.current,
    required this.soFar,
    required this.previous,
    required this.lastYear,
    required this.buckets,
    required this.spending,
    required this.income,
    required this.dailyAverageSpending,
    required this.savingsRateBasisPoints,
    required this.otherIncome,
    required this.otherExpenses,
  });

  final Currency currency;
  final ReportPlan plan;

  /// The whole period, transactions dated ahead of today included (as on
  /// the dashboard and the monthly report).
  final PeriodFlow current;

  /// Up to today ([ReportPlan.counted]); null before the period starts.
  /// Comparisons use this, against [previous] and [lastYear].
  final PeriodFlow? soFar;

  final PeriodFlow previous;
  final PeriodFlow lastYear;

  /// One per [ReportPlan.buckets].
  final List<ReportBucket> buckets;

  /// Expense and income categories, largest first (ties by id).
  final List<CategoryChange> spending;
  final List<CategoryChange> income;

  /// Spending up to today per day passed; null before the period starts.
  final Money? dailyAverageSpending;

  /// Share of the period's income kept, in basis points; null without
  /// income ([ReportCalculator.savingsRate]).
  final int? savingsRateBasisPoints;

  final CurrencyTotals otherIncome;
  final CurrencyTotals otherExpenses;

  DatePeriod get period => plan.period;

  /// Days of the period up to today (0 before it starts).
  int get daysCounted {
    final c = plan.counted;
    return c == null ? 0 : ReportPlan.daysIn(c);
  }

  /// Nothing recorded in the period in any currency.
  bool get isEmpty =>
      current.isEmpty && otherIncome.isZero && otherExpenses.isZero;
}

/// Builds [PeriodReport]s from the engine's [CashFlow]s for the dates of a
/// [ReportPlan], so every figure equals the engine's totals for those
/// dates by construction. Pure.
final class PeriodReportCalculator {
  const PeriodReportCalculator();

  /// [current] covers `plan.period`, [soFar] `plan.counted` (null before
  /// the period starts), [previous] and [lastYear] the plan's comparison
  /// dates, and [buckets] / [lastYearBuckets] one per bucket. Category
  /// totals must be rolled up to top-level categories. Each flow is
  /// converted with [rates] on its own [ReportCalculator.rateDate].
  PeriodReport build({
    required ReportPlan plan,
    required Currency currency,
    required CalendarDate today,
    required CashFlow current,
    required CashFlow? soFar,
    required CashFlow previous,
    required CashFlow lastYear,
    required List<CashFlow> buckets,
    required List<CashFlow> lastYearBuckets,
    RateBook? rates,
  }) {
    if ((soFar == null) != (plan.counted == null)) {
      throw ArgumentError.value(soFar, 'soFar', 'Must match plan.counted');
    }
    if (buckets.length != plan.buckets.length ||
        lastYearBuckets.length != plan.lastYearBuckets.length) {
      throw ArgumentError('One flow per bucket expected');
    }
    final book = rates ?? RateBook.empty;
    CashFlow convert(CashFlow f, DatePeriod p) =>
        f.convertedInto(currency, book.on(ReportCalculator.rateDate(p, today)));
    PeriodFlow flowOf(CashFlow f, DatePeriod p) => PeriodFlow(
      period: p,
      income: f.income.of(currency),
      expenses: f.expenses.of(currency),
    );

    final now = convert(current, plan.period);
    final counted = plan.counted;
    final sofar = soFar == null || counted == null
        ? null
        : convert(soFar, counted);
    final before = convert(previous, plan.previous);
    final yearAgo = convert(lastYear, plan.lastYear);

    final nowFlow = flowOf(now, plan.period);
    final soFarFlow = sofar == null || counted == null
        ? null
        : flowOf(sofar, counted);

    List<CategoryChange> changes(
      Map<String, CurrencyTotals> Function(CashFlow) pick,
    ) {
      final shares = ReportCalculator.shares(pick(now), pick(before), currency);
      Money of(CashFlow? f, String id) =>
          (f == null ? null : pick(f)[id])?.of(currency) ??
          Money.zero(currency);
      return List.unmodifiable([
        for (final s in shares)
          CategoryChange(
            categoryId: s.categoryId,
            amount: s.amount,
            amountSoFar: of(sofar, s.categoryId),
            previous: s.previous,
            lastYear: of(yearAgo, s.categoryId),
            shareBasisPoints: s.shareBasisPoints,
          ),
      ]);
    }

    final days = counted == null ? 0 : ReportPlan.daysIn(counted);
    return PeriodReport(
      currency: currency,
      plan: plan,
      current: nowFlow,
      soFar: soFarFlow,
      previous: flowOf(before, plan.previous),
      lastYear: flowOf(yearAgo, plan.lastYear),
      buckets: List.unmodifiable([
        for (var i = 0; i < buckets.length; i++)
          ReportBucket(
            flowOf(convert(buckets[i], plan.buckets[i]), plan.buckets[i]),
            flowOf(
              convert(lastYearBuckets[i], plan.lastYearBuckets[i]),
              plan.lastYearBuckets[i],
            ),
          ),
      ]),
      spending: changes((f) => f.expensesByCategory),
      income: changes((f) => f.incomeByCategory),
      dailyAverageSpending: soFarFlow == null
          ? null
          : Money(
              roundDivide(
                BigInt.from(soFarFlow.expenses.minorUnits),
                BigInt.from(days),
              ).toInt(),
              currency,
            ),
      savingsRateBasisPoints: ReportCalculator.savingsRate(
        nowFlow.income,
        nowFlow.expenses,
      ),
      otherIncome: _others(now.income, currency),
      otherExpenses: _others(now.expenses, currency),
    );
  }

  static CurrencyTotals _others(CurrencyTotals totals, Currency currency) =>
      CurrencyTotals({
        for (final e in totals.parts.entries)
          if (e.key != currency) e.key: e.value,
      });
}
