import 'package:centsy_engine/centsy_engine.dart' show DebtDirection;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/gallery/design_gallery_page.dart';
import '../features/accounts/presentation/account_form_screen.dart';
import '../features/accounts/presentation/accounts_screens.dart';
import '../features/analytics/presentation/analytics_screen.dart';
import '../features/auth/presentation/account_screen.dart';
import '../features/backup/presentation/your_data_screen.dart';
import '../features/budgets/presentation/budgets_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/debts/presentation/debt_form_screen.dart';
import '../features/exchange_rates/presentation/exchange_rates_screen.dart';
import '../features/goals/presentation/goals_screen.dart';
import '../features/reconciliation/presentation/reconcile_screen.dart';
import '../features/recurring/presentation/recurring_form_screen.dart';
import '../features/recurring/presentation/recurring_screen.dart';
import '../features/settings/presentation/data_check_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/sync/presentation/sync_review_screen.dart';
import '../features/transactions/presentation/add_transaction_screen.dart';
import '../features/transactions/presentation/transactions_screen.dart';
import 'destinations.dart';
import 'shell/adaptive_shell.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

Widget _sectionRoot(AppDestination d, GoRouterState state) => switch (d) {
  AppDestination.dashboard => const DashboardScreen(),
  AppDestination.transactions => TransactionsScreen(
    initialSelectedId: state.uri.queryParameters['selected'],
  ),
  AppDestination.accounts => const AccountsScreen(),
  AppDestination.budgets => const BudgetsScreen(),
  AppDestination.analytics => const AnalyticsScreen(),
  AppDestination.goals => const GoalsScreen(),
  AppDestination.recurring => const RecurringScreen(),
  AppDestination.settings => const SettingsScreen(),
};

/// Builds the app router. One shell branch per [AppDestination] (state
/// kept per branch); the add flow opens above the shell.
GoRouter buildRouter({String initialLocation = '/'}) => GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: initialLocation,
  routes: [
    // Full-screen account forms, above the shell. Listed first so
    // "/accounts/new" is not read as an account id.
    GoRoute(
      path: '/accounts/new',
      pageBuilder: (context, state) => const MaterialPage(
        fullscreenDialog: true,
        child: AccountFormScreen(),
      ),
    ),
    // Debts live inside Accounts (ADR-037); a debt's page is its account's.
    GoRoute(
      path: newDebtPath,
      pageBuilder: (context, state) => MaterialPage(
        fullscreenDialog: true,
        child: DebtFormScreen(
          initialDirection:
              state.uri.queryParameters['direction'] == DebtDirection.iOwe.code
              ? DebtDirection.iOwe
              : null,
        ),
      ),
    ),
    GoRoute(
      path: '/accounts/debts/:id/edit',
      pageBuilder: (context, state) => MaterialPage(
        fullscreenDialog: true,
        child: DebtFormScreen(debtId: state.pathParameters['id']),
      ),
    ),
    // Reconciling an account against a statement (M4.3b): a working page
    // above the shell, back to the account page when done.
    GoRoute(
      path: '/accounts/:id/reconcile',
      builder: (context, state) =>
          ReconcileScreen(accountId: state.pathParameters['id']!),
    ),
    GoRoute(
      path: '/accounts/:id/edit',
      pageBuilder: (context, state) => MaterialPage(
        fullscreenDialog: true,
        child: AccountFormScreen(accountId: state.pathParameters['id']),
      ),
    ),
    GoRoute(
      path: newRecurringPath,
      pageBuilder: (context, state) => const MaterialPage(
        fullscreenDialog: true,
        child: RecurringFormScreen(),
      ),
    ),
    GoRoute(
      path: '/recurring/:id/edit',
      pageBuilder: (context, state) => MaterialPage(
        fullscreenDialog: true,
        child: RecurringFormScreen(templateId: state.pathParameters['id']),
      ),
    ),
    GoRoute(
      path: '/transactions/:id/edit',
      pageBuilder: (context, state) => MaterialPage(
        fullscreenDialog: true,
        child: AddTransactionScreen(transactionId: state.pathParameters['id']),
      ),
    ),
    GoRoute(
      path: '/transactions/:id/refund',
      pageBuilder: (context, state) => MaterialPage(
        fullscreenDialog: true,
        child: AddTransactionScreen(refundOfId: state.pathParameters['id']),
      ),
    ),
    GoRoute(
      path: '/data-check',
      builder: (context, state) => const DataCheckScreen(),
    ),
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AdaptiveShell(shell: shell),
      branches: [
        for (final d in AppDestination.values)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: d.path,
                builder: (context, state) => _sectionRoot(d, state),
                routes: [
                  if (d == AppDestination.accounts)
                    GoRoute(
                      path: ':id',
                      builder: (context, state) => AccountDetailScreen(
                        accountId: state.pathParameters['id']!,
                      ),
                    ),
                  if (d == AppDestination.goals)
                    GoRoute(
                      path: ':id',
                      builder: (context, state) =>
                          GoalDetailScreen(goalId: state.pathParameters['id']!),
                    ),
                  if (d == AppDestination.recurring)
                    GoRoute(
                      path: ':id',
                      builder: (context, state) => RecurringDetailScreen(
                        templateId: state.pathParameters['id']!,
                      ),
                    ),
                  if (d == AppDestination.settings)
                    GoRoute(
                      path: 'design-system',
                      builder: (context, state) => const DesignGalleryPage(),
                    ),
                  if (d == AppDestination.settings)
                    GoRoute(
                      path: 'rates',
                      builder: (context, state) => const ExchangeRatesScreen(),
                    ),
                  if (d == AppDestination.settings)
                    GoRoute(
                      path: 'data',
                      builder: (context, state) => const YourDataScreen(),
                    ),
                  if (d == AppDestination.settings)
                    GoRoute(
                      path: 'account',
                      builder: (context, state) => const AccountScreen(),
                      routes: [
                        GoRoute(
                          path: 'sync',
                          builder: (context, state) => const SyncReviewScreen(),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
      ],
    ),
    GoRoute(
      path: addTransactionPath,
      parentNavigatorKey: rootNavigatorKey,
      pageBuilder: (context, state) => MaterialPage(
        fullscreenDialog: true,
        child: AddTransactionScreen(
          initialKind: addKindFromQuery(state.uri.queryParameters['kind']),
          initialToAccountId: state.uri.queryParameters['to'],
          initialAmount: amountFromQuery(state.uri.queryParameters),
        ),
      ),
    ),
  ],
);

final routerProvider = Provider<GoRouter>((ref) {
  final router = buildRouter();
  ref.onDispose(router.dispose);
  return router;
});
