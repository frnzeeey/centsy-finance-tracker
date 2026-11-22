import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

import '../../../core/database/centsy_database.dart';

/// What the Analytics screen shows for one month: the engine's
/// [MonthlyReport] with category names and icons, and its figures in
/// words. Built by [analyticsViewModelOf]; screens never see rows.
@immutable
class AnalyticsViewModel {
  const AnalyticsViewModel({
    required this.year,
    required this.month,
    required this.report,
    required this.spending,
    required this.income,
    required this.today,
  });

  final int year;
  final int month;

  /// The user's date (decides what "this month" is).
  final CalendarDate today;
  final MonthlyReport report;

  /// Expense categories (top level), largest first.
  final List<ReportCategoryLine> spending;

  /// Income categories (top level), largest first.
  final List<ReportCategoryLine> income;

  MonthFlow get current => report.current;
  MonthFlow? get previous => report.previous;
  Currency get currency => report.currency;

  /// Nothing recorded this month.
  bool get isEmpty => report.isEmpty;

  /// The report is for the month [today] is in.
  bool get isCurrentMonth => today.year == year && today.month == month;

  /// This month and the months before it hold nothing: most likely a new
  /// user, who is shown how to start instead of empty figures. Other empty
  /// months show their (zero) figures.
  bool get isBlank =>
      isCurrentMonth && isEmpty && report.trend.every((m) => m.isEmpty);

  /// The month has not started yet.
  bool get isFuture => report.daysCounted == 0;

  /// "You kept 23% of what came in", "You spent ₱1,500.00 more than came
  /// in"; null without income.
  String? get savingsSentence {
    final rate = report.savingsRateBasisPoints;
    if (rate == null) return null;
    if (rate >= 0) return 'You kept ${percentText(rate)} of what came in';
    final over = const MoneyFormatter().format(-current.net);
    return 'You spent $over more than came in';
  }

  /// "Spending: ₱1,200.00 less than October (−8%)", or null when there
  /// is no month before to compare with. While the month is under way:
  /// "Spending so far: ₱1,200.00 less than all of October", without a
  /// percentage (part of a month against a whole one).
  String? get spendingComparison =>
      _compare('Spending', current.expenses, previous?.expenses);

  /// "Income: ₱5,000.00 more than October (+12%)", or null.
  String? get incomeComparison =>
      _compare('Income', current.income, previous?.income);

  String? _compare(String what, Money now, Money? before) {
    final prev = previous;
    if (before == null || prev == null) return null;
    if (now.isZero && before.isZero) return null;
    final partial = isCurrentMonth;
    final label = partial ? '$what so far' : what;
    final name = partial
        ? 'all of ${monthName(prev.month)}'
        : monthName(prev.month);
    if (now == before) return '$label: the same as $name';
    final diff = const MoneyFormatter().format((now - before).abs);
    final direction = now > before ? 'more' : 'less';
    final bp = partial ? null : ReportCalculator.changeBasisPoints(now, before);
    final pct = bp == null ? '' : ' (${signedPercentText(bp)})';
    return '$label: $diff $direction than $name$pct';
  }

  /// Income and spending in other currencies, in words (not converted).
  List<String> get otherCurrencyNotes => [
    for (final m in report.otherIncome.parts.values)
      'Also received ${const MoneyFormatter().format(m)}',
    for (final m in report.otherExpenses.parts.values)
      'Also spent ${const MoneyFormatter().format(m)}',
  ];
}

/// One category row of the report.
@immutable
class ReportCategoryLine {
  const ReportCategoryLine({
    required this.categoryId,
    required this.name,
    required this.icon,
    required this.amount,
    required this.previous,
    required this.shareBasisPoints,
  });

  final String categoryId;
  final String name;
  final String? icon;
  final Money amount;
  final Money previous;
  final int shareBasisPoints;

  Money get change => amount - previous;
}

/// Combines the engine's [report] with category names and icons.
AnalyticsViewModel analyticsViewModelOf({
  required int year,
  required int month,
  required CalendarDate today,
  required MonthlyReport report,
  required Map<String, CategoryRow> categories,
}) {
  List<ReportCategoryLine> lines(List<CategoryShare> shares) => [
    for (final s in shares)
      ReportCategoryLine(
        categoryId: s.categoryId,
        name: categories[s.categoryId]?.name ?? 'Other',
        icon: categories[s.categoryId]?.icon,
        amount: s.amount,
        previous: s.previous,
        shareBasisPoints: s.shareBasisPoints,
      ),
  ];
  return AnalyticsViewModel(
    year: year,
    month: month,
    report: report,
    spending: lines(report.spending),
    income: lines(report.income),
    today: today,
  );
}

/// Basis points as a whole percentage, rounded half away from zero:
/// 2349 → "23%", 2350 → "24%".
String percentText(int basisPoints) {
  final whole = (basisPoints.abs() + 50) ~/ 100;
  return '${basisPoints.isNegative && whole != 0 ? '−' : ''}$whole%';
}

/// Like [percentText] with a sign for increases: "+12%", "−8%", "0%".
String signedPercentText(int basisPoints) {
  final text = percentText(basisPoints);
  return basisPoints > 0 && text != '0%' ? '+$text' : text;
}

/// "October".
String monthName(int month) => DateFormat('MMMM').format(DateTime(2000, month));

/// "Oct".
String shortMonthName(int month) =>
    DateFormat('MMM').format(DateTime(2000, month));
