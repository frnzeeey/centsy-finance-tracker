import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../core/database/centsy_database.dart';
import '../../shared/presentation/date_style.dart';
import 'analytics_view_model.dart';

/// Which report the Analytics screen shows (M4.5b).
enum ReportRange {
  /// The monthly report (Free).
  month,

  /// A calendar year against the year before (Pro).
  year,

  /// Any dates (Pro).
  custom,
}

/// What the Year and Custom views show: the engine's [PeriodReport] with
/// category names and its comparisons in words. Built by
/// [periodReportViewModelOf]; screens never do date or money arithmetic.
@immutable
class PeriodReportViewModel {
  const PeriodReportViewModel({
    required this.report,
    required this.spending,
    required this.income,
  });

  final PeriodReport report;

  /// Expense and income categories (top level), largest first.
  final List<PeriodCategoryLine> spending;
  final List<PeriodCategoryLine> income;

  ReportPlan get plan => report.plan;
  DatePeriod get period => report.period;
  PeriodFlow get current => report.current;

  /// "2026", "Sep 1 – Nov 30, 2026".
  String get title => periodLabel(period);

  bool get isEmpty => report.isEmpty;
  bool get hasStarted => plan.hasStarted;

  /// Today is inside the period: comparisons cover only the days so far.
  bool get isUnderWay => plan.isUnderWay;

  /// "Jan 1 – Nov 23, 2025": what last year's figures cover.
  String get lastYearLabel => periodLabel(plan.lastYear);

  /// What the period before covers; null when it is last year (a whole
  /// year), so the same comparison isn't made twice.
  String? get previousLabel =>
      plan.previousIsLastYear ? null : periodLabel(plan.previous);

  /// The period against the same dates last year, then against the period
  /// before (unless that is last year), in words:
  /// "Spending so far: ₱1,200.00 less than Jan 1 – Nov 23, 2025 (−8%)".
  /// Like for like, so a percentage is given even while under way. A
  /// comparison period with nothing recorded is said once ("Nothing
  /// recorded in 2025 to compare with") rather than as differences from
  /// zero. Empty before the period starts.
  List<String> get comparisons => [
    ..._comparisonsWith(report.lastYear, lastYearLabel),
    if (previousLabel case final name?)
      ..._comparisonsWith(report.previous, name),
  ];

  List<String> _comparisonsWith(PeriodFlow before, String name) {
    final soFar = report.soFar;
    if (soFar == null || (soFar.isEmpty && before.isEmpty)) return const [];
    if (before.isEmpty) return ['Nothing recorded in $name to compare with'];
    return [
      ?_compare('Spending', (f) => f.expenses, before, name),
      ?_compare('Income', (f) => f.income, before, name),
    ];
  }

  String? _compare(
    String what,
    Money Function(PeriodFlow) pick,
    PeriodFlow before,
    String name,
  ) {
    final soFar = report.soFar;
    if (soFar == null) return null;
    final now = pick(soFar);
    final then = pick(before);
    if (now.isZero && then.isZero) return null;
    final label = isUnderWay ? '$what so far' : what;
    if (now == then) return '$label: the same as $name';
    final diff = const MoneyFormatter().format((now - then).abs);
    final direction = now > then ? 'more' : 'less';
    final bp = ReportCalculator.changeBasisPoints(now, then);
    final pct = bp == null ? '' : ' (${signedPercentText(bp)})';
    return '$label: $diff $direction than $name$pct';
  }

  /// "You kept 23% of what came in", or null without income.
  String? get savingsSentence {
    final rate = report.savingsRateBasisPoints;
    if (rate == null) return null;
    if (rate >= 0) return 'You kept ${percentText(rate)} of what came in';
    final over = const MoneyFormatter().format(-current.net);
    return 'You spent $over more than came in';
  }

  /// "Average spending ₱588.39 a day (so far)"; null before the period
  /// starts or without spending.
  String? get dailyAverageSentence {
    final average = report.dailyAverageSpending;
    final soFar = report.soFar;
    if (average == null || soFar == null || !soFar.expenses.isPositive) {
      return null;
    }
    final text = const MoneyFormatter().format(average);
    return 'Average spending $text a day${isUnderWay ? ' so far' : ''}';
  }

  /// "2026 by month", "By day".
  String get chartTitle => switch (plan.grouping) {
    ReportGrouping.day => 'By day',
    ReportGrouping.month => 'By month',
    ReportGrouping.year => 'By year',
  };

  /// The chart's bars, one per [ReportPlan.buckets].
  List<ComparisonBar> bars(ComparisonMeasure measure) => [
    for (final b in report.buckets)
      ComparisonBar(
        label: bucketLabel(b.current.period, plan.grouping),
        spokenLabel: periodLabel(b.current.period),
        current: measure == ComparisonMeasure.spent
            ? b.current.expenses
            : b.current.income,
        lastYear: measure == ComparisonMeasure.spent
            ? b.lastYear.expenses
            : b.lastYear.income,
        period: b.current.period,
      ),
  ];

  /// Income and spending in other currencies (not converted).
  List<String> get otherCurrencyNotes => [
    for (final m in report.otherIncome.parts.values)
      'Also received ${const MoneyFormatter().format(m)}',
    for (final m in report.otherExpenses.parts.values)
      'Also spent ${const MoneyFormatter().format(m)}',
  ];
}

/// What [PeriodReportViewModel.bars] measures.
enum ComparisonMeasure { spent, income }

/// One bar pair of the comparison chart: a piece of the period and the
/// same dates a year earlier.
@immutable
class ComparisonBar {
  const ComparisonBar({
    required this.label,
    required this.spokenLabel,
    required this.current,
    required this.lastYear,
    required this.period,
  });

  /// Under the bars ("Oct", "23", "2025").
  final String label;

  /// For screen readers ("October 2026").
  final String spokenLabel;
  final Money current;
  final Money lastYear;
  final DatePeriod period;
}

/// One category row of a period report.
@immutable
class PeriodCategoryLine {
  const PeriodCategoryLine({
    required this.change,
    required this.name,
    required this.icon,
  });

  final CategoryChange change;
  final String name;
  final String? icon;

  String get categoryId => change.categoryId;
  Money get amount => change.amount;
  int get shareBasisPoints => change.shareBasisPoints;
}

/// Combines the engine's [report] with category names and icons.
PeriodReportViewModel periodReportViewModelOf({
  required PeriodReport report,
  required Map<String, CategoryRow> categories,
}) {
  List<PeriodCategoryLine> lines(List<CategoryChange> changes) => [
    for (final c in changes)
      PeriodCategoryLine(
        change: c,
        name: categories[c.categoryId]?.name ?? 'Other',
        icon: categories[c.categoryId]?.icon,
      ),
  ];
  return PeriodReportViewModel(
    report: report,
    spending: List.unmodifiable(lines(report.spending)),
    income: List.unmodifiable(lines(report.income)),
  );
}

/// A category's caption: its share and how it compares with the same
/// dates last year ("37% of spending · ₱500.00 more than last year").
/// While the period is under way the comparison is "so far"; before it
/// starts there is none.
String periodCategoryCaption(
  PeriodCategoryLine l, {
  required String total,
  required bool hasStarted,
  required bool isUnderWay,
}) {
  final share = l.amount.isPositive
      ? '${percentText(l.shareBasisPoints)} of $total'
      : 'Refunds were more than spending';
  if (!hasStarted) return share;
  final c = l.change;
  final when = isUnderWay ? 'this time last year' : 'last year';
  if (c.lastYear.isZero && c.amountSoFar.isZero) return share;
  if (c.lastYear.isZero) return '$share · none $when';
  final diff = c.changeFromLastYear;
  if (diff.isZero) return '$share · same as $when';
  final text = const MoneyFormatter().format(diff.abs);
  return '$share · $text ${diff.isPositive ? 'more' : 'less'} than $when';
}

/// A period in words, in the user's date style: "2026" (a calendar year),
/// "October 2026" (a calendar month), "Nov 23, 2026" (one day),
/// "Sep 1 – Nov 23, 2026" (within a year) or "Dec 1, 2025 – Jan 31, 2026".
String periodLabel(DatePeriod p) {
  final s = p.start;
  final e = p.end;
  if (s.month == 1 && s.day == 1 && e.month == 12 && e.day == 31) {
    return s.year == e.year ? '${s.year}' : '${s.year} – ${e.year}';
  }
  final months = ReportPlan.wholeMonthsIn(p);
  if (months == 1) {
    return DateFormat('MMMM y').format(DateTime(s.year, s.month));
  }
  final style = DateStyle.current;
  String long(CalendarDate d) =>
      DateFormat(style.long).format(DateTime(d.year, d.month, d.day));
  if (s == e) return long(s);
  if (s.year == e.year) {
    final short = DateFormat(
      style.short,
    ).format(DateTime(s.year, s.month, s.day));
    return '$short – ${long(e)}';
  }
  return '${long(s)} – ${long(e)}';
}

/// Under a chart bar: the day of the month ("23"), the month ("Oct") or
/// the year ("2025").
String bucketLabel(DatePeriod bucket, ReportGrouping grouping) =>
    switch (grouping) {
      ReportGrouping.day => '${bucket.start.day}',
      ReportGrouping.month => shortMonthName(bucket.start.month),
      ReportGrouping.year => '${bucket.start.year}',
    };

/// The Custom view's first dates: the month two months back through the
/// end of this month (Sep 1 – Nov 30 on Nov 23), three whole months.
DatePeriod defaultCustomPeriod(CalendarDate today) {
  final start = ReportPlan.shiftMonths(
    CalendarDate(today.year, today.month, 1),
    -2,
  );
  return DatePeriod(
    start,
    CalendarDate(
      today.year,
      today.month,
      CalendarDate.daysInMonth(today.year, today.month),
    ),
  );
}
