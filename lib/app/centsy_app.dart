import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/theme.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/recurring/presentation/recurring_runner.dart';
import 'data_providers.dart';
import 'destinations.dart';
import 'router.dart';
import 'shell/app_shortcuts.dart';
import 'startup_screens.dart';

/// Startup gate: open the database, then onboarding on first run, then the
/// app. The router (and every screen reading data) exists only once the
/// database is open and a profile is set up.
class CentsyApp extends ConsumerWidget {
  const CentsyApp({super.key});

  static final _light = buildCentsyTheme(Brightness.light);
  static final _dark = buildCentsyTheme(Brightness.dark);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return session.when(
      data: (s) => s.onboarded
          ? const _RouterApp()
          : _plain(
              OnboardingScreen(
                onFinished: (exit) {
                  if (exit != OnboardingExit.addTransaction) return;
                  // The router app replaces this one on the next frame.
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => ref.read(routerProvider).push(addTransactionPath),
                  );
                },
              ),
            ),
      error: (error, _) => _plain(
        StartupErrorScreen(
          error: error,
          onRetry: () => ref.invalidate(databaseProvider),
        ),
      ),
      loading: () => _plain(const StartupSplash()),
    );
  }

  static Widget _plain(Widget home) => MaterialApp(
    title: 'Centsy',
    debugShowCheckedModeBanner: false,
    theme: _light,
    darkTheme: _dark,
    themeMode: ThemeMode.system,
    home: home,
  );
}

class _RouterApp extends ConsumerWidget {
  const _RouterApp();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Centsy',
      debugShowCheckedModeBanner: false,
      theme: CentsyApp._light,
      darkTheme: CentsyApp._dark,
      themeMode: ThemeMode.system,
      routerConfig: router,
      builder: (context, child) => AppShortcuts(
        router: router,
        child: RecurringRunner(
          router: router,
          child: child ?? const SizedBox(),
        ),
      ),
    );
  }
}
