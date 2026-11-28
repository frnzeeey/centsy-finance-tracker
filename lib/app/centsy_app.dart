import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/design_system.dart';
import '../features/app_lock/presentation/app_lock_gate.dart';
import '../features/backup/presentation/restore_flow.dart';
import '../features/cloud_backup/presentation/cloud_backup_runner.dart';
import '../features/entitlements/presentation/purchase_runner.dart';
import '../features/onboarding/presentation/onboarding_screen.dart';
import '../features/recurring/presentation/recurring_runner.dart';
import '../features/settings/application/preferences.dart';
import '../features/sync/presentation/sync_runner.dart';
import 'data_providers.dart';
import 'destinations.dart';
import 'router.dart';
import 'shell/app_shortcuts.dart';
import 'startup_screens.dart';

/// Startup gate: open the database, then onboarding on first run, then the
/// app. The router (and every screen reading data) exists only once the
/// database is open and a profile is set up.
///
/// The user's preferences (theme, reduce transparency, date format) apply
/// from here. Before the database is open they are unknown, so the splash
/// and the start-up error screen follow the device.
class CentsyApp extends ConsumerWidget {
  const CentsyApp({super.key});

  static final _light = buildCentsyTheme(Brightness.light);
  static final _dark = buildCentsyTheme(Brightness.dark);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A restore closes and reopens the database behind the splash.
    if (ref.watch(databaseReopeningProvider)) {
      return _plain(const StartupSplash());
    }
    final session = ref.watch(sessionProvider);
    final preferences = ref.watch(preferencesProvider);
    // Wait for the preferences too, so the app does not open in the
    // device's theme and switch a moment later. A failed read uses the
    // defaults rather than blocking the app.
    if (session.hasValue && preferences.isLoading && !preferences.hasValue) {
      return _plain(const StartupSplash());
    }
    final prefs = preferences.value ?? const AppPreferences();
    return session.when(
      data: (s) => s.onboarded
          ? _RouterApp(prefs)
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
              prefs,
            ),
      error: (error, _) => _plain(
        StartupErrorScreen(
          error: error,
          onRetry: () => ref.invalidate(databaseProvider),
          // Restoring needs only the file's location, not an open database.
          onRestore: ref.watch(databaseFileProvider).hasValue
              ? (context) => runRestoreFlow(context, ref)
              : null,
        ),
      ),
      loading: () => _plain(const StartupSplash()),
    );
  }

  static Widget _plain(
    Widget home, [
    AppPreferences prefs = const AppPreferences(),
  ]) => MaterialApp(
    title: 'Centsy',
    debugShowCheckedModeBanner: false,
    theme: _light,
    darkTheme: _dark,
    themeMode: themeModeOf(prefs.theme),
    builder: (context, child) => GlassScope(
      reduceTransparency: prefs.reduceTransparency,
      child: child ?? const SizedBox(),
    ),
    home: home,
  );
}

/// The Flutter theme mode for [choice].
ThemeMode themeModeOf(ThemeChoice choice) => switch (choice) {
  ThemeChoice.system => ThemeMode.system,
  ThemeChoice.light => ThemeMode.light,
  ThemeChoice.dark => ThemeMode.dark,
};

class _RouterApp extends ConsumerStatefulWidget {
  const _RouterApp(this.prefs);

  final AppPreferences prefs;

  @override
  ConsumerState<_RouterApp> createState() => _RouterAppState();
}

class _RouterAppState extends ConsumerState<_RouterApp> {
  @override
  void didUpdateWidget(_RouterApp old) {
    super.didUpdateWidget(old);
    if (widget.prefs.dateStyle == old.prefs.dateStyle) return;
    // Dates are written by plain functions (shortDate, longDate…) reading
    // DateStyle.current (set by PreferencesNotifier), so nothing tells the
    // screens to rebuild: mark every element dirty once this frame is done.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      void rebuild(Element element) {
        element.markNeedsBuild();
        element.visitChildren(rebuild);
      }

      (context as Element).visitChildren(rebuild);
    });
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'Centsy',
      debugShowCheckedModeBanner: false,
      theme: CentsyApp._light,
      darkTheme: CentsyApp._dark,
      themeMode: themeModeOf(widget.prefs.theme),
      routerConfig: router,
      builder: (context, child) => GlassScope(
        reduceTransparency: widget.prefs.reduceTransparency,
        // The lock screen covers everything, keyboard shortcuts included.
        child: AppLockGate(
          child: AppShortcuts(
            router: router,
            child: RecurringRunner(
              router: router,
              child: SyncRunner(
                child: CloudBackupRunner(
                  child: PurchaseRunner(
                    child: _NoticeToast(child: child ?? const SizedBox()),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows the pending app notice (appNoticeProvider) once the app is on
/// screen, e.g. "Backup restored" after a restore reopened it.
class _NoticeToast extends ConsumerStatefulWidget {
  const _NoticeToast({required this.child});
  final Widget child;

  @override
  ConsumerState<_NoticeToast> createState() => _NoticeToastState();
}

class _NoticeToastState extends ConsumerState<_NoticeToast> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final message = ref.read(appNoticeProvider.notifier).take();
      if (message != null && mounted) {
        showToast(context, message, tone: ToastTone.success);
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
