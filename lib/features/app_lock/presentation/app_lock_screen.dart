import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../application/app_lock.dart';
import '../data/device_auth.dart';
import 'pin_entry.dart';
import 'pin_wait.dart';

/// "fingerprint or face", or "Windows Hello" on Windows.
String quickUnlockName() => defaultTargetPlatform == TargetPlatform.windows
    ? 'Windows Hello'
    : 'fingerprint or face';

/// Covers the app while it is locked (AppLockGate): the PIN, fingerprint
/// or face, and a way back in after a forgotten PIN.
class AppLockScreen extends ConsumerStatefulWidget {
  const AppLockScreen({super.key});

  @override
  ConsumerState<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends ConsumerState<AppLockScreen>
    with PinWaitCountdown {
  /// Set after the device confirmed the user (forgotten PIN).
  NewPinSteps? _newPin;
  String? _message;
  var _busy = false;
  var _noRecovery = false;

  AppLockNotifier get _lock => ref.read(appLockProvider.notifier);

  @override
  void initState() {
    super.initState();
    syncWait();
    // Offer fingerprint or face straight away; the PIN stays available.
    if (ref.read(appLockProvider).value?.biometrics ?? false) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _biometrics();
      });
    }
  }

  @override
  void onWaitOver() => setState(() => _message = null);

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unlock(String pin) => _run(() async {
    final check = await _lock.unlockWithPin(pin);
    if (check is PinAccepted || !mounted) return;
    _message = pinCheckMessage(check);
    syncWait();
  });

  Future<void> _biometrics() => _run(() async {
    final result = await _lock.unlockWithBiometrics();
    if (!mounted) return;
    _message = switch (result) {
      DeviceAuthResult.success || DeviceAuthResult.cancelled => _message,
      DeviceAuthResult.lockedOut =>
        'Too many tries with ${quickUnlockName()}. Use your PIN.',
      DeviceAuthResult.unavailable =>
        "${_capitalized(quickUnlockName())} isn't available. Use your PIN.",
    };
  });

  Future<void> _forgot() async {
    if (!(ref.read(appLockProvider).value?.deviceRecovery ?? false)) {
      setState(() => _noRecovery = true);
      return;
    }
    await _run(() async {
      final result = await _lock.confirmWithDevice();
      if (!mounted) return;
      switch (result) {
        case DeviceAuthResult.success:
          _newPin = NewPinSteps();
          _message = null;
        case DeviceAuthResult.cancelled:
          break;
        case DeviceAuthResult.lockedOut || DeviceAuthResult.unavailable:
          _message =
              "Your device couldn't confirm it's you. Try again later, or "
              'use your PIN.';
      }
    });
  }

  Future<void> _choose(String pin) async {
    final steps = _newPin!;
    final chosen = steps.submit(pin);
    if (chosen == null) {
      setState(() {});
      return;
    }
    await _run(() => _lock.resetPin(chosen));
  }

  static String _capitalized(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider).value ?? const AppLockState();
    final c = context.centsy;
    final secondary = Theme.of(
      context,
    ).textTheme.bodyMedium?.copyWith(color: c.textSecondary);
    final steps = _newPin;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(Space.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    label: 'Centsy is locked',
                    child: const CentsyLogo(height: 32),
                  ),
                  const SizedBox(height: Space.xl),
                  if (steps == null)
                    PinEntry(
                      key: const ValueKey('unlock'),
                      prompt: 'Enter your PIN',
                      message: waitText ?? _message,
                      isError: true,
                      enabled: !_busy && !waiting,
                      onSubmit: _unlock,
                    )
                  else
                    PinEntry(
                      key: ValueKey('new-${steps.confirming}'),
                      prompt: steps.prompt,
                      message: steps.message ?? steps.hint,
                      isError: steps.message != null,
                      enabled: !_busy,
                      onSubmit: _choose,
                    ),
                  const SizedBox(height: Space.md),
                  if (steps == null) ...[
                    if (lock.biometrics)
                      TextButton.icon(
                        onPressed: _busy ? null : _biometrics,
                        icon: const Icon(Symbols.fingerprint_rounded),
                        label: Text('Use ${quickUnlockName()}'),
                      ),
                    TextButton(
                      onPressed: _busy ? null : _forgot,
                      child: const Text('Forgot PIN?'),
                    ),
                    if (_noRecovery)
                      Padding(
                        padding: const EdgeInsets.only(top: Space.sm),
                        child: Text(
                          "Without the PIN, Centsy can't be opened on this "
                          'device. The only way back in is to remove '
                          "Centsy's data from this device (on Android, clear "
                          'its storage in system settings) and then restore '
                          'a backup.',
                          textAlign: TextAlign.center,
                          style: secondary,
                        ),
                      ),
                  ] else
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => _run(_lock.turnOffAfterReset),
                      child: const Text('Turn off app lock instead'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
