import '../calc/budget_calculations.dart';
import '../calc/ledger_calculations.dart';
import '../money/currency.dart';
import '../money/money.dart';
import '../time/calendar_date.dart';
import 'insight.dart';
import 'integer_stats.dart';
import 'payee_key.dart';

/// One complete calendar month and its cash flow (from the app's
/// `FinancialSummaryService.cashFlows`, converted into the report
/// currency where rates exist; other currencies are left out of
/// insights, as budgets leave them out).
final class InsightMonth {
  InsightMonth(this.month, this.flow) {
    if (month.start.day != 1 ||
        month.end !=
            CalendarDate(
              month.start.year,
              month.start.month,
              CalendarDate.daysInMonth(month.start.year, month.start.month),
            )) {
      throw ArgumentError.value(month, 'month', 'Must be one calendar month');
    }
  }

  final DatePeriod month;
  final CashFlow flow;
}

/// A budget's progress over one of its periods.
final class BudgetPeriodProgress {
  const BudgetPeriodProgress(this.period, this.progress);

  final DatePeriod period;
  final BudgetProgress progress;
}

/// One expense as the unusual and duplicate rules see it. Amounts are
/// positive; refunds are not records. [categoryId] is null for a split
/// expense (it has no single category to compare with).
final class ExpenseRecord {
  const ExpenseRecord({
    required this.transactionId,
    required this.occurredOn,
    required this.accountId,
    required this.amount,
    this.categoryId,
    this.payee,
  });

  final String transactionId;
  final CalendarDate occurredOn;
  final String accountId;
  final String? categoryId;
  final String? payee;
  final Money amount;
}

/// One recorded occurrence of a recurring template.
final class RecurringOccurrence {
  const RecurringOccurrence(this.occurredOn, this.amount);

  final CalendarDate occurredOn;
  final Money amount;
}

/// What a recurring template has recorded.
final class RecurringHistory {
  const RecurringHistory(this.templateId, this.occurrences);

  final String templateId;
  final List<RecurringOccurrence> occurrences;
}

/// Everything the insight rules read. Each part is optional in effect:
/// an empty list or a null simply means that rule has nothing to say.
final class InsightInputs {
  const InsightInputs({
    required this.currency,
    required this.today,
    this.months = const [],
    this.currentBudget,
    this.pastBudgets = const [],
    this.expenses = const [],
    this.recurring = const [],
  });

  /// The currency figures are compared in.
  final Currency currency;
  final CalendarDate today;

  /// Complete months, oldest first, consecutive, the last one ending
  /// before the month of [today]. Months before the first one with any
  /// income or spending are ignored (the user had not started yet).
  final List<InsightMonth> months;

  /// The budget period under way (containing [today]), if any.
  final BudgetPeriodProgress? currentBudget;

  /// Earlier budget periods, oldest first, the last one just before
  /// [currentBudget]'s.
  final List<BudgetPeriodProgress> pastBudgets;

  /// Expenses dated in the last [InsightThresholds.unusualHistoryDays] +
  /// [InsightThresholds.recentDays] days (more is harmless).
  final List<ExpenseRecord> expenses;

  final List<RecurringHistory> recurring;
}

/// The rules' limits. Every rule stays silent below its minimum data.
final class InsightThresholds {
  const InsightThresholds({
    this.minBaselineMonths = 3,
    this.maxBaselineMonths = 6,
    this.minimumChangeMajor = 100,
    this.categoryChangeBasisPoints = 2500,
    this.attentionChangeBasisPoints = 10000,
    this.incomeVariationBasisPoints = 2500,
    this.incomeDropBasisPoints = 2000,
    this.savingsDropBasisPoints = 2500,
    this.paceMinDays = 7,
    this.overrunLookback = 3,
    this.overrunMinimum = 2,
    this.recentDays = 30,
    this.unusualHistoryDays = 180,
    this.unusualMinSamples = 8,
    this.unusualSpreadMultiple = 6,
    this.unusualMedianMultiple = 2,
    this.duplicateMaxDaysApart = 1,
  });

  /// Months a "typical month" needs before anything is compared with it.
  final int minBaselineMonths;

  /// Months a "typical month" is taken from at most.
  final int maxBaselineMonths;

  /// The smallest difference worth mentioning, in whole units of the
  /// currency (₱100). Smaller changes are noise whatever their percentage.
  final int minimumChangeMajor;

  /// A category change below this share of its typical month is not
  /// mentioned (25%).
  final int categoryChangeBasisPoints;

  /// A rise at or above this share is [InsightSeverity.attention] (100%:
  /// at least twice the typical month).
  final int attentionChangeBasisPoints;

  /// Income whose median absolute deviation is at least this share of its
  /// median is irregular.
  final int incomeVariationBasisPoints;

  /// An income drop below this share is not mentioned.
  final int incomeDropBasisPoints;

  /// A drop in what was kept below this share is not mentioned.
  final int savingsDropBasisPoints;

  /// Days of a budget period before its pace is judged.
  final int paceMinDays;

  /// Recent complete budget periods looked at for repeated overruns.
  final int overrunLookback;

  /// Periods over the limit, out of [overrunLookback], to mention it.
  final int overrunMinimum;

  /// Days back from today (today included) that unusual and duplicate
  /// expenses are looked for in.
  final int recentDays;

  /// Days of a category's earlier expenses an expense is compared with.
  final int unusualHistoryDays;

  /// Earlier expenses a category needs before anything in it is unusual.
  final int unusualMinSamples;

  /// An unusual expense is above median + this × median absolute
  /// deviation (6 ≈ four standard deviations for a bell-shaped spread).
  final int unusualSpreadMultiple;

  /// ... and at least this many times the median.
  final int unusualMedianMultiple;

  /// Expenses at most this many days apart can look like duplicates.
  final int duplicateMaxDaysApart;

  Money minimumChange(Currency c) =>
      Money(minimumChangeMajor * c.minorPerMajor, c);
}

/// The insight rules (M8.1a; FINANCIAL_INTELLIGENCE_GAP_ANALYSIS §5.2).
/// Pure and deterministic: the same [InsightInputs] give the same list.
/// Each rule is explainable from the figures on the insight it returns.
final class InsightCalculator {
  const InsightCalculator({this.thresholds = const InsightThresholds()});

  final InsightThresholds thresholds;

  /// Every rule's insights, the most pressing first (severity, then the
  /// rule, then the key, so the order is stable).
  List<Insight> insights(InsightInputs inputs) {
    final out = <Insight>[
      ...categoryChanges(inputs),
      ...budgetPace(inputs),
      ...repeatedOverruns(inputs),
      ...income(inputs),
      ...savings(inputs),
      ...recurringIncreases(inputs),
      ...unusualExpenses(inputs),
      ...possibleDuplicates(inputs),
    ];
    out.sort((a, b) {
      final s = b.severity.index.compareTo(a.severity.index);
      if (s != 0) return s;
      final k = _kindOrder(a.kind).compareTo(_kindOrder(b.kind));
      if (k != 0) return k;
      return a.key.compareTo(b.key);
    });
    return List.unmodifiable(out);
  }

  static const _kinds = [
    'possible_duplicate',
    'budget_pace',
    'budget_overruns',
    'category_rising',
    'unusual_expense',
    'recurring_increase',
    'income_drop',
    'savings_drop',
    'income_irregular',
    'category_falling',
  ];

  static int _kindOrder(String kind) {
    final i = _kinds.indexOf(kind);
    return i < 0 ? _kinds.length : i;
  }

  // ---------------------------------------------------------------------
  // Months

  /// [InsightInputs.months] checked and without the empty months before
  /// the user started.
  List<InsightMonth> _months(InsightInputs inputs) {
    final months = inputs.months;
    for (var i = 1; i < months.length; i++) {
      if (months[i].month.start != months[i - 1].month.end.addDays(1)) {
        throw ArgumentError.value(
          months[i].month,
          'months',
          'Months must be consecutive, oldest first',
        );
      }
    }
    if (months.isNotEmpty) {
      final thisMonth = CalendarDate(inputs.today.year, inputs.today.month, 1);
      if (!months.last.month.end.isBefore(thisMonth)) {
        throw ArgumentError.value(
          months.last.month,
          'months',
          'Months must be complete (before the month of today)',
        );
      }
    }
    final c = inputs.currency;
    final first = months.indexWhere(
      (m) => !m.flow.income.of(c).isZero || !m.flow.expenses.of(c).isZero,
    );
    return first < 0 ? const [] : months.sublist(first);
  }

  /// The last month and the months before it that it is compared with,
  /// or null without enough of them.
  ({InsightMonth target, List<InsightMonth> baseline})? _split(
    List<InsightMonth> months,
  ) {
    if (months.length < thresholds.minBaselineMonths + 1) return null;
    final before = months.sublist(0, months.length - 1);
    final from = before.length > thresholds.maxBaselineMonths
        ? before.length - thresholds.maxBaselineMonths
        : 0;
    return (target: months.last, baseline: before.sublist(from));
  }

  /// Categories that spent clearly more or less in the last complete
  /// month than their median month.
  List<CategoryChangeInsight> categoryChanges(InsightInputs inputs) {
    final split = _split(_months(inputs));
    if (split == null) return const [];
    final c = inputs.currency;
    final minimum = thresholds.minimumChange(c).minorUnits;
    final ids = <String>{
      ...split.target.flow.expensesByCategory.keys,
      for (final m in split.baseline) ...m.flow.expensesByCategory.keys,
    }.toList()..sort();
    final out = <CategoryChangeInsight>[];
    for (final id in ids) {
      int spent(InsightMonth m) =>
          m.flow.expensesByCategory[id]?.of(c).minorUnits ?? 0;
      final typical = IntegerStats.median(split.baseline.map(spent));
      if (typical <= 0) continue;
      final amount = spent(split.target);
      final change = IntegerStats.changeBasisPoints(amount, typical);
      if ((amount - typical).abs() < minimum) continue;
      if (change.abs() < thresholds.categoryChangeBasisPoints) continue;
      out.add(
        CategoryChangeInsight(
          severity: change < 0
              ? InsightSeverity.info
              : change >= thresholds.attentionChangeBasisPoints
              ? InsightSeverity.attention
              : InsightSeverity.notice,
          basis: InsightBasis(
            months: split.baseline.length,
            samples: split.baseline.length + 1,
          ),
          generatedFor: inputs.today,
          categoryId: id,
          month: split.target.month,
          amount: Money(amount, c),
          typical: Money(typical, c),
          changeBasisPoints: change,
        ),
      );
    }
    return out;
  }

  /// Irregular income, or else a clear drop in the last complete month.
  List<Insight> income(InsightInputs inputs) {
    final months = _months(inputs);
    final split = _split(months);
    if (split == null) return const [];
    final c = inputs.currency;
    final all = [...split.baseline, split.target];
    final earned = [for (final m in all) m.flow.income.of(c).minorUnits];
    final typicalAll = IntegerStats.median(earned);
    if (typicalAll > 0) {
      final spread = IntegerStats.medianAbsoluteDeviation(earned);
      final variation = IntegerStats.ratioBasisPoints(spread, typicalAll);
      if (variation >= thresholds.incomeVariationBasisPoints) {
        final sorted = [...earned]..sort();
        return [
          IrregularIncomeInsight(
            severity: InsightSeverity.info,
            basis: InsightBasis(months: all.length, samples: all.length),
            generatedFor: inputs.today,
            typical: Money(typicalAll, c),
            lowest: Money(sorted.first, c),
            highest: Money(sorted.last, c),
            variationBasisPoints: variation,
          ),
        ];
      }
    }
    final typical = IntegerStats.median(
      split.baseline.map((m) => m.flow.income.of(c).minorUnits),
    );
    if (typical <= 0) return const [];
    final amount = split.target.flow.income.of(c).minorUnits;
    final change = IntegerStats.changeBasisPoints(amount, typical);
    if (-change < thresholds.incomeDropBasisPoints) return const [];
    if (typical - amount < thresholds.minimumChange(c).minorUnits) {
      return const [];
    }
    return [
      IncomeDropInsight(
        severity: InsightSeverity.notice,
        basis: InsightBasis(
          months: split.baseline.length,
          samples: split.baseline.length + 1,
        ),
        generatedFor: inputs.today,
        month: split.target.month,
        amount: Money(amount, c),
        typical: Money(typical, c),
        changeBasisPoints: change,
      ),
    ];
  }

  /// A clear drop in income − spending in the last complete month.
  List<SavingsDropInsight> savings(InsightInputs inputs) {
    final split = _split(_months(inputs));
    if (split == null) return const [];
    final c = inputs.currency;
    int kept(InsightMonth m) => m.flow.net.of(c).minorUnits;
    final typical = IntegerStats.median(split.baseline.map(kept));
    if (typical <= 0) return const [];
    final amount = kept(split.target);
    final share = IntegerStats.scale(
      typical,
      thresholds.savingsDropBasisPoints,
      10000,
    );
    final minimum = thresholds.minimumChange(c).minorUnits;
    final needed = share > minimum ? share : minimum;
    if (typical - amount < needed) return const [];
    return [
      SavingsDropInsight(
        severity: amount < 0
            ? InsightSeverity.attention
            : InsightSeverity.notice,
        basis: InsightBasis(
          months: split.baseline.length,
          samples: split.baseline.length + 1,
        ),
        generatedFor: inputs.today,
        month: split.target.month,
        kept: Money(amount, c),
        typical: Money(typical, c),
      ),
    ];
  }

  // ---------------------------------------------------------------------
  // Budgets

  /// Lines not yet over whose pace so far would pass the limit by the end
  /// of the period.
  List<BudgetPaceInsight> budgetPace(InsightInputs inputs) {
    final current = inputs.currentBudget;
    if (current == null) return const [];
    final period = current.period;
    final today = inputs.today;
    if (!period.contains(today) || today == period.end) return const [];
    final counted = period.start.daysUntil(today) + 1;
    if (counted < thresholds.paceMinDays) return const [];
    final total = period.start.daysUntil(period.end) + 1;
    final out = <BudgetPaceInsight>[];
    for (final line in current.progress.lines) {
      if (line.status == BudgetStatus.over || !line.spent.isPositive) continue;
      final projected = Money(
        IntegerStats.scale(line.spent.minorUnits, total, counted),
        line.spent.currency,
      );
      if (projected <= line.line.limit) continue;
      out.add(
        BudgetPaceInsight(
          severity: InsightSeverity.notice,
          basis: InsightBasis(months: 0, samples: counted),
          generatedFor: today,
          categoryId: line.line.categoryId,
          period: period,
          spent: line.spent,
          limit: line.line.limit,
          projected: projected,
          daysCounted: counted,
        ),
      );
    }
    out.sort((a, b) => a.categoryId.compareTo(b.categoryId));
    return out;
  }

  /// Lines over their limit in at least [InsightThresholds.overrunMinimum]
  /// of the last [InsightThresholds.overrunLookback] complete periods.
  List<RepeatedOverrunInsight> repeatedOverruns(InsightInputs inputs) {
    final past = inputs.pastBudgets;
    final n = thresholds.overrunLookback;
    if (past.length < n) return const [];
    final recent = past.sublist(past.length - n);
    final over = <String, List<DatePeriod>>{};
    for (final p in recent) {
      for (final line in p.progress.lines) {
        if (line.status == BudgetStatus.over) {
          (over[line.line.categoryId] ??= []).add(p.period);
        }
      }
    }
    final ids = over.keys.toList()..sort();
    return [
      for (final id in ids)
        if (over[id]!.length >= thresholds.overrunMinimum)
          RepeatedOverrunInsight(
            severity: over[id]!.length == n
                ? InsightSeverity.attention
                : InsightSeverity.notice,
            basis: InsightBasis(months: n, samples: n),
            generatedFor: inputs.today,
            categoryId: id,
            overPeriods: List.unmodifiable(over[id]!),
            periodsLookedAt: n,
          ),
    ];
  }

  // ---------------------------------------------------------------------
  // Recurring

  /// Templates whose latest recorded amount is above the one before it.
  List<RecurringIncreaseInsight> recurringIncreases(InsightInputs inputs) {
    final out = <RecurringIncreaseInsight>[];
    for (final h in inputs.recurring) {
      final recorded = [
        for (final o in h.occurrences)
          if (!o.occurredOn.isAfter(inputs.today)) o,
      ]..sort((a, b) => a.occurredOn.compareTo(b.occurredOn));
      if (recorded.length < 2) continue;
      final latest = recorded.last;
      final previous = recorded[recorded.length - 2];
      if (latest.amount.currency != previous.amount.currency) continue;
      if (!previous.amount.isPositive || latest.amount <= previous.amount) {
        continue;
      }
      out.add(
        RecurringIncreaseInsight(
          severity: InsightSeverity.notice,
          basis: InsightBasis(months: 0, samples: recorded.length),
          generatedFor: inputs.today,
          templateId: h.templateId,
          previous: previous.amount,
          previousOn: previous.occurredOn,
          latest: latest.amount,
          latestOn: latest.occurredOn,
          changeBasisPoints: IntegerStats.changeBasisPoints(
            latest.amount.minorUnits,
            previous.amount.minorUnits,
          ),
        ),
      );
    }
    out.sort((a, b) => a.templateId.compareTo(b.templateId));
    return out;
  }

  // ---------------------------------------------------------------------
  // Single expenses

  bool _isRecent(CalendarDate on, CalendarDate today) =>
      !on.isAfter(today) && on.daysUntil(today) < thresholds.recentDays;

  /// Recent expenses far above their category's earlier expenses.
  List<UnusualExpenseInsight> unusualExpenses(InsightInputs inputs) {
    final c = inputs.currency;
    final byCategory = <String, List<ExpenseRecord>>{};
    for (final e in inputs.expenses) {
      final id = e.categoryId;
      if (id == null || e.amount.currency != c || !e.amount.isPositive) {
        continue;
      }
      (byCategory[id] ??= []).add(e);
    }
    final minimum = thresholds.minimumChange(c).minorUnits;
    final out = <UnusualExpenseInsight>[];
    for (final entry in byCategory.entries) {
      final records = entry.value;
      for (final e in records) {
        if (!_isRecent(e.occurredOn, inputs.today)) continue;
        final earlier = [
          for (final o in records)
            if (o.occurredOn.isBefore(e.occurredOn) &&
                o.occurredOn.daysUntil(e.occurredOn) <=
                    thresholds.unusualHistoryDays)
              o.amount.minorUnits,
        ];
        if (earlier.length < thresholds.unusualMinSamples) continue;
        final typical = IntegerStats.median(earlier);
        final spread = IntegerStats.medianAbsoluteDeviation(earlier);
        final amount = e.amount.minorUnits;
        final big = BigInt.from(amount);
        if (big - BigInt.from(typical) < BigInt.from(minimum)) continue;
        if (big <
            BigInt.from(typical) *
                BigInt.from(thresholds.unusualMedianMultiple)) {
          continue;
        }
        if (big <=
            BigInt.from(typical) +
                BigInt.from(spread) *
                    BigInt.from(thresholds.unusualSpreadMultiple)) {
          continue;
        }
        out.add(
          UnusualExpenseInsight(
            severity: InsightSeverity.notice,
            basis: InsightBasis(months: 0, samples: earlier.length),
            generatedFor: inputs.today,
            transactionId: e.transactionId,
            categoryId: entry.key,
            occurredOn: e.occurredOn,
            amount: e.amount,
            typical: Money(typical, c),
          ),
        );
      }
    }
    out.sort((a, b) => a.transactionId.compareTo(b.transactionId));
    return out;
  }

  /// Pairs of recent expenses that look like the same purchase recorded
  /// twice.
  List<PossibleDuplicateInsight> possibleDuplicates(InsightInputs inputs) {
    final groups = <String, List<ExpenseRecord>>{};
    for (final e in inputs.expenses) {
      if (!_isRecent(e.occurredOn, inputs.today)) continue;
      if (!e.amount.isPositive) continue;
      final payee = payeeKey(e.payee);
      final what = payee.isNotEmpty
          ? 'p:$payee'
          : e.categoryId != null
          ? 'c:${e.categoryId}'
          : null;
      if (what == null) continue;
      final group =
          '${e.accountId}|${e.amount.currency.code}|'
          '${e.amount.minorUnits}|$what';
      (groups[group] ??= []).add(e);
    }
    final out = <PossibleDuplicateInsight>[];
    for (final records in groups.values) {
      if (records.length < 2) continue;
      for (var i = 0; i < records.length; i++) {
        for (var j = i + 1; j < records.length; j++) {
          final a = records[i];
          final b = records[j];
          if (a.transactionId == b.transactionId) continue;
          if (a.occurredOn.daysUntil(b.occurredOn).abs() >
              thresholds.duplicateMaxDaysApart) {
            continue;
          }
          final aFirst = a.transactionId.compareTo(b.transactionId) < 0;
          final first = aFirst ? a : b;
          final second = aFirst ? b : a;
          out.add(
            PossibleDuplicateInsight(
              severity: InsightSeverity.attention,
              basis: InsightBasis(months: 0, samples: records.length),
              generatedFor: inputs.today,
              firstId: first.transactionId,
              secondId: second.transactionId,
              accountId: a.accountId,
              amount: a.amount,
              firstOn: first.occurredOn,
              secondOn: second.occurredOn,
            ),
          );
        }
      }
    }
    out.sort((a, b) => a.key.compareTo(b.key));
    return out;
  }
}
