import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../ledger/data/activity_query_repository.dart';
import 'live_view_models.dart';
import 'sample_data.dart';
import 'view_models.dart';

/// Screen data. M1.4 serves [SampleData]; Phase 3 overrides these with
/// ledger-backed implementations (FinancialSummaryService etc.) without
/// touching the screens.
final dashboardProvider = Provider<DashboardViewModel>(
  (ref) => SampleData.dashboard(),
);

final transactionsProvider = Provider<List<TransactionListItem>>(
  (ref) => SampleData.transactions,
);

final accountsProvider = Provider<List<AccountSummary>>(
  (ref) => SampleData.accounts,
);

final accountDetailProvider = Provider.family<AccountDetailViewModel?, String>(
  (ref, id) => SampleData.accountDetail(id),
);

final budgetsProvider = Provider.family<BudgetsViewModel, (int, int)>(
  (ref, ym) => SampleData.budgetsFor(ym.$1, ym.$2),
);

/// Whether screens show the "Sample data" label.
final usingSampleDataProvider = Provider<bool>((ref) => true);

// ---------------------------------------------------------------------------
// Ledger-backed (M3.1). Live: they update whenever the data changes.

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
