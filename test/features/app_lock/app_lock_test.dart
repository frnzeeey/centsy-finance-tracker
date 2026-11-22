import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/features/app_lock/application/app_lock.dart';
import 'package:centsy_finance_tracker/features/app_lock/application/pin_hash.dart';
import 'package:centsy_finance_tracker/features/app_lock/data/app_lock_store.dart';
import 'package:centsy_finance_tracker/features/app_lock/data/device_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_app_lock.dart';

/// The app lock's rules (ADR-036), without screens.
void main() {
  late MemoryAppLockStore store;
  late FakeDeviceAuthenticator auth;
  late FakeUptime uptime;
  late FixedClock clock;
  late ProviderContainer container;

  ProviderContainer make() {
    final c = ProviderContainer(
      overrides: [
        appLockStoreProvider.overrideWithValue(store),
        deviceAuthenticatorProvider.overrideWithValue(auth),
        uptimeProvider.overrideWithValue(uptime.call),
        clockProvider.overrideWithValue(clock),
        pinIterationsProvider.overrideWithValue(1),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() {
    store = MemoryAppLockStore();
    auth = FakeDeviceAuthenticator();
    uptime = FakeUptime();
    clock = FixedClock(1800000000000);
    container = make();
  });

  AppLockNotifier lock() => container.read(appLockProvider.notifier);
  Future<AppLockState> state() => container.read(appLockProvider.future);
  AppLockState now() => container.read(appLockProvider).requireValue;

  /// A new start of the app on the same storage.
  Future<void> restart() async {
    container.dispose();
    container = make();
    await state();
  }

  Future<void> withPin(String pin) async {
    await state();
    await lock().turnOn(pin);
  }

  test('off by default: nothing stored, never locked', () async {
    final s = await state();
    expect(s.enabled, isFalse);
    expect(s.locked, isFalse);
    lock()
      ..appHidden()
      ..appResumed();
    expect(now().locked, isFalse);
  });

  test('turning on stores only a hash; every start begins locked', () async {
    await withPin('482913');
    expect(now().enabled, isTrue);
    expect(now().locked, isFalse);
    expect(now().deviceRecovery, isTrue);
    expect(store.values[AppLockKeys.pin], startsWith('pbkdf2-sha256'));
    expect(store.values.values.join(), isNot(contains('482913')));

    await restart();
    expect(now().locked, isTrue);
    expect(await lock().unlockWithPin('482913'), isA<PinAccepted>());
    expect(now().locked, isFalse);
  });

  test('without a device screen lock, forgotten-PIN recovery is not '
      'offered', () async {
    auth.device = false;
    await withPin('1234');
    expect(now().deviceRecovery, isFalse);
    await restart();
    expect(await lock().confirmWithDevice(), DeviceAuthResult.unavailable);
    expect(auth.prompts, isEmpty);
    expect(() => lock().resetPin('5678'), throwsStateError);
  });

  test('wrong PINs: five tries, then waits that grow and survive a '
      'restart', () async {
    await withPin('1234');
    await restart();
    for (var left = 4; left >= 1; left--) {
      final check = await lock().unlockWithPin('0000');
      expect((check as PinRejected).triesLeft, left);
    }
    final fifth = await lock().unlockWithPin('0000');
    expect((fifth as PinWait).remaining, const Duration(seconds: 30));
    expect(now().locked, isTrue);

    // During the wait even the right PIN is not checked.
    clock.advance(const Duration(seconds: 10));
    final early = await lock().unlockWithPin('1234');
    expect((early as PinWait).remaining, const Duration(seconds: 20));

    await restart();
    expect(lock().remainingWait(), const Duration(seconds: 20));

    clock.advance(const Duration(seconds: 20));
    final sixth = await lock().unlockWithPin('0000');
    expect((sixth as PinWait).remaining, const Duration(minutes: 1));
    clock.advance(const Duration(minutes: 1));
    expect(await lock().unlockWithPin('1234'), isA<PinAccepted>());
    expect(now().failures, 0);
    expect(store.values.containsKey(AppLockKeys.failures), isFalse);
    expect(store.values.containsKey(AppLockKeys.waitUntil), isFalse);
  });

  test('waitAfter grows to 15 minutes and stays there', () {
    expect(waitAfter(4), Duration.zero);
    expect(waitAfter(5), const Duration(seconds: 30));
    expect(waitAfter(6), const Duration(minutes: 1));
    expect(waitAfter(7), const Duration(minutes: 5));
    expect(waitAfter(8), const Duration(minutes: 15));
    expect(waitAfter(50), const Duration(minutes: 15));
  });

  test('moving the clock back cannot make a wait longer', () async {
    await withPin('1234');
    for (var i = 0; i < freePinTries; i++) {
      await lock().unlockWithPin('0000');
    }
    clock.advance(const Duration(days: -1));
    expect(lock().remainingWait(), const Duration(seconds: 30));
  });

  test('auto-lock: after the chosen time away, measured on the monotonic '
      'clock', () async {
    await withPin('1234');
    await lock().setAutoLock(AutoLock.after1Minute);
    expect(store.values[AppLockKeys.autoLock], 'after1Minute');

    lock().appHidden();
    uptime.advance(const Duration(seconds: 59));
    lock().appResumed();
    expect(now().locked, isFalse);

    lock().appHidden();
    // The wall clock jumping back changes nothing.
    clock.advance(const Duration(hours: -2));
    uptime.advance(const Duration(minutes: 1));
    lock().appResumed();
    expect(now().locked, isTrue);
  });

  test('immediately: any time away locks', () async {
    await withPin('1234');
    lock()
      ..appHidden()
      ..appResumed();
    expect(now().locked, isTrue);
  });

  test("Centsy's own dialogs lock only after the grace period", () async {
    await withPin('1234');
    await lock().whileOwnDialog(() async {
      lock().appHidden();
      uptime.advance(const Duration(minutes: 3));
    });
    lock().appResumed();
    expect(now().locked, isFalse);

    await lock().whileOwnDialog(() async {
      lock().appHidden();
      uptime.advance(ownDialogGrace);
    });
    lock().appResumed();
    expect(now().locked, isTrue);
  });

  test('biometrics: confirmed once when turned on, then unlock', () async {
    await withPin('1234');
    auth.result = DeviceAuthResult.cancelled;
    expect(await lock().setBiometrics(true), DeviceAuthResult.cancelled);
    expect(now().biometrics, isFalse);

    auth.result = DeviceAuthResult.success;
    expect(await lock().setBiometrics(true), DeviceAuthResult.success);
    expect(auth.prompts, [true, true]);
    await restart();
    expect(now().biometrics, isTrue);
    expect(await lock().unlockWithBiometrics(), DeviceAuthResult.success);
    expect(now().locked, isFalse);

    expect(await lock().setBiometrics(false), DeviceAuthResult.success);
    expect(store.values[AppLockKeys.biometrics], 'false');
  });

  test('a failed biometric check keeps the app locked', () async {
    await withPin('1234');
    await lock().setBiometrics(true);
    await restart();
    auth.result = DeviceAuthResult.lockedOut;
    expect(await lock().unlockWithBiometrics(), DeviceAuthResult.lockedOut);
    expect(now().locked, isTrue);
  });

  test('forgotten PIN: the device confirms, then a new PIN unlocks', () async {
    await withPin('1234');
    await restart();
    expect(() => lock().resetPin('5678'), throwsStateError);
    expect(await lock().confirmWithDevice(), DeviceAuthResult.success);
    expect(auth.prompts.last, isFalse); // the device's screen lock counts
    await lock().resetPin('5678');
    expect(now().locked, isFalse);
    await restart();
    expect(await lock().unlockWithPin('1234'), isA<PinRejected>());
    expect(await lock().unlockWithPin('5678'), isA<PinAccepted>());
  });

  test('forgotten PIN: or turn the lock off', () async {
    await withPin('1234');
    await restart();
    await lock().confirmWithDevice();
    await lock().turnOffAfterReset();
    expect(now().enabled, isFalse);
    expect(now().locked, isFalse);
  });

  test('change PIN and turn off', () async {
    await withPin('1234');
    await lock().changePin('98765');
    expect(await lock().checkPin('98765'), isA<PinAccepted>());
    await lock().setAutoLock(AutoLock.after5Minutes);
    await lock().turnOff();
    expect(store.values, isEmpty);
    await restart();
    expect(now().enabled, isFalse);
    expect(() => lock().changePin('1111'), throwsStateError);
  });

  test('unreadable storage is an error, not an open app', () async {
    store
      ..values[AppLockKeys.pin] = await PinHash.create('1234', iterations: 1)
      ..failWith = Exception('keystore');
    await restart().catchError((_) {});
    expect(container.read(appLockProvider).hasError, isTrue);
  });
}
