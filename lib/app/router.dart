import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/gallery/design_gallery_page.dart';
import '../features/accounts/presentation/account_form_screen.dart';
import '../features/accounts/presentation/accounts_screens.dart';
import '../features/analytics/presentation/analytics_screen.dart';
import '../features/backup/presentation/your_data_screen.dart';
import '../features/budgets/presentation/budgets_screen.dart';
import '../features/dashboard/presentation/dashboard_screen.dart';
import '../features/goals/presentation/goals_screen.dart';
import '../features/recurring/presentation/recurring_form_screen.dart';
import '../features/recurring/presentation/recurring_screen.dart';
import '../features/settings/presentation/data_check_screen.dart';
import '../features/transactions/presentation/add_transaction_screen.dart';
import '../features/transactions/presentation/transactions_screen.dart';
import 'destinations.dart';
import 'shell/adaptive_shell.dart';
import 'shell/placeholder_page.dart';

/// Milestone that replaces each remaining placeholder
/// (docs/MASTER_ROADMAP.md).
const _milestones = {AppDestination.settings: 'M3.9'};

/// Debug-only reference of tokens and components (M1.2).
const designGalleryPath = '/settings/design-system';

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
  _ => Builder(
    builder: (context) => PlaceholderPage(
      destination: d,
      milestone: _milestones[d]!,
      action: d == AppDestination.settings
          ? Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => context.go(yourDataPath),
                  icon: const Icon(Symbols.database_rounded),
                  label: const Text('Your data'),
                ),
                if (kDebugMode)
                  OutlinedButton.icon(
                    onPressed: () => context.go(designGalleryPath),
                    icon: const Icon(Symbols.palette_rounded),
                    label: const Text('Design system (debug)'),
                  ),
              ],
            )
          : null,
    ),
  ),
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
                      path: 'data',
                      builder: (context, state) => const YourDataScreen(),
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
