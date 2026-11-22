import 'dart:io';

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/features/app_lock/application/app_lock.dart';
import 'package:centsy_finance_tracker/features/app_lock/application/pin_hash.dart';
import 'package:centsy_finance_tracker/features/app_lock/data/app_lock_store.dart';
import 'package:centsy_finance_tracker/features/app_lock/data/device_auth.dart';
import 'package:centsy_finance_tracker/features/backup/data/data_file_dialogs.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/fake_app_lock.dart';

const phone = Size(390, 1800);

/// Settings → Privacy (M3.9b): the app lock and hiding Centsy in recent
/// apps.
void main() {
  late SeededApp app;
  late ProviderContainer container;
  late MemoryAppLockStore store;
  late FakeDeviceAuthenticator auth;
  late FakeWindowPrivacy window;

  Future<void> enter(WidgetTester tester, String pin) async {
    for (final d in pin.split('')) {
      await tester.tap(find.text(d).last);
      await tester.pump();
    }
    await tester.tap(find.byIcon(Symbols.arrow_forward_rounded));
    await tester.pumpAndSettle();
  }

  Future<void> pump(
    WidgetTester tester, {
    String? pin,
    bool biometrics = true,
    bool windowSupported = true,
    Map<String, String> saved = const {},
  }) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    app = await SeededApp.create();
    for (final MapEntry(:key, :value) in saved.entries) {
      await SettingsRepository(app.db, clock: sampleClock).write(key, value);
    }
    store = MemoryAppLockStore({
      if (pin != null) ...{
        AppLockKeys.pin: await PinHash.create(pin, iterations: 1),
        AppLockKeys.deviceRecovery: 'true',
      },
    });
    auth = FakeDeviceAuthenticator(biometrics: biometrics);
    window = FakeWindowPrivacy(supported: windowSupported);
    container = ProviderContainer(
      overrides: appOverrides(
        app.db,
        location: '/settings',
        lockStore: store,
        deviceAuth: auth,
        windowPrivacy: window,
      ),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await app.db.close();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CentsyApp()),
    );
    await tester.pumpAndSettle();
    if (pin != null) await enter(tester, pin); // the lock screen first
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  AppLockState lock() => container.read(appLockProvider).requireValue;

  testWidgets('turn on: a PIN typed twice; then its options appear', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Ask for a PIN when Centsy opens.'), findsOneWidget);
    await tap(tester, find.text('App lock'));
    expect(find.widgetWithText(AppBar, 'Turn on app lock'), findsOneWidget);
    expect(find.text('Choose a PIN'), findsOneWidget);
    expect(find.text('4 to 8 digits'), findsOneWidget);

    // Fewer than 4 digits cannot be submitted.
    for (final d in ['1', '2', '3']) {
      await tester.tap(find.text(d));
    }
    await tester.tap(find.byIcon(Symbols.arrow_forward_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Choose a PIN'), findsOneWidget);
    await tester.tap(find.byIcon(Symbols.backspace_rounded));
    await tester.tap(find.byIcon(Symbols.backspace_rounded));
    await tester.tap(find.byIcon(Symbols.backspace_rounded));
    await tester.pump();

    await enter(tester, '246810');
    await enter(tester, '246811');
    expect(
      find.text("The PINs didn't match. Choose a PIN again."),
      findsOneWidget,
    );
    await enter(tester, '246810');
    await enter(tester, '246810');

    expect(find.text('App lock is on'), findsOneWidget);
    expect(lock().enabled, isTrue);
    expect(lock().locked, isFalse);
    expect(
      await PinHash.verify('246810', store.values[AppLockKeys.pin]!),
      isTrue,
    );
    expect(
      find.text('Centsy asks for your PIN when you open it.'),
      findsOneWidget,
    );
    expect(find.text('Unlock with fingerprint or face'), findsOneWidget);
    expect(find.text('Lock when away'), findsOneWidget);
    expect(find.text('Immediately'), findsOneWidget);
    expect(find.text('Change PIN'), findsOneWidget);
  });

  testWidgets('backing out of the PIN screen leaves the lock off', (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, find.text('App lock'));
    await tap(tester, find.byType(CloseButton));
    expect(lock().enabled, isFalse);
    expect(store.values, isEmpty);
  });

  testWidgets('turn off needs the current PIN', (tester) async {
    await pump(tester, pin: '1234');
    await tap(tester, find.text('App lock'));
    expect(find.text('Enter your current PIN'), findsOneWidget);
    await enter(tester, '9999');
    expect(find.text('Wrong PIN. Try again.'), findsOneWidget);
    expect(lock().enabled, isTrue);
    await enter(tester, '1234');
    expect(find.text('App lock is off'), findsOneWidget);
    expect(lock().enabled, isFalse);
    expect(store.values, isEmpty);
    expect(find.text('Change PIN'), findsNothing);
  });

  testWidgets('change PIN: current, then the new one twice', (tester) async {
    await pump(tester, pin: '1234');
    await tap(tester, find.text('Change PIN'));
    expect(find.text('Enter your current PIN'), findsOneWidget);
    await enter(tester, '1234');
    expect(find.text('Choose a new PIN'), findsOneWidget);
    await enter(tester, '8642');
    await enter(tester, '8642');
    expect(find.text('PIN changed'), findsOneWidget);
    expect(
      await PinHash.verify('8642', store.values[AppLockKeys.pin]!),
      isTrue,
    );
  });

  testWidgets('wrong current PINs count towards the wait', (tester) async {
    await pump(tester, pin: '1234');
    await tap(tester, find.text('Change PIN'));
    for (var i = 0; i < freePinTries; i++) {
      await enter(tester, '0000');
    }
    expect(find.textContaining('Too many wrong PINs'), findsOneWidget);
    // Leave before the wait ends: the screen's countdown stops with it.
    await tap(tester, find.byType(CloseButton));
  });

  testWidgets('biometrics: confirmed once, then saved', (tester) async {
    await pump(tester, pin: '1234');
    await tap(tester, find.text('Unlock with fingerprint or face'));
    expect(auth.prompts, [true]);
    expect(lock().biometrics, isTrue);
    expect(store.values[AppLockKeys.biometrics], 'true');

    await tap(tester, find.text('Unlock with fingerprint or face'));
    expect(lock().biometrics, isFalse);
  });

  testWidgets('biometrics that fail to confirm stay off and say so', (
    tester,
  ) async {
    await pump(tester, pin: '1234');
    auth.result = DeviceAuthResult.unavailable;
    await tap(tester, find.text('Unlock with fingerprint or face'));
    expect(lock().biometrics, isFalse);
    expect(
      find.textContaining("Couldn't confirm your fingerprint or face"),
      findsOneWidget,
    );
  });

  testWidgets('no biometrics row on a device without them', (tester) async {
    await pump(tester, pin: '1234', biometrics: false);
    expect(find.textContaining('Unlock with'), findsNothing);
    expect(find.text('Change PIN'), findsOneWidget);
  });

  testWidgets('lock when away: chosen from a list and saved', (tester) async {
    await pump(tester, pin: '1234');
    await tap(tester, find.text('Lock when away'));
    await tap(tester, find.text('After 5 minutes'));
    expect(lock().autoLock, AutoLock.after5Minutes);
    expect(store.values[AppLockKeys.autoLock], 'after5Minutes');
    expect(find.text('After 5 minutes'), findsOneWidget);
  });

  testWidgets('hide in recent apps: applied at once and from the start', (
    tester,
  ) async {
    await pump(tester);
    expect(window.calls, [false]);
    await tap(tester, find.text('Hide in recent apps'));
    expect(window.hidden, isTrue);
    expect(
      await SettingsRepository(
        app.db,
        clock: sampleClock,
      ).read(SettingKeys.hideInRecents),
      'true',
    );
  });

  testWidgets('a saved hide in recent apps applies on start', (tester) async {
    await pump(tester, saved: {SettingKeys.hideInRecents: 'true'});
    expect(window.hidden, isTrue);
  });

  testWidgets('no hide in recent apps row where the system cannot', (
    tester,
  ) async {
    await pump(tester, windowSupported: false);
    expect(find.text('Hide in recent apps'), findsNothing);
  });

  test('file dialogs do not count as leaving the app', () async {
    var guarded = 0;
    Future<T> guard<T>(Future<T> Function() dialog) {
      guarded++;
      return dialog();
    }

    final dialogs = GuardedDataFileDialogs(_NoDialogs(), guard);
    await dialogs.save(
      fileName: 'a',
      bytes: Uint8List(0),
      mimeType: 'text/csv',
      dialogTitle: 'Save',
    );
    expect(guarded, 1);
  });
}

class _NoDialogs implements DataFileDialogs {
  @override
  Future<bool> save({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required String dialogTitle,
  }) async => false;

  @override
  Future<File?> pickBackup({
    required Directory into,
    required String dialogTitle,
  }) async => null;
}
