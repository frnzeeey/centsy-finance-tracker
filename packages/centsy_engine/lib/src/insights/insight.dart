import '../calc/ledger_calculations.dart';
import '../money/money.dart';
import '../time/calendar_date.dart';

/// How much an insight asks of the user's attention. Ordered: a later
/// value is more pressing.
enum InsightSeverity {
  /// Worth knowing; nothing to act on (spending fell, a steady trait).
  info,

  /// Worth a look (a category rose, a budget is on pace to run out).
  notice,

  /// Worth acting on soon (a category doubled, a possible duplicate).
  attention,
}

/// What an insight rests on, so a screen can say how much history it used
/// and nothing is presented as more certain than its data.
final class InsightBasis {
  const InsightBasis({required this.months, required this.samples});

  /// Complete calendar months of history the rule compared with (0 when
  /// the rule looks at days of the current period instead).
  final int months;

  /// Values the rule looked at: months, transactions, occurrences or days.
  final int samples;

  @override
  bool operator ==(Object other) =>
      other is InsightBasis &&
      other.months == months &&
      other.samples == samples;

  @override
  int get hashCode => Object.hash(months, samples);

  @override
  String toString() => 'InsightBasis($months months, $samples samples)';
}

/// An observation computed from the ledger (Phase 8, M8.1a;
/// docs/FINANCIAL_INTELLIGENCE_GAP_ANALYSIS.md §5.2).
///
/// Insights are never stored as figures: the same ledger and the same
/// [generatedFor] date always give the same insights. Only the user's
/// response (dismissed, acknowledged) is kept, against [key], which names
/// the observation without its figures, so it stays stable while the
/// period it is about lasts.
///
/// Each subtype carries typed figures ([Money], basis points, ids), never
/// sentences: the wording is the app's, so it can change or be translated
/// without changing what was detected.
sealed class Insight {
  const Insight({
    required this.severity,
    required this.basis,
    required this.generatedFor,
  });

  final InsightSeverity severity;
  final InsightBasis basis;

  /// The day the insight was computed for (the caller's "today").
  final CalendarDate generatedFor;

  /// Short stable name of the rule, the first part of [key].
  String get kind;

  /// What the insight is about, without figures: `kind:subject[:period]`.
  String get key;

  /// Transactions the insight points at (may be empty).
  List<String> get transactionIds => const [];

  /// Categories the insight points at (may be empty).
  List<String> get categoryIds => const [];

  @override
  String toString() => '$runtimeType($key, ${severity.name})';
}

String _month(DatePeriod p) => p.start.toIso().substring(0, 7);

/// One expense category spent clearly more or less in the last complete
/// month than its typical month (the median of the months before).
final class CategoryChangeInsight extends Insight {
  const CategoryChangeInsight({
    required super.severity,
    required super.basis,
    required super.generatedFor,
    required this.categoryId,
    required this.month,
    required this.amount,
    required this.typical,
    required this.changeBasisPoints,
  });

  final String categoryId;

  /// The complete month observed.
  final DatePeriod month;

  /// Spent in [month].
  final Money amount;

  /// Median monthly spending in the months before (always positive).
  final Money typical;

  /// ([amount] − [typical]) ÷ [typical], in basis points, signed.
  final int changeBasisPoints;

  bool get rising => changeBasisPoints > 0;

  Money get difference => amount - typical;

  @override
  String get kind => rising ? 'category_rising' : 'category_falling';

  @override
  String get key => '$kind:$categoryId:${_month(month)}';

  @override
  List<String> get categoryIds => [categoryId];
}

/// A budget line not yet over its limit whose spending so far, kept at
/// the same pace, would pass the limit by the end of the period.
final class BudgetPaceInsight extends Insight {
  const BudgetPaceInsight({
    required super.severity,
    required super.basis,
    required super.generatedFor,
    required this.categoryId,
    required this.period,
    required this.spent,
    required this.limit,
    required this.projected,
    required this.daysCounted,
  });

  final String categoryId;
  final DatePeriod period;

  /// Spent from the period's start up to [generatedFor].
  final Money spent;
  final Money limit;

  /// [spent] scaled to the whole period at the same daily pace.
  final Money projected;

  /// Days of the period up to [generatedFor], both ends included.
  final int daysCounted;

  @override
  String get kind => 'budget_pace';

  @override
  String get key => '$kind:$categoryId:${period.start.toIso()}';

  @override
  List<String> get categoryIds => [categoryId];
}

/// A budget line went over its limit in several of the recent complete
/// months.
final class RepeatedOverrunInsight extends Insight {
  const RepeatedOverrunInsight({
    required super.severity,
    required super.basis,
    required super.generatedFor,
    required this.categoryId,
    required this.overPeriods,
    required this.periodsLookedAt,
  });

  final String categoryId;

  /// The periods that went over, oldest first.
  final List<DatePeriod> overPeriods;

  /// How many recent periods were looked at.
  final int periodsLookedAt;

  @override
  String get kind => 'budget_overruns';

  @override
  String get key => '$kind:$categoryId:${overPeriods.last.start.toIso()}';

  @override
  List<String> get categoryIds => [categoryId];
}

/// Monthly income varies a lot from month to month. A standing trait,
/// so its [key] has no period: dismissed once, it stays dismissed.
final class IrregularIncomeInsight extends Insight {
  const IrregularIncomeInsight({
    required super.severity,
    required super.basis,
    required super.generatedFor,
    required this.typical,
    required this.lowest,
    required this.highest,
    required this.variationBasisPoints,
  });

  /// Median monthly income over the months looked at.
  final Money typical;
  final Money lowest;
  final Money highest;

  /// Median absolute deviation ÷ median, in basis points.
  final int variationBasisPoints;

  @override
  String get kind => 'income_irregular';

  @override
  String get key => kind;
}

/// The last complete month brought in clearly less than a typical month.
/// Not reported when income is irregular anyway.
final class IncomeDropInsight extends Insight {
  const IncomeDropInsight({
    required super.severity,
    required super.basis,
    required super.generatedFor,
    required this.month,
    required this.amount,
    required this.typical,
    required this.changeBasisPoints,
  });

  final DatePeriod month;
  final Money amount;
  final Money typical;

  /// Negative.
  final int changeBasisPoints;

  @override
  String get kind => 'income_drop';

  @override
  String get key => '$kind:${_month(month)}';
}

/// The last complete month kept clearly less (income − spending) than a
/// typical month.
final class SavingsDropInsight extends Insight {
  const SavingsDropInsight({
    required super.severity,
    required super.basis,
    required super.generatedFor,
    required this.month,
    required this.kept,
    required this.typical,
  });

  final DatePeriod month;

  /// Income − spending in [month]; negative when more went out.
  final Money kept;

  /// Median of the same over the months before (always positive).
  final Money typical;

  Money get difference => kept - typical;

  @override
  String get kind => 'savings_drop';

  @override
  String get key => '$kind:${_month(month)}';
}

/// A recurring item's latest recorded amount is higher than the one
/// recorded before it.
final class RecurringIncreaseInsight extends Insight {
  const RecurringIncreaseInsight({
    required super.severity,
    required super.basis,
    required super.generatedFor,
    required this.templateId,
    required this.previous,
    required this.previousOn,
    required this.latest,
    required this.latestOn,
    required this.changeBasisPoints,
  });

  final String templateId;
  final Money previous;
  final CalendarDate previousOn;
  final Money latest;
  final CalendarDate latestOn;
  final int changeBasisPoints;

  Money get difference => latest - previous;

  @override
  String get kind => 'recurring_increase';

  @override
  String get key => '$kind:$templateId:${latestOn.toIso()}';
}

/// A recent expense far above what the category usually costs. Never a
/// claim of fraud: only that it is unlike the user's own history.
final class UnusualExpenseInsight extends Insight {
  const UnusualExpenseInsight({
    required super.severity,
    required super.basis,
    required super.generatedFor,
    required this.transactionId,
    required this.categoryId,
    required this.occurredOn,
    required this.amount,
    required this.typical,
  });

  final String transactionId;
  final String categoryId;
  final CalendarDate occurredOn;
  final Money amount;

  /// Median of the category's earlier expenses that were compared.
  final Money typical;

  @override
  String get kind => 'unusual_expense';

  @override
  String get key => '$kind:$transactionId';

  @override
  List<String> get transactionIds => [transactionId];

  @override
  List<String> get categoryIds => [categoryId];
}

/// Two recent expenses that look alike: same account, same amount, same
/// payee (or, without payees, the same category), at most a day apart.
final class PossibleDuplicateInsight extends Insight {
  const PossibleDuplicateInsight({
    required super.severity,
    required super.basis,
    required super.generatedFor,
    required this.firstId,
    required this.secondId,
    required this.accountId,
    required this.amount,
    required this.firstOn,
    required this.secondOn,
  });

  /// The two transactions, [firstId] < [secondId] (by id, so the key does
  /// not depend on the order they were found in).
  final String firstId;
  final String secondId;
  final String accountId;
  final Money amount;
  final CalendarDate firstOn;
  final CalendarDate secondOn;

  @override
  String get kind => 'possible_duplicate';

  @override
  String get key => '$kind:$firstId:$secondId';

  @override
  List<String> get transactionIds => [firstId, secondId];
}
