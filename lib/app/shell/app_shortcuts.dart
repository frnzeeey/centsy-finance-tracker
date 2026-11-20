import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../destinations.dart';

/// App-wide keyboard shortcuts (docs/DESIGN_SYSTEM.md §5).
///
/// Installed above the router (via `MaterialApp.builder`) so key events
/// from any focused widget bubble up to it. Shortcuts placed inside the
/// shell are missed when focus sits on a route's focus scope.
class AppShortcuts extends StatelessWidget {
  const AppShortcuts({required this.router, required this.child, super.key});

  final GoRouter router;
  final Widget child;

  static const _digits = [
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
    LogicalKeyboardKey.digit5,
    LogicalKeyboardKey.digit6,
    LogicalKeyboardKey.digit7,
    LogicalKeyboardKey.digit8,
  ];

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.keyN, control: true): () {
        if (router.state.matchedLocation != addTransactionPath) {
          router.push(addTransactionPath);
        }
      },
      for (final (i, key) in _digits.indexed)
        SingleActivator(key, control: true): () =>
            router.go(AppDestination.values[i].path),
    },
    child: child,
  );
}
