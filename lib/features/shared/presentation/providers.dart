import 'package:flutter_riverpod/flutter_riverpod.dart';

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
