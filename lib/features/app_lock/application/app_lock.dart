import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart' show clockProvider;
import '../data/app_lock_store.dart';
import '../data/device_auth.dart';
import '../data/window_privacy.dart';
import 'pin_hash.dart';

/// How long Centsy may be in the background before it locks.
enum AutoLock {
  immediately(Duration.zero),
  after1Minute(Duration(minutes: 1)),
  after5Minutes(Duration(minutes: 5)),
  after15Minutes(Duration(minutes: 15));

  const AutoLock(this.after);

  final Duration after;

  static AutoLock parse(String? name) =>
      values.where((a) => a.name == name).firstOrNull ?? immediately;
}

/// The app lock (M3.9b, ADR-036): its settings and whether the app is
/// locked right now.
final class AppLockState {
  const AppLockState({
    this.enabled = false,
    this.biometrics = false,
    this.deviceRecovery = false,
    this.autoLock = AutoLock.immediately,
    this.locked = false,
    this.failures = 0,
    this.waitUntil,
  });

  /// A PIN is set and asked for.
  final bool enabled;

  /// Fingerprint, face or Windows Hello is offered as well as the PIN.
  final bool biometrics;

  /// The device had its own screen lock when the PIN was set, so it may
  /// confirm the user after a forgotten PIN. Not offered otherwise: on a
  /// device without one, anyone holding it could set one up and get in.
  final bool deviceRecovery;

  final AutoLock autoLock;

  /// The lock screen covers the app.
  final bool locked;

  /// Wrong PINs in a row.
  final int failures;

  /// Epoch milliseconds before which no PIN is checked, after too many
  /// wrong ones.
  final int? waitUntil;

  AppLockState copyWith({
    bool? enabled,
    bool? biometrics,
    bool? deviceRecovery,
    AutoLock? autoLock,
    bool? locked,
    int? failures,
    int? Function()? waitUntil,
  }) => AppLockState(
    enabled: enabled ?? this.enabled,
    biometrics: biometrics ?? this.biometrics,
    deviceRecovery: deviceRecovery ?? this.deviceRecovery,
    autoLock: autoLock ?? this.autoLock,
    locked: locked ?? this.locked,
    failures: failures ?? this.failures,
    waitUntil: waitUntil == null ? this.waitUntil : waitUntil(),
  );
}

/// The answer to a PIN.
sealed class PinCheck {
  const PinCheck();
}

final class PinAccepted extends PinCheck {
  const PinAccepted();
}

/// Wrong, with [triesLeft] before a wait.
final class PinRejected extends PinCheck {
  const PinRejected(this.triesLeft);
  final int triesLeft;
}

/// Too many wrong PINs: none is checked for [remaining].
final class PinWait extends PinCheck {
  const PinWait(this.remaining);
  final Duration remaining;
}

/// Wrong PINs allowed before the first wait.
const freePinTries = 5;

/// The wait after [failures] wrong PINs in a row: none for the first
/// five, then 30 seconds, 1 minute, 5 minutes, and 15 minutes from the
/// eighth on. The data is never erased.
Duration waitAfter(int failures) => switch (failures) {
  < freePinTries => Duration.zero,
  freePinTries => const Duration(seconds: 30),
  6 => const Duration(minutes: 1),
  7 => const Duration(minutes: 5),
  _ => const Duration(minutes: 15),
};

/// Time away for Centsy's own system dialogs (file pickers, permission and
/// fingerprint prompts) locks only after this long, whatever the setting.
const ownDialogGrace = Duration(minutes: 10);

final appLockStoreProvider = Provider<AppLockStore>(
  (ref) => const SecureAppLockStore(),
);

final deviceAuthenticatorProvider = Provider<DeviceAuthenticator>(
  (ref) => !kIsWeb && (Platform.isAndroid || Platform.isWindows)
      ? LocalDeviceAuthenticator()
      : const NoDeviceAuthenticator(),
);

/// What the device can confirm the user with (asked once per start).
final deviceAuthSupportProvider = FutureProvider<DeviceAuthSupport>(
  (ref) => ref.watch(deviceAuthenticatorProvider).support(),
);

final windowPrivacyProvider = Provider<WindowPrivacy>(
  (ref) => !kIsWeb && Platform.isAndroid
      ? const ChannelWindowPrivacy()
      : const NoWindowPrivacy(),
);

/// Time since start-up, from a monotonic clock: time away is measured
/// with it, so changing the device's clock cannot skip the auto-lock.
final uptimeProvider = Provider<Duration Function()>((ref) {
  final watch = Stopwatch()..start();
  return () => watch.elapsed;
});

/// PBKDF2 iterations for new PINs (tests use fewer).
final pinIterationsProvider = Provider<int>((ref) => PinHash.defaultIterations);

final appLockProvider = AsyncNotifierProvider<AppLockNotifier, AppLockState>(
  AppLockNotifier.new,
  // No automatic retries: the lock screen offers Try again.
  retry: (_, _) => null,
);

class AppLockNotifier extends AsyncNotifier<AppLockState> {
  AppLockStore get _store => ref.read(appLockStoreProvider);
  DeviceAuthenticator get _auth => ref.read(deviceAuthenticatorProvider);

  /// Uptime when the app went to the background, while it is there.
  Duration? _hiddenAt;
  bool _hiddenForOwnDialog = false;
  int _ownDialogs = 0;

  /// The device confirmed the user after a forgotten PIN; a new PIN may
  /// be set (or the lock turned off) without the old one.
  bool _deviceConfirmed = false;

  @override
  Future<AppLockState> build() async {
    final store = ref.watch(appLockStoreProvider);
    final enabled = await store.read(AppLockKeys.pin) != null;
    if (!enabled) return const AppLockState();
    return AppLockState(
      enabled: true,
      biometrics: await store.read(AppLockKeys.biometrics) == 'true',
      deviceRecovery: await store.read(AppLockKeys.deviceRecovery) == 'true',
      autoLock: AutoLock.parse(await store.read(AppLockKeys.autoLock)),
      // Every start begins locked.
      locked: true,
      failures: int.tryParse(await store.read(AppLockKeys.failures) ?? '') ?? 0,
      waitUntil: int.tryParse(await store.read(AppLockKeys.waitUntil) ?? ''),
    );
  }

  AppLockState get _current => state.requireValue;

  int _now() => ref.read(clockProvider).nowMillis();
  Duration _uptime() => ref.read(uptimeProvider)();

  /// How long before a PIN is checked again. Never more than the wait for
  /// the current failures, so moving the clock back cannot lengthen it.
  Duration remainingWait() {
    final s = state.value;
    final until = s?.waitUntil;
    if (s == null || until == null) return Duration.zero;
    final left = Duration(milliseconds: until - _now());
    if (left <= Duration.zero) return Duration.zero;
    final most = waitAfter(s.failures);
    return left > most ? most : left;
  }

  // Background and foreground (AppLockGate).

  void appHidden() {
    _hiddenAt ??= _uptime();
    _hiddenForOwnDialog = _ownDialogs > 0;
  }

  void appResumed() {
    final at = _hiddenAt;
    _hiddenAt = null;
    final s = state.value;
    if (at == null || s == null || !s.enabled || s.locked) return;
    final away = _uptime() - at;
    final limit = _hiddenForOwnDialog && ownDialogGrace > s.autoLock.after
        ? ownDialogGrace
        : s.autoLock.after;
    if (away >= limit) state = AsyncData(s.copyWith(locked: true));
  }

  /// Runs [dialog], a system dialog of Centsy's own (file picker,
  /// permission or fingerprint prompt) that sends the app to the
  /// background: coming back from it does not lock the app unless it took
  /// longer than [ownDialogGrace].
  Future<T> whileOwnDialog<T>(Future<T> Function() dialog) async {
    _ownDialogs++;
    try {
      return await dialog();
    } finally {
      _ownDialogs--;
    }
  }

  // Unlocking.

  /// Checks [pin] without unlocking (Settings, before changing the lock).
  Future<PinCheck> checkPin(String pin) async {
    final s = _current;
    final wait = remainingWait();
    if (wait > Duration.zero) return PinWait(wait);
    final record = await _store.read(AppLockKeys.pin);
    if (record != null && await PinHash.verify(pin, record)) {
      if (s.failures > 0 || s.waitUntil != null) await _clearFailures();
      state = AsyncData(_current.copyWith(failures: 0, waitUntil: () => null));
      return const PinAccepted();
    }
    final failures = s.failures + 1;
    final delay = waitAfter(failures);
    final until = delay == Duration.zero ? null : _now() + delay.inMilliseconds;
    await _store.write(AppLockKeys.failures, '$failures');
    if (until != null) await _store.write(AppLockKeys.waitUntil, '$until');
    state = AsyncData(
      _current.copyWith(failures: failures, waitUntil: () => until),
    );
    return delay == Duration.zero
        ? PinRejected(freePinTries - failures)
        : PinWait(delay);
  }

  Future<PinCheck> unlockWithPin(String pin) async {
    final result = await checkPin(pin);
    if (result is PinAccepted) _unlock();
    return result;
  }

  /// Fingerprint, face or Windows Hello, when turned on.
  Future<DeviceAuthResult> unlockWithBiometrics() async {
    if (!_current.biometrics) return DeviceAuthResult.unavailable;
    final result = await whileOwnDialog(
      () => _auth.authenticate(reason: 'Unlock Centsy', biometricOnly: true),
    );
    if (result == DeviceAuthResult.success) {
      await _clearFailures();
      _unlock();
    }
    return result;
  }

  /// After a forgotten PIN: the device's own screen lock confirms the
  /// user, who then sets a new PIN ([resetPin]) or turns the lock off
  /// ([turnOffAfterReset]).
  Future<DeviceAuthResult> confirmWithDevice() async {
    if (!_current.deviceRecovery) return DeviceAuthResult.unavailable;
    final result = await whileOwnDialog(
      () => _auth.authenticate(
        reason: 'Confirm it’s you to set a new Centsy PIN',
        biometricOnly: false,
      ),
    );
    _deviceConfirmed = result == DeviceAuthResult.success;
    return result;
  }

  Future<void> resetPin(String pin) async {
    if (!_deviceConfirmed) throw StateError('the device has not confirmed');
    _deviceConfirmed = false;
    await _writePin(pin);
    await _clearFailures();
    state = AsyncData(
      _current.copyWith(locked: false, failures: 0, waitUntil: () => null),
    );
  }

  Future<void> turnOffAfterReset() async {
    if (!_deviceConfirmed) throw StateError('the device has not confirmed');
    _deviceConfirmed = false;
    await turnOff();
  }

  void _unlock() => state = AsyncData(_current.copyWith(locked: false));

  // Settings. The current PIN is checked by the screen first (checkPin).

  /// Turns the lock on with [pin]. Forgotten-PIN recovery through the
  /// device is allowed only if the device has a screen lock now.
  Future<void> turnOn(String pin) async {
    final support = await ref.read(deviceAuthenticatorProvider).support();
    await _writePin(pin);
    await _store.write(AppLockKeys.deviceRecovery, '${support.device}');
    await _clearFailures();
    state = AsyncData(
      _current.copyWith(
        enabled: true,
        biometrics: false,
        deviceRecovery: support.device,
        locked: false,
        failures: 0,
        waitUntil: () => null,
      ),
    );
  }

  Future<void> changePin(String pin) async {
    if (!_current.enabled) throw StateError('the app lock is off');
    await _writePin(pin);
  }

  /// Removes the PIN and every lock setting.
  Future<void> turnOff() async {
    for (final key in AppLockKeys.all) {
      await _store.delete(key);
    }
    state = const AsyncData(AppLockState());
  }

  /// Turning biometrics on asks for them once, so a sensor that does not
  /// work is found now rather than at the lock screen.
  Future<DeviceAuthResult> setBiometrics(bool on) async {
    if (on) {
      final result = await whileOwnDialog(
        () => _auth.authenticate(
          reason: 'Confirm to unlock Centsy this way',
          biometricOnly: true,
        ),
      );
      if (result != DeviceAuthResult.success) return result;
    }
    await _store.write(AppLockKeys.biometrics, '$on');
    state = AsyncData(_current.copyWith(biometrics: on));
    return DeviceAuthResult.success;
  }

  Future<void> setAutoLock(AutoLock autoLock) async {
    await _store.write(AppLockKeys.autoLock, autoLock.name);
    state = AsyncData(_current.copyWith(autoLock: autoLock));
  }

  Future<void> _writePin(String pin) async => _store.write(
    AppLockKeys.pin,
    await PinHash.create(pin, iterations: ref.read(pinIterationsProvider)),
  );

  Future<void> _clearFailures() async {
    await _store.delete(AppLockKeys.failures);
    await _store.delete(AppLockKeys.waitUntil);
  }
}
