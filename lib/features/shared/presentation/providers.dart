import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../core/database/centsy_database.dart';
import '../../analytics/presentation/analytics_view_model.dart';
import '../../analytics/presentation/period_report_view_model.dart';
import '../../budgets/data/budget_repository.dart';
import '../../debts/data/debt_repository.dart';
import '../../debts/presentation/debt_view_model.dart';
import '../../entitlements/entitlement_service.dart';
import '../../exchange_rates/data/exchange_rate_repository.dart';
import '../../goals/data/goal_repository.dart';
import '../../goals/presentation/goals_view_model.dart';
import '../../ledger/data/activity_query_repository.dart';
import '../../recurring/data/recurring_repository.dart';
import '../../recurring/presentation/recurring_view_model.dart';
import '../../settings/application/preferences.dart';
import 'live_view_models.dart';
import 'view_models.dart';

/// Screen data, read from the encrypted ledger (M3.1). Live: every
/// provider updates when the data changes. Screens never see database
/// rows; they get the view models of view_models.dart.

/// The profile's base currency (figures are shown in it).
final baseCurrencyProvider = FutureProvider<Currency>(
  (ref) => ref
      .watch(profileRepositoryProvider)
      .baseCurrencyOf(ref.watch(profileIdProvider)),
);

/// The profile's stored exchange rates, newest first within a pair (M4.4).
final exchangeRatesProvider = StreamProvider<List<StoredRate>>(
  (ref) => ref
      .watch(exchangeRateRepositoryProvider)
      .watch(ref.watch(profileIdProvider)),
);

/// Every stored rate, looked up by date: totals convert with it.
final rateBookProvider = FutureProvider<RateBook>(
  (ref) async => bookOf(await ref.watch(exchangeRatesProvider.future)),
);

/// Every account of the profile (archived included) with its balance.
final accountStatesProvider = StreamProvider<List<AccountState>>(
  (ref) => ref
      .watch(activityQueryProvider)
      .watchAccounts(ref.watch(profileIdProvider)),
);

/// Accounts as list summaries, in their sort order.
final accountListProvider = FutureProvider<List<AccountSummary>>((ref) async {
  final today = ref.watch(todayProvider);
  return [
    for (final a in await ref.watch(accountStatesProvider.future))
      accountSummaryOf(a, today),
  ];
});

/// Each live credit card's statement, due date and available credit
/// today (M4.2), by account id; archived cards included. Updates with
/// any ledger change (through the account balances) and with the date.
final cardStatusesProvider = FutureProvider<Map<String, CardStatus>>((
  ref,
) async {
  final today = ref.watch(todayProvider);
  final accounts = await ref.watch(accountStatesProvider.future);
  final query = ref.watch(activityQueryProvider);
  return {
    for (final a in accounts)
      if (a.kind == AccountKind.creditCard)
        a.id: await query.cardStatus(a, today),
  };
});

/// Register rows loaded per step; "Show earlier" loads this many more.
const registerPageSize = 150;

/// What a register asks for: the account and how many rows at least.
typedef RegisterKey = ({String accountId, int count});

/// The newest live transactions touching one account: at least `count`
/// of them, ending on a whole day (M7.3: an account holding 20,000
/// transactions loaded and built every row at once).
final accountActivityProvider =
    StreamProvider.family<ActivityPage, RegisterKey>(
      (ref, key) => ref
          .watch(activityQueryProvider)
          .watchActivityPage(
            ref.watch(profileIdProvider),
            minCount: key.count,
            accountId: key.accountId,
          ),
    );

/// Every live transaction touching one account, newest first: a debt's
/// history, which stays short (an account register pages instead).
final accountAllActivityProvider =
    StreamProvider.family<List<Activity>, String>(
      (ref, accountId) => ref
          .watch(activityQueryProvider)
          .watchActivity(ref.watch(profileIdProvider), accountId: accountId),
    );

/// One account with the newest part of its register; null when it does
/// not exist (deleted). Each row's balance walks back from the current
/// balance, so a page shows the same balances as the whole register.
final accountDetailLiveProvider =
    FutureProvider.family<AccountDetailViewModel?, RegisterKey>((
      ref,
      key,
    ) async {
      final accounts = await ref.watch(accountStatesProvider.future);
      final account = accounts.where((a) => a.id == key.accountId).firstOrNull;
      if (account == null) return null;
      final page = await ref.watch(accountActivityProvider(key).future);
      return accountDetailOf(
        account,
        page.items,
        ref.watch(todayProvider),
        hasMore: page.hasMore,
      );
    });

/// The raw account (for the edit form).
final accountStateProvider = FutureProvider.family<AccountState?, String>(
  (ref, id) async => (await ref.watch(
    accountStatesProvider.future,
  )).where((a) => a.id == id).firstOrNull,
);

/// How many dashboard rows "Recent" shows.
const recentCount = 6;

final recentActivityProvider = StreamProvider<List<Activity>>(
  (ref) => ref
      .watch(activityQueryProvider)
      .watchActivity(ref.watch(profileIdProvider), limit: recentCount),
);

/// Pickable categories of one kind (Add screen).
final categoryChoicesProvider =
    StreamProvider.family<List<CategoryChoice>, CategoryKind>(
      (ref, kind) => ref
          .watch(activityQueryProvider)
          .watchCategoryChoices(ref.watch(profileIdProvider), kind),
    );

final categoriesByIdProvider = StreamProvider<Map<String, CategoryRow>>(
  (ref) => ref
      .watch(activityQueryProvider)
      .watchCategoriesById(ref.watch(profileIdProvider)),
);

/// How many categories "Where it went" names before grouping the rest.
const breakdownSlices = 4;

/// The profile's budget and its lines (null before the first limit).
final budgetStateProvider = StreamProvider<BudgetState?>(
  (ref) =>
      ref.watch(budgetRepositoryProvider).watch(ref.watch(profileIdProvider)),
);

/// One month of the budget, from the engine's [BudgetCalculator]
/// (BudgetProgressService), recomputed whenever the ledger or the budget
/// changes.
final budgetMonthProvider = FutureProvider.family<BudgetsViewModel, (int, int)>(
  (ref, yearMonth) async {
    final (year, month) = yearMonth;
    final profile = ref.watch(profileIdProvider);
    // Account balances change with every posting: re-run on ledger writes.
    await ref.watch(accountStatesProvider.future);
    final budget = await ref.watch(budgetStateProvider.future);
    final categories = await ref.watch(categoriesByIdProvider.future);
    final base = await ref.watch(baseCurrencyProvider.future);
    final progress = await ref
        .read(budgetProgressServiceProvider)
        .progress(profile, budget, DatePeriod.month(year, month));
    return budgetsViewModelOf(
      year: year,
      month: month,
      baseCurrency: base,
      budget: budget,
      progress: progress,
      categories: categories,
    );
  },
);

/// One month's report for the Analytics screen, from the engine's
/// [ReportCalculator] (ReportService), recomputed whenever the ledger or
/// the exchange rates change. Other currencies count at the user's rates
/// (M4.5, ADR-041).
final analyticsMonthProvider =
    FutureProvider.family<AnalyticsViewModel, (int, int)>((
      ref,
      yearMonth,
    ) async {
      final (year, month) = yearMonth;
      final profile = ref.watch(profileIdProvider);
      // Account balances change with every posting: re-run on ledger writes.
      await ref.watch(accountStatesProvider.future);
      final categories = await ref.watch(categoriesByIdProvider.future);
      final base = await ref.watch(baseCurrencyProvider.future);
      final rates = await ref.watch(rateBookProvider.future);
      final report = await ref
          .read(reportServiceProvider)
          .monthly(
            profile,
            year: year,
            month: month,
            currency: base,
            today: ref.watch(todayProvider),
            rates: rates,
          );
      return analyticsViewModelOf(
        year: year,
        month: month,
        report: report,
        categories: categories,
        today: ref.watch(todayProvider),
      );
    });

/// The report over any period (M4.5: year over year, custom periods),
/// from the engine's [PeriodReportCalculator] (ReportService), in the base
/// currency at the user's rates; recomputed whenever the ledger, the rates
/// or the date change.
final periodReportProvider = FutureProvider.family<PeriodReport, DatePeriod>((
  ref,
  period,
) async {
  final profile = ref.watch(profileIdProvider);
  // Account balances change with every posting: re-run on ledger writes.
  await ref.watch(accountStatesProvider.future);
  final base = await ref.watch(baseCurrencyProvider.future);
  final rates = await ref.watch(rateBookProvider.future);
  return ref
      .read(reportServiceProvider)
      .period(
        profile,
        period,
        currency: base,
        today: ref.watch(todayProvider),
        rates: rates,
      );
});

/// The Year and Custom views of Analytics (M4.5b): [periodReportProvider]
/// with category names.
final analyticsPeriodProvider =
    FutureProvider.family<PeriodReportViewModel, DatePeriod>((
      ref,
      period,
    ) async {
      final report = await ref.watch(periodReportProvider(period).future);
      final categories = await ref.watch(categoriesByIdProvider.future);
      return periodReportViewModelOf(report: report, categories: categories);
    });

/// Every live goal of the profile with what is saved (live: goals,
/// set-asides and the ledger).
final goalStatesProvider = StreamProvider<List<GoalState>>(
  (ref) =>
      ref.watch(goalRepositoryProvider).watch(ref.watch(profileIdProvider)),
);

/// The Goals screen: goals by status with today's figures and the plan's
/// limit of active goals.
final goalsViewModelProvider = FutureProvider<GoalsViewModel>(
  (ref) async => goalsViewModelOf(
    await ref.watch(goalStatesProvider.future),
    today: ref.watch(todayProvider),
    freeLimit: ref.watch(entitlementServiceProvider).limit(Feature.activeGoals),
  ),
);

/// Set-asides and take-backs of one goal, newest first.
final goalAllocationsProvider =
    StreamProvider.family<List<GoalAllocation>, String>(
      (ref, goalId) =>
          ref.watch(goalRepositoryProvider).watchAllocations(goalId),
    );

/// Every live debt of the profile (archived too) with its figures from the
/// ledger (live: debts, accounts and postings).
final debtStatesProvider = StreamProvider<List<DebtState>>(
  (ref) =>
      ref.watch(debtRepositoryProvider).watch(ref.watch(profileIdProvider)),
);

/// Open debts for the Accounts screen, by direction, with today's figures.
final debtsViewModelProvider = FutureProvider<DebtsViewModel>(
  (ref) async => debtsViewModelOf(
    await ref.watch(debtStatesProvider.future),
    ref.watch(todayProvider),
  ),
);

/// The debt held by account [accountId] with today's figures; null when
/// the account holds none.
final debtOfAccountProvider = FutureProvider.family<DebtItem?, String>((
  ref,
  accountId,
) async {
  final debts = await ref.watch(debtStatesProvider.future);
  final debt = debts.where((d) => d.accountId == accountId).firstOrNull;
  return debt == null ? null : debtItemOf(debt, ref.watch(todayProvider));
});

/// The history of the debt held by [accountId], newest first.
final debtHistoryProvider = FutureProvider.family<List<DebtHistoryRow>, String>(
  (ref, accountId) async {
    final item = await ref.watch(debtOfAccountProvider(accountId).future);
    if (item == null) return const [];
    return debtHistoryOf(
      item.debt,
      await ref.watch(accountAllActivityProvider(accountId).future),
    );
  },
);

/// Every live recurring template of the profile, next due first.
final recurringTemplatesProvider = StreamProvider<List<RecurringTemplate>>(
  (ref) => ref
      .watch(recurringRepositoryProvider)
      .watch(ref.watch(profileIdProvider)),
);

/// The Recurring screen: templates grouped by what they need today.
final recurringViewModelProvider = FutureProvider<RecurringViewModel>(
  (ref) async => recurringViewModelOf(
    await ref.watch(recurringTemplatesProvider.future),
    today: ref.watch(todayProvider),
    freeLimit: ref
        .watch(entitlementServiceProvider)
        .limit(Feature.activeRecurring),
  ),
);

/// Transactions one template recorded, newest first.
final recurringHistoryProvider = StreamProvider.family<List<Activity>, String>(
  (ref, templateId) => ref
      .watch(activityQueryProvider)
      .watchActivity(
        ref.watch(profileIdProvider),
        recurringTemplateId: templateId,
      ),
);

/// Dashboard figures from the engine's balance sheet and cash flow
/// (FinancialSummaryService), recomputed whenever the ledger changes.
final dashboardLiveProvider = FutureProvider<DashboardViewModel>((ref) async {
  final today = ref.watch(todayProvider);
  // Captions hold formatted dates ("Due Nov 30"): redo them in a new format.
  ref.watch(preferencesProvider.select((p) => p.value?.dateStyle));
  final profile = ref.watch(profileIdProvider);
  // Watching these re-runs the figures after any change to the data.
  final accounts = await ref.watch(accountListProvider.future);
  final recent = await ref.watch(recentActivityProvider.future);
  final categories = await ref.watch(categoriesByIdProvider.future);
  final currency = await ref.watch(baseCurrencyProvider.future);
  final templates = await ref.watch(recurringTemplatesProvider.future);
  final budgets = await ref.watch(
    budgetMonthProvider((today.year, today.month)).future,
  );
  // Other currencies count at the latest rate on or before today; those
  // without one are listed, never added 1:1 (FINANCIAL_ENGINE §6).
  final rates = (await ref.watch(rateBookProvider.future)).on(today);
  Money inBase(CurrencyTotals t) => t.convert(currency, rates).known;
  final summary = ref.read(financialSummaryProvider);
  final sheet = await summary.balanceSheet(profile, asOf: today);
  final flow = await summary.cashFlow(
    profile,
    DatePeriod.month(today.year, today.month),
    rollUpToParent: true,
  );
  return DashboardViewModel(
    today: today,
    availableToSpend: inBase(sheet.availableToSpend),
    assets: inBase(sheet.assets),
    netWorth: inBase(sheet.netWorth),
    owed: inBase(sheet.liabilities),
    monthIncome: inBase(flow.income),
    monthExpenses: inBase(flow.expenses),
    spendingByCategory: spendingSlices({
      for (final e in flow.expensesByCategory.entries)
        categories[e.key]?.name ?? 'Other': inBase(e.value),
    }, currency),
    accounts: [
      for (final a in accounts)
        if (!a.isArchived) a,
    ],
    budgets: dashboardBudgetLines(budgets),
    upcoming: upcomingBillsOf(templates, today),
    recent: [for (final a in recent) listItemOf(a)],
    otherCurrencies: sheet.netWorth.convert(currency, rates).unconverted,
  );
});

/// The largest [breakdownSlices] positive amounts, then the rest summed as
/// "Other".
List<CategorySlice> spendingSlices(
  Map<String, Money> byCategory,
  Currency currency,
) {
  final positive =
      [
        for (final e in byCategory.entries)
          if (e.value.isPositive) CategorySlice(e.key, e.value),
      ]..sort((a, b) {
        final byAmount = b.amount.compareTo(a.amount);
        return byAmount != 0 ? byAmount : a.category.compareTo(b.category);
      });
  if (positive.length <= breakdownSlices + 1) return positive;
  return [
    ...positive.take(breakdownSlices),
    CategorySlice(
      'Other',
      Money.sum(positive.skip(breakdownSlices).map((s) => s.amount), currency),
    ),
  ];
}

/// One live transaction (editor, details); null once it is deleted.
final activityByIdProvider = StreamProvider.family<Activity?, String>(
  (ref, id) => ref
      .watch(activityQueryProvider)
      .watchActivityById(ref.watch(profileIdProvider), id),
);

/// Live postings per category id (orders the Add screen's categories).
final categoryUseProvider = StreamProvider<Map<String, int>>(
  (ref) => ref
      .watch(activityQueryProvider)
      .watchCategoryUse(ref.watch(profileIdProvider)),
);
