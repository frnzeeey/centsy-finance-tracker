import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'destinations.dart';
import 'shell/adaptive_shell.dart';
import 'shell/placeholder_page.dart';

/// Milestone that replaces each placeholder (docs/MASTER_ROADMAP.md).
const _milestones = {
  AppDestination.dashboard: 'M3.3',
  AppDestination.transactions: 'M3.2',
  AppDestination.accounts: 'M3.1',
  AppDestination.budgets: 'M3.4',
  AppDestination.analytics: 'M3.7',
  AppDestination.goals: 'M3.5',
  AppDestination.recurring: 'M3.6',
  AppDestination.settings: 'M3.9',
};

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Builds the app router. One shell branch per [AppDestination] (state
/// kept per branch); the add flow opens above the shell.
GoRouter buildRouter({String initialLocation = '/'}) => GoRouter(
  navigatorKey: rootNavigatorKey,
  initialLocation: initialLocation,
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => AdaptiveShell(shell: shell),
      branches: [
        for (final d in AppDestination.values)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: d.path,
                builder: (context, state) =>
                    PlaceholderPage(destination: d, milestone: _milestones[d]!),
              ),
            ],
          ),
      ],
    ),
    GoRoute(
      path: addTransactionPath,
      parentNavigatorKey: rootNavigatorKey,
      pageBuilder: (context, state) => const MaterialPage(
        fullscreenDialog: true,
        child: AddTransactionPlaceholder(),
      ),
    ),
  ],
);

final routerProvider = Provider<GoRouter>((ref) {
  final router = buildRouter();
  ref.onDispose(router.dispose);
  return router;
});
