import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../core/database/centsy_database.dart';
import '../../ledger/data/activity_query_repository.dart';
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

/// Every live transaction touching one account, newest first.
final accountActivityProvider = StreamProvider.family<List<Activity>, String>(
  (ref, accountId) => ref
      .watch(activityQueryProvider)
      .watchActivity(ref.watch(profileIdProvider), accountId: accountId),
);

/// One account with its register; null when it does not exist (deleted).
final accountDetailLiveProvider =
    FutureProvider.family<AccountDetailViewModel?, String>((ref, id) async {
      final accounts = await ref.watch(accountStatesProvider.future);
      final account = accounts.where((a) => a.id == id).firstOrNull;
      if (account == null) return null;
      final activity = await ref.watch(accountActivityProvider(id).future);
      return accountDetailOf(account, activity, ref.watch(todayProvider));
    });

/// The raw account (for the edit form).
final accountStateProvider = FutureProvider.family<AccountState?, String>(
  (ref, id) async => (await ref.watch(
    accountStatesProvider.future,
  )).where((a) => a.id == id).firstOrNull,
);

/// Every live transaction, newest first. (Paging for very long histories
/// arrives with the transactions milestone, M3.2.)
final allActivityProvider = StreamProvider<List<Activity>>(
  (ref) => ref
      .watch(activityQueryProvider)
      .watchActivity(ref.watch(profileIdProvider)),
);

final transactionListProvider = FutureProvider<List<TransactionListItem>>(
  (ref) async => [
    for (final a in await ref.watch(allActivityProvider.future)) listItemOf(a),
  ],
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

/// Dashboard figures from the engine's balance sheet and cash flow
/// (FinancialSummaryService), recomputed whenever the ledger changes.
final dashboardLiveProvider = FutureProvider<DashboardViewModel>((ref) async {
  final today = ref.watch(todayProvider);
  final profile = ref.watch(profileIdProvider);
  // Watching these re-runs the figures after any change to the data.
  final accounts = await ref.watch(accountListProvider.future);
  final recent = await ref.watch(recentActivityProvider.future);
  final categories = await ref.watch(categoriesByIdProvider.future);
  final currency = await ref.watch(baseCurrencyProvider.future);
  final summary = ref.read(financialSummaryProvider);
  final sheet = await summary.balanceSheet(profile, asOf: today);
  final flow = await summary.cashFlow(
    profile,
    DatePeriod.month(today.year, today.month),
    rollUpToParent: true,
  );
  return DashboardViewModel(
    today: today,
    availableToSpend: sheet.availableToSpend.of(currency),
    netWorth: sheet.netWorth.of(currency),
    owed: sheet.liabilities.of(currency),
    monthIncome: flow.income.of(currency),
    monthExpenses: flow.expenses.of(currency),
    spendingByCategory: spendingSlices({
      for (final e in flow.expensesByCategory.entries)
        categories[e.key]?.name ?? 'Other': e.value.of(currency),
    }, currency),
    accounts: [
      for (final a in accounts)
        if (!a.isArchived) a,
    ],
    // Budgets (M3.4) and bills (M3.6) have no data source yet: their
    // dashboard sections stay hidden until they do.
    budgets: const [],
    upcoming: const [],
    recent: [for (final a in recent) listItemOf(a)],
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

/// One live transaction (for the editor); null when it no longer exists.
final activityByIdProvider = FutureProvider.family<Activity?, String>(
  (ref, id) async => (await ref.watch(
    allActivityProvider.future,
  )).where((a) => a.id == id).firstOrNull,
);
