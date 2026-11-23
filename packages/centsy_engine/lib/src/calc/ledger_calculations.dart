import '../ledger/ledger_enums.dart';
import '../money/currency.dart';
import '../money/money.dart';
import '../time/calendar_date.dart';
import 'currency_totals.dart';

/// Inclusive calendar date range.
final class DatePeriod {
  DatePeriod(this.start, this.end) {
    if (end.isBefore(start)) {
      throw ArgumentError('Period end $end is before start $start');
    }
  }

  factory DatePeriod.month(int year, int month) => DatePeriod(
    CalendarDate(year, month, 1),
    CalendarDate(year, month, CalendarDate.daysInMonth(year, month)),
  );

  factory DatePeriod.year(int year) =>
      DatePeriod(CalendarDate(year, 1, 1), CalendarDate(year, 12, 31));

  final CalendarDate start;
  final CalendarDate end;

  bool contains(CalendarDate d) => !d.isBefore(start) && !d.isAfter(end);

  @override
  bool operator ==(Object other) =>
      other is DatePeriod && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => '$start..$end';
}

/// Account attributes that affect totals.
final class AccountInfo {
  const AccountInfo({
    required this.id,
    required this.kind,
    required this.currency,
    this.includeInNetWorth = true,
    this.isSpendable = false,
  });

  final String id;
  final AccountKind kind;
  final Currency currency;
  final bool includeInNetWorth;
  final bool isSpendable;

  bool get isLiability => kind.accountClass == AccountClass.liability;
}

/// Category attributes that affect totals.
final class CategoryInfo {
  const CategoryInfo({required this.id, required this.kind, this.parentId});
  final String id;
  final CategoryKind kind;
  final String? parentId;
}

/// One posting of a live (non-deleted) transaction, with its date.
final class PostedEntry {
  const PostedEntry({
    required this.amount,
    required this.occurredOn,
    this.accountId,
    this.categoryId,
  });

  final String? accountId;
  final String? categoryId;
  final Money amount;
  final CalendarDate occurredOn;
}

/// Reference aggregation over raw postings, in pure Dart.
///
/// Production queries use indexed SQL aggregates; this class defines the
/// expected results and is used by parity tests (FINANCIAL_ENGINE §6).
final class LedgerAggregator {
  const LedgerAggregator(this.entries);
  final Iterable<PostedEntry> entries;

  /// Ledger balance per account, entries dated on or before [asOf] (all if
  /// null). Accounts with no qualifying entries are absent.
  Map<String, Money> accountBalances({CalendarDate? asOf}) {
    final out = <String, Money>{};
    for (final e in entries) {
      final id = e.accountId;
      if (id == null) continue;
      if (asOf != null && e.occurredOn.isAfter(asOf)) continue;
      out[id] = (out[id] ?? Money.zero(e.amount.currency)) + e.amount;
    }
    return out;
  }

  /// Raw (debit-positive) postings per category within [period].
  Map<String, CurrencyTotals> categorySums(DatePeriod period) {
    final acc = <String, List<Money>>{};
    for (final e in entries) {
      final id = e.categoryId;
      if (id == null || !period.contains(e.occurredOn)) continue;
      (acc[id] ??= []).add(e.amount);
    }
    return {for (final e in acc.entries) e.key: CurrencyTotals.of(e.value)};
  }
}

/// Assets, liabilities and what is spendable at a point in time.
///
/// These are distinct figures and must be labelled distinctly in the UI
/// (PRODUCT_REQUIREMENTS §6).
final class BalanceSheet {
  const BalanceSheet({
    required this.assets,
    required this.liabilities,
    required this.availableToSpend,
    required this.displayBalances,
  });

  /// Σ asset balances included in net worth (overdrafts count negative).
  final CurrencyTotals assets;

  /// Amount owed: −Σ liability balances included in net worth (an overpaid
  /// card counts negative).
  final CurrencyTotals liabilities;

  /// Σ balances of asset accounts flagged spendable.
  final CurrencyTotals availableToSpend;

  /// Per account, in display terms (owed for liabilities). Accounts without
  /// entries show zero.
  final Map<String, Money> displayBalances;

  CurrencyTotals get netWorth => assets - liabilities;
}

/// Income, expenses and net cash flow over a period.
final class CashFlow {
  const CashFlow({
    required this.income,
    required this.expenses,
    required this.incomeByCategory,
    required this.expensesByCategory,
  });

  /// Earned (positive). Transfers and equity never count.
  final CurrencyTotals income;

  /// Spent, net of refunds (positive; negative if refunds exceed spending).
  final CurrencyTotals expenses;

  /// Display-positive totals per category (rolled up if requested).
  final Map<String, CurrencyTotals> incomeByCategory;
  final Map<String, CurrencyTotals> expensesByCategory;

  CurrencyTotals get net => income - expenses;

  /// Every total and category total converted into [base] where [rates]
  /// has a rate ([CurrencyTotals.convertedInto]); parts without a rate are
  /// kept in their own currency. Totals are converted as totals, so they
  /// equal converting [income] or [expenses] directly; category totals
  /// are converted one by one and may differ from them by rounding.
  CashFlow convertedInto(Currency base, RateProvider rates) {
    Map<String, CurrencyTotals> each(Map<String, CurrencyTotals> m) =>
        Map.unmodifiable({
          for (final e in m.entries) e.key: e.value.convertedInto(base, rates),
        });
    return CashFlow(
      income: income.convertedInto(base, rates),
      expenses: expenses.convertedInto(base, rates),
      incomeByCategory: each(incomeByCategory),
      expensesByCategory: each(expensesByCategory),
    );
  }
}

/// Combines aggregated balances and category sums into the figures users
/// see. Shared by the SQL path and the reference path, so parity tests
/// compare aggregation only.
final class FinancialCalculator {
  const FinancialCalculator();

  BalanceSheet balanceSheet(
    Iterable<AccountInfo> accounts,
    Map<String, Money> ledgerBalances,
  ) {
    final assets = <Money>[];
    final owed = <Money>[];
    final spendable = <Money>[];
    final display = <String, Money>{};
    for (final a in accounts) {
      final ledger = ledgerBalances[a.id] ?? Money.zero(a.currency);
      if (ledger.currency != a.currency) {
        throw StateError('Balance currency differs from account ${a.id}');
      }
      display[a.id] = a.isLiability ? -ledger : ledger;
      if (a.isLiability) {
        if (a.includeInNetWorth) owed.add(-ledger);
      } else {
        if (a.includeInNetWorth) assets.add(ledger);
        if (a.isSpendable) spendable.add(ledger);
      }
    }
    return BalanceSheet(
      assets: CurrencyTotals.of(assets),
      liabilities: CurrencyTotals.of(owed),
      availableToSpend: CurrencyTotals.of(spendable),
      displayBalances: Map.unmodifiable(display),
    );
  }

  /// [rollUpToParent]: child category totals are added to their top-level
  /// parent (for dashboards and budgets on parent categories).
  CashFlow cashFlow(
    Iterable<CategoryInfo> categories,
    Map<String, CurrencyTotals> categorySums, {
    bool rollUpToParent = false,
  }) {
    final byId = {for (final c in categories) c.id: c};
    final income = <String, CurrencyTotals>{};
    final expenses = <String, CurrencyTotals>{};
    var incomeTotal = CurrencyTotals.zero;
    var expenseTotal = CurrencyTotals.zero;

    for (final e in categorySums.entries) {
      final c = byId[e.key];
      if (c == null) {
        throw StateError('Postings to unknown category ${e.key}');
      }
      final key = rollUpToParent ? (c.parentId ?? c.id) : c.id;
      switch (c.kind) {
        case CategoryKind.income:
          final v = -e.value;
          income[key] = (income[key] ?? CurrencyTotals.zero) + v;
          incomeTotal += v;
        case CategoryKind.expense:
          expenses[key] = (expenses[key] ?? CurrencyTotals.zero) + e.value;
          expenseTotal += e.value;
        case CategoryKind.equity:
          break; // opening balances, adjustments, FX: never cash flow
      }
    }
    return CashFlow(
      income: incomeTotal,
      expenses: expenseTotal,
      incomeByCategory: Map.unmodifiable(income),
      expensesByCategory: Map.unmodifiable(expenses),
    );
  }
}
