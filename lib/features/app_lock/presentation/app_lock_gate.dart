import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/startup_screens.dart';
import '../../../design_system/design_system.dart';
import '../../settings/application/preferences.dart';
import '../application/app_lock.dart';
import 'app_lock_screen.dart';

/// Puts the lock screen over the app while it is locked (ADR-036), and
/// tells the app lock when the app goes to the background and comes back.
///
/// The app stays mounted underneath, so a half-filled form and the place
/// in the app survive locking; meanwhile it is not painted, takes no
/// taps, keys or focus, is hidden from screen readers and its animations
/// are paused. Back does nothing while locked.
///
/// Also applies "Hide in recent apps" (WindowPrivacy).
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  /// Focus inside the app, so it can be given back after unlocking.
  final _appScope = FocusScopeNode(debugLabel: 'app under the lock');
  FocusNode? _focusBeforeLock;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(
      preferencesProvider.select((p) => p.value?.hideInRecents ?? false),
      (_, hide) => ref.read(windowPrivacyProvider).setHidden(hide),
      fireImmediately: true,
    );
    ref.listenManual(appLockProvider.select((l) => l.value?.locked), (
      was,
      locked,
    ) {
      if (locked == true) {
        final focus = FocusManager.instance.primaryFocus;
        _focusBeforeLock = focus != null && focus.ancestors.contains(_appScope)
            ? focus
            : null;
      } else if (was == true && locked == false) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _restoreFocus());
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _appScope.dispose();
    super.dispose();
  }

  /// Back where the user was, or at least inside the app so its keyboard
  /// shortcuts work.
  void _restoreFocus() {
    if (!mounted) return;
    final previous = _focusBeforeLock;
    _focusBeforeLock = null;
    if (previous != null &&
        previous.context != null &&
        previous.canRequestFocus) {
      previous.requestFocus();
    } else {
      _appScope.requestFocus();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lock = ref.read(appLockProvider.notifier);
    switch (state) {
      case AppLifecycleState.hidden:
        lock.appHidden();
      case AppLifecycleState.resumed:
        lock.appResumed();
      case AppLifecycleState.detached ||
          AppLifecycleState.inactive ||
          AppLifecycleState.paused:
        break;
    }
  }

  bool get _locked => ref.read(appLockProvider).value?.locked ?? true;

  /// Back does not reach the app under the lock screen.
  @override
  Future<bool> didPopRoute() async => _locked;

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);
    // Until the lock settings are read, nothing of the app is shown. Focus
    // is taken away only while locked: during that brief read the app's
    // autofocus must still work.
    final locked = lock.value?.locked ?? true;
    final excludeFocus = lock.value?.locked ?? false;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: locked,
          child: ExcludeFocus(
            excluding: excludeFocus,
            child: FocusScope(
              node: _appScope,
              child: TickerMode(enabled: !locked, child: widget.child),
            ),
          ),
        ),
        if (locked)
          switch (lock) {
            AsyncData() => const AppLockScreen(),
            AsyncError() => const _LockSettingsError(),
            _ => const StartupSplash(),
          },
      ],
    );
  }
}

/// The lock settings could not be read from secure storage. The app stays
/// covered: a lock that opens when it fails would not be a lock.
class _LockSettingsError extends ConsumerWidget {
  const _LockSettingsError();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: Center(
      child: ErrorState(
        icon: Symbols.lock_rounded,
        title: "Centsy couldn't check its lock",
        message:
            'Nothing has been changed. Try again; if it keeps happening, '
            'restart your device.',
        onRetry: () => ref.invalidate(appLockProvider),
      ),
    ),
  );
}
