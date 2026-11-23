import 'package:centsy_engine/centsy_engine.dart';

import '../data/ledger_query_repository.dart';

/// The figures users see: balances, net worth, available to spend, income,
/// expenses and cash flow (FINANCIAL_ENGINE §6).
///
/// Aggregation runs in SQL; combination rules live in the engine's
/// [FinancialCalculator], shared with the reference implementation.
class FinancialSummaryService {
  FinancialSummaryService(
    this._queries, {
    this._calculator = const FinancialCalculator(),
  });

  final LedgerQueryRepository _queries;
  final FinancialCalculator _calculator;

  /// Position as of [asOf] (normally today; future-dated transactions are
  /// excluded). Pass null for the projected position including them.
  Future<BalanceSheet> balanceSheet(
    String profileId, {
    required CalendarDate? asOf,
  }) async {
    final (accounts, balances) = await (
      _queries.accountInfos(profileId),
      _queries.accountBalances(profileId, asOf: asOf),
    ).wait;
    return _calculator.balanceSheet(accounts, balances);
  }

  Future<CashFlow> cashFlow(
    String profileId,
    DatePeriod period, {
    bool rollUpToParent = false,
  }) async {
    final (categories, sums) = await (
      _queries.categoryInfos(profileId),
      _queries.categorySums(profileId, period),
    ).wait;
    return _calculator.cashFlow(
      categories,
      sums,
      rollUpToParent: rollUpToParent,
    );
  }

  /// [cashFlow] for each of [periods], in order (categories read once).
  Future<List<CashFlow>> cashFlows(
    String profileId,
    List<DatePeriod> periods, {
    bool rollUpToParent = false,
  }) async {
    final categories = await _queries.categoryInfos(profileId);
    final sums = await Future.wait([
      for (final p in periods) _queries.categorySums(profileId, p),
    ]);
    return [
      for (final s in sums)
        _calculator.cashFlow(categories, s, rollUpToParent: rollUpToParent),
    ];
  }
}
