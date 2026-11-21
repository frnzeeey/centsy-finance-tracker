import '../ledger/ledger_enums.dart';
import '../money/currency.dart';
import '../money/money.dart';
import 'currency_totals.dart';
import 'ledger_calculations.dart';

/// How often a budget's limits reset. Free: monthly. Weekly and custom
/// periods are Pro (FREEMIUM_STRATEGY) and not offered yet.
enum BudgetPeriodType implements CodedEnum {
  monthly('monthly'),
  weekly('weekly'),
  custom('custom');

  const BudgetPeriodType(this.code);
  @override
  final String code;
}

/// One budget line: a spending limit for an expense category and its
/// subcategories, per period.
final class BudgetLineInfo {
  const BudgetLineInfo({
    required this.id,
    required this.categoryId,
    required this.limit,
  });

  final String id;
  final String categoryId;

  /// Positive, in the budget's currency.
  final Money limit;
}

/// How a line stands in its period.
enum BudgetStatus {
  /// Below [BudgetCalculator.nearLimitBasisPoints] of the limit (default
  /// 80 %).
  onTrack,

  /// At or above the warning share, but not over the limit.
  nearLimit,

  /// Spent more than the limit.
  over,
}

/// A line's figures for one period.
final class BudgetLineProgress {
  const BudgetLineProgress({
    required this.line,
    required this.spent,
    required this.usedBasisPoints,
    required this.status,
    required this.otherCurrencies,
  });

  final BudgetLineInfo line;

  /// Spent in the category and its subcategories, net of refunds, in the
  /// budget's currency. Negative when refunds exceed spending.
  final Money spent;

  /// spent ÷ limit in basis points (10000 = 100 %), rounded down; 0 when
  /// nothing (net) was spent. Display only, never stored.
  final int usedBasisPoints;

  final BudgetStatus status;

  /// Spending in this line's categories in other currencies. Not converted
  /// and not counted against the limit; shown so it is never hidden.
  final CurrencyTotals otherCurrencies;

  Money get limit => line.limit;

  /// Left to spend; negative when over.
  Money get remaining => line.limit - spent;
}

/// Every line of a budget for one period, plus totals.
final class BudgetProgress {
  const BudgetProgress({
    required this.currency,
    required this.lines,
    required this.totalLimit,
    required this.totalSpent,
  });

  final Currency currency;
  final List<BudgetLineProgress> lines;
  final Money totalLimit;

  /// Sum of the lines' spending. Lines never overlap (a category and its
  /// subcategory cannot both have a line), so nothing is counted twice.
  final Money totalSpent;

  Money get totalRemaining => totalLimit - totalSpent;

  Iterable<BudgetLineProgress> get overLines =>
      lines.where((l) => l.status == BudgetStatus.over);
}

/// A budget's lines must not overlap: two lines for one category, or one
/// for a category and one for its subcategory, would count spending twice.
final class BudgetOverlapException implements Exception {
  const BudgetOverlapException(this.categoryId);
  final String categoryId;
  @override
  String toString() => 'BudgetOverlapException($categoryId)';
}

/// Budget utilisation (FINANCIAL_ENGINE §6 `budgetUtilization`): pure
/// combination of category sums, shared by the SQL path and the reference
/// path.
final class BudgetCalculator {
  const BudgetCalculator({
    this.nearLimitBasisPoints = defaultNearLimitBasisPoints,
  });

  /// 80 %: the warning band of DESIGN_SYSTEM (bars, rings).
  static const defaultNearLimitBasisPoints = 8000;

  /// From this share of the limit a line is [BudgetStatus.nearLimit].
  final int nearLimitBasisPoints;

  /// [categorySums]: raw (debit-positive) sums per category for the
  /// period, as from `LedgerAggregator.categorySums` or its SQL equivalent.
  BudgetProgress progress({
    required Currency currency,
    required Iterable<BudgetLineInfo> lines,
    required Iterable<CategoryInfo> categories,
    required Map<String, CurrencyTotals> categorySums,
  }) {
    final byId = {for (final c in categories) c.id: c};
    final lineList = lines.toList();
    checkNoOverlap(lineList.map((l) => l.categoryId), byId);

    // Which line each category's spending belongs to: its own, else its
    // parent's.
    final lineOf = <String, int>{};
    for (var i = 0; i < lineList.length; i++) {
      lineOf[lineList[i].categoryId] = i;
    }
    final sums = List.filled(lineList.length, CurrencyTotals.zero);
    for (final e in categorySums.entries) {
      final c = byId[e.key];
      if (c == null) throw StateError('Postings to unknown category ${e.key}');
      if (c.kind != CategoryKind.expense) continue;
      final i =
          lineOf[c.id] ?? (c.parentId == null ? null : lineOf[c.parentId]);
      if (i != null) sums[i] += e.value;
    }

    final progress = <BudgetLineProgress>[];
    for (var i = 0; i < lineList.length; i++) {
      final line = lineList[i];
      if (line.limit.currency != currency || !line.limit.isPositive) {
        throw ArgumentError.value(line.limit, 'limit', 'positive $currency');
      }
      final spent = sums[i].of(currency);
      final others = sums[i] - CurrencyTotals.of([spent]);
      final bp = spent.isPositive ? basisPoints(spent, line.limit) : 0;
      progress.add(
        BudgetLineProgress(
          line: line,
          spent: spent,
          usedBasisPoints: bp,
          status: statusOf(spent, line.limit, nearLimitBasisPoints),
          otherCurrencies: others,
        ),
      );
    }
    return BudgetProgress(
      currency: currency,
      lines: List.unmodifiable(progress),
      totalLimit: Money.sum(lineList.map((l) => l.limit), currency),
      totalSpent: Money.sum(progress.map((p) => p.spent), currency),
    );
  }

  /// The one rule for a limit: over only when [spent] exceeds [limit]
  /// (exactly at the limit is not a problem); near from
  /// [nearLimitBasisPoints] of it. [limit] must be positive.
  static BudgetStatus statusOf(
    Money spent,
    Money limit, [
    int nearLimitBasisPoints = defaultNearLimitBasisPoints,
  ]) {
    if (spent > limit) return BudgetStatus.over;
    if (spent.isPositive && basisPoints(spent, limit) >= nearLimitBasisPoints) {
      return BudgetStatus.nearLimit;
    }
    return BudgetStatus.onTrack;
  }

  /// [part] ÷ [whole] in basis points, rounded down, without overflow.
  static int basisPoints(Money part, Money whole) =>
      (BigInt.from(part.minorUnits) *
              BigInt.from(10000) ~/
              BigInt.from(whole.minorUnits))
          .toInt();

  /// Throws [BudgetOverlapException] if two of [categoryIds] are the same
  /// category, or a category and its parent.
  static void checkNoOverlap(
    Iterable<String> categoryIds,
    Map<String, CategoryInfo> categoriesById,
  ) {
    final ids = <String>{};
    for (final id in categoryIds) {
      if (!ids.add(id)) throw BudgetOverlapException(id);
    }
    for (final id in ids) {
      final parent = categoriesById[id]?.parentId;
      if (parent != null && ids.contains(parent)) {
        throw BudgetOverlapException(id);
      }
    }
  }
}

/// Lines whose status got worse between [before] and [after] (on track →
/// near the limit, or anything → over): what a save should warn about.
/// A line absent [before] (no budget yet, or the line is new) counts as on
/// track then. Lines that improved or stayed the same are not returned.
List<BudgetLineProgress> worsenedBudgetLines(
  BudgetProgress? before,
  BudgetProgress? after,
) {
  if (after == null) return const [];
  final was = {
    for (final l in before?.lines ?? const <BudgetLineProgress>[])
      l.line.categoryId: l.status,
  };
  return [
    for (final l in after.lines)
      if (l.status.index >
          (was[l.line.categoryId] ?? BudgetStatus.onTrack).index)
        l,
  ];
}
