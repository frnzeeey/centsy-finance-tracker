import 'package:centsy_engine/centsy_engine.dart';

import '../../ledger/application/financial_summary_service.dart';

/// Reports from the engine's cash flow: the monthly report (M3.7) and
/// reports over any period (M4.5). Totals are the same figures the
/// dashboard and budgets show: income and expenses from category postings
/// only, transfers and opening balances never counted. Other currencies
/// count at the user's exchange rates (on each figure's
/// [ReportCalculator.rateDate]); amounts without a rate are kept apart.
class ReportService {
  ReportService(
    this._summary, {
    this._calculator = const ReportCalculator(),
    this._periods = const PeriodReportCalculator(),
  });

  final FinancialSummaryService _summary;
  final ReportCalculator _calculator;
  final PeriodReportCalculator _periods;

  /// The report for ([year], [month]) and the months before it
  /// ([ReportCalculator.trendMonths] in all).
  Future<MonthlyReport> monthly(
    String profileId, {
    required int year,
    required int month,
    required Currency currency,
    required CalendarDate today,
    RateBook? rates,
    int months = ReportCalculator.trendMonths,
  }) async {
    final flows = await _summary.cashFlows(profileId, [
      for (var i = months - 1; i >= 0; i--) _monthBefore(year, month, i),
    ], rollUpToParent: true);
    return _calculator.monthly(
      year: year,
      month: month,
      currency: currency,
      flows: flows,
      today: today,
      rates: rates,
    );
  }

  /// The report over [period]: the dates of [ReportPlan.of], each read
  /// from the ledger, combined by [PeriodReportCalculator].
  Future<PeriodReport> period(
    String profileId,
    DatePeriod period, {
    required Currency currency,
    required CalendarDate today,
    RateBook? rates,
  }) async {
    final plan = ReportPlan.of(period, today);
    final counted = plan.counted;
    final flows = await _summary.cashFlows(profileId, [
      plan.period,
      plan.previous,
      plan.lastYear,
      if (counted != null && counted != plan.period) counted,
      ...plan.buckets,
      ...plan.lastYearBuckets,
    ], rollUpToParent: true);
    var i = 0;
    final current = flows[i++];
    final previous = flows[i++];
    final lastYear = flows[i++];
    final soFar = counted == null
        ? null
        : counted == plan.period
        ? current
        : flows[i++];
    final buckets = flows.sublist(i, i += plan.buckets.length);
    final lastYearBuckets = flows.sublist(i);
    return _periods.build(
      plan: plan,
      currency: currency,
      today: today,
      current: current,
      soFar: soFar,
      previous: previous,
      lastYear: lastYear,
      buckets: buckets,
      lastYearBuckets: lastYearBuckets,
      rates: rates,
    );
  }

  static DatePeriod _monthBefore(int year, int month, int back) {
    final total = year * 12 + (month - 1) - back;
    return DatePeriod.month(total ~/ 12, total % 12 + 1);
  }
}
