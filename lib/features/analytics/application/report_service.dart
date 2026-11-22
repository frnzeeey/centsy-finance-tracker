import 'package:centsy_engine/centsy_engine.dart';

import '../../ledger/application/financial_summary_service.dart';

/// The monthly report (M3.7): the engine's cash flow for the report's month
/// and the months before it ([ReportCalculator.trendMonths] in all),
/// combined by [ReportCalculator]. Totals are the same figures the
/// dashboard and budgets show: income and expenses from category postings
/// only, transfers and opening balances never counted.
class ReportService {
  ReportService(this._summary, {this._calculator = const ReportCalculator()});

  final FinancialSummaryService _summary;
  final ReportCalculator _calculator;

  Future<MonthlyReport> monthly(
    String profileId, {
    required int year,
    required int month,
    required Currency currency,
    required CalendarDate today,
    int months = ReportCalculator.trendMonths,
  }) async {
    final flows = await Future.wait([
      for (var i = months - 1; i >= 0; i--)
        _summary.cashFlow(
          profileId,
          _monthBefore(year, month, i),
          rollUpToParent: true,
        ),
    ]);
    return _calculator.monthly(
      year: year,
      month: month,
      currency: currency,
      flows: flows,
      today: today,
    );
  }

  static DatePeriod _monthBefore(int year, int month, int back) {
    final total = year * 12 + (month - 1) - back;
    return DatePeriod.month(total ~/ 12, total % 12 + 1);
  }
}
