import 'package:centsy_engine/centsy_engine.dart';

import '../../ledger/data/ledger_query_repository.dart';
import '../data/budget_repository.dart';

/// A month's budget figures (FINANCIAL_ENGINE §6 `budgetUtilization`).
///
/// Aggregation runs in SQL (the same per-category month sums as the
/// dashboard); the combination rules live in the engine's
/// [BudgetCalculator], shared with the reference implementation.
class BudgetProgressService {
  BudgetProgressService(
    this._queries,
    this._budgets, {
    this._calculator = const BudgetCalculator(),
  });

  final LedgerQueryRepository _queries;
  final BudgetRepository _budgets;
  final BudgetCalculator _calculator;

  /// Null when there is no budget, or [month] ends before it started.
  Future<BudgetProgress?> progress(
    String profileId,
    BudgetState? budget,
    DatePeriod month,
  ) async {
    if (budget == null || month.end.isBefore(budget.startsOn)) return null;
    final (categories, sums) = await (
      _queries.categoryInfos(profileId),
      _queries.categorySums(profileId, month),
    ).wait;
    return _calculator.progress(
      currency: budget.currency,
      lines: budget.lines,
      categories: categories,
      categorySums: sums,
    );
  }

  /// The current budget for the month containing [date] (null without a
  /// budget for it). Used around a save to spot limits it crosses.
  Future<BudgetProgress?> monthOf(String profileId, CalendarDate date) async {
    final budget = await _budgets.watch(profileId).first;
    return progress(profileId, budget, DatePeriod.month(date.year, date.month));
  }
}
