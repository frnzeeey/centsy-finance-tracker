import 'dart:async';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/destinations.dart';
import 'package:centsy_finance_tracker/app/router.dart';
import 'package:centsy_finance_tracker/features/app_lock/application/app_lock.dart';
import 'package:centsy_finance_tracker/features/app_lock/application/pin_hash.dart';
import 'package:centsy_finance_tracker/features/app_lock/data/app_lock_store.dart';
import 'package:centsy_finance_tracker/features/app_lock/data/device_auth.dart';
import 'package:flutter/rendering.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/activatable_buttons_guideline.dart';
import '../../support/app_harness.dart';
import '../../support/fake_app_lock.dart';

const phone = Size(390, 900);

/// The lock screen in the running app (M3.9b, ADR-036). The PIN is 1234.
void main() {
  late SeededApp app;
  late ProviderContainer container;
  late MemoryAppLockStore store;
  late FakeDeviceAuthenticator auth;
  late FakeUptime uptime;
  late FixedClock clock;

  Future<void> pump(
    WidgetTester tester, {
    String location = '/',
    bool locked = true,
    bool biometrics = false,
    bool deviceRecovery = true,
    AutoLock autoLock = AutoLock.immediately,
    DeviceAuthResult authResult = DeviceAuthResult.success,
    Object? storageError,
  }) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    app = await SeededApp.create();
    store = MemoryAppLockStore({
      if (locked) ...{
        AppLockKeys.pin: await PinHash.create('1234', iterations: 1),
        AppLockKeys.biometrics: '$biometrics',
        AppLockKeys.deviceRecovery: '$deviceRecovery',
        AppLockKeys.autoLock: autoLock.name,
      },
    })..failWith = storageError;
    auth = FakeDeviceAuthenticator(result: authResult);
    uptime = FakeUptime();
    clock = FixedClock(sampleClock.millis);
    container = ProviderContainer(
      overrides: appOverrides(
        app.db,
        location: location,
        lockStore: store,
        deviceAuth: auth,
        uptime: uptime,
        clock: clock,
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
  }

  Future<void> enter(WidgetTester tester, String pin) async {
    for (final d in pin.split('')) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await tester.tap(find.byIcon(Symbols.arrow_forward_rounded));
    await tester.pumpAndSettle();
  }

  Finder home() => find.text('Net worth');

  Future<void> lifecycle(
    WidgetTester tester,
    List<AppLifecycleState> states,
  ) async {
    for (final s in states) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
  }

  Future<void> background(WidgetTester tester) => lifecycle(tester, const [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
  ]);

  Future<void> foreground(WidgetTester tester) => lifecycle(tester, const [
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]);

  testWidgets('off: the app opens straight away', (tester) async {
    await pump(tester, locked: false);
    expect(home(), findsWidgets);
    expect(find.text('Enter your PIN'), findsNothing);
  });

  testWidgets('on: starts locked, the app hidden but kept; the right PIN '
      'opens it', (tester) async {
    await pump(tester);
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(home(), findsNothing);
    // Kept mounted underneath (its providers pause meanwhile: TickerMode).
    expect(find.text('Home', skipOffstage: false), findsWidgets);
    expect(find.text('Home'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('Centsy is locked')), findsOneWidget);

    await enter(tester, '0000');
    expect(find.text('Wrong PIN. Try again.'), findsOneWidget);
    expect(home(), findsNothing);

    await enter(tester, '1234');
    expect(find.text('Enter your PIN'), findsNothing);
    expect(home(), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a screen reader can unlock: every key activates by its '
      'semantics action alone (M7.5, found with TalkBack)', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    await expectLater(tester, meetsGuideline(activatableButtonsGuideline));
    // TalkBack's double-tap: a tap action on the focused node, no touch.
    void activate(String label) {
      final node = tester.getSemantics(find.bySemanticsLabel(label));
      node.owner!.performAction(node.id, SemanticsAction.tap);
    }

    for (final d in ['1', '2', '3', '5', 'Delete', '4', 'Done']) {
      activate(d);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Enter your PIN'), findsNothing);
    expect(home(), findsWidgets);
    semantics.dispose();
  });

  testWidgets('a keyboard works; app shortcuts do not while locked', (
    tester,
  ) async {
    await pump(tester);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    for (final key in [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.numpad2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit9,
      LogicalKeyboardKey.backspace,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.enter,
    ]) {
      await tester.sendKeyEvent(key);
    }
    await tester.pumpAndSettle();
    expect(home(), findsWidgets);
    expect(
      container.read(routerProvider).state.matchedLocation,
      '/',
      reason: 'Ctrl+N while locked must not open Add transaction',
    );
  });

  testWidgets('after unlocking, focus is back in the app: shortcuts work', (
    tester,
  ) async {
    await pump(tester);
    await enter(tester, '1234');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(
      container.read(routerProvider).state.matchedLocation,
      addTransactionPath,
    );
  });

  testWidgets('too many wrong PINs: a counted-down wait, then the PIN '
      'works', (tester) async {
    await pump(tester);
    for (var i = 0; i < 3; i++) {
      await enter(tester, '0000');
    }
    expect(find.textContaining('2 tries left'), findsOneWidget);
    await enter(tester, '0000');
    expect(find.textContaining('1 try left'), findsOneWidget);
    await enter(tester, '0000');
    expect(
      find.text('Too many wrong PINs. Try again in 30 seconds.'),
      findsOneWidget,
    );
    // The pad is off during the wait.
    await tester.tap(find.text('1'));
    await tester.pump();
    expect(find.bySemanticsLabel('0 digits entered'), findsOneWidget);

    clock.advance(const Duration(seconds: 25));
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.text('Too many wrong PINs. Try again in 5 seconds.'),
      findsOneWidget,
    );
    clock.advance(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Too many'), findsNothing);
    await enter(tester, '1234');
    expect(home(), findsWidgets);
  });

  testWidgets('biometrics: asked for straight away', (tester) async {
    await pump(tester, biometrics: true);
    expect(auth.prompts, [true]);
    expect(home(), findsWidgets);
  });

  testWidgets('biometrics cancelled: the PIN or the button again', (
    tester,
  ) async {
    await pump(
      tester,
      biometrics: true,
      authResult: DeviceAuthResult.cancelled,
    );
    expect(find.text('Enter your PIN'), findsOneWidget);
    auth.result = DeviceAuthResult.success;
    await tester.tap(find.text('Use fingerprint or face'));
    await tester.pumpAndSettle();
    expect(auth.prompts, [true, true]);
    expect(home(), findsWidgets);
  });

  testWidgets('biometrics locked out: says to use the PIN', (tester) async {
    await pump(
      tester,
      biometrics: true,
      authResult: DeviceAuthResult.lockedOut,
    );
    expect(
      find.text('Too many tries with fingerprint or face. Use your PIN.'),
      findsOneWidget,
    );
  });

  testWidgets('locks when the app comes back, and keeps the place in it', (
    tester,
  ) async {
    await pump(tester, location: '/settings');
    await enter(tester, '1234');
    unawaited(container.read(routerProvider).push('/data-check'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Data check'), findsOneWidget);

    await background(tester);
    await foreground(tester);
    expect(find.text('Enter your PIN'), findsOneWidget);

    // Back does not reach the app underneath.
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
      (_) {},
    );
    await tester.pumpAndSettle();

    await enter(tester, '1234');
    expect(find.widgetWithText(AppBar, 'Data check'), findsOneWidget);
  });

  testWidgets('lock when away: a short absence does not lock', (tester) async {
    await pump(tester, autoLock: AutoLock.after5Minutes);
    await enter(tester, '1234');
    await background(tester);
    uptime.advance(const Duration(minutes: 4));
    await foreground(tester);
    expect(home(), findsWidgets);

    await background(tester);
    uptime.advance(const Duration(minutes: 5));
    await foreground(tester);
    expect(find.text('Enter your PIN'), findsOneWidget);
  });

  testWidgets('forgot PIN: the device confirms, then a new PIN', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    expect(auth.prompts, [false]);
    expect(find.text('Choose a PIN'), findsOneWidget);

    await enter(tester, '5555');
    expect(find.text('Enter the same PIN again'), findsOneWidget);
    await enter(tester, '5556');
    expect(find.text("The PINs didn't match. Choose a PIN again."), findsOne);
    await enter(tester, '5555');
    await enter(tester, '5555');
    expect(home(), findsWidgets);
    expect(
      await PinHash.verify('5555', store.values[AppLockKeys.pin]!),
      isTrue,
    );
  });

  testWidgets('forgot PIN: or turn the lock off', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Turn off app lock instead'));
    await tester.pumpAndSettle();
    expect(home(), findsWidgets);
    expect(store.values, isEmpty);
  });

  testWidgets('forgot PIN: the device could not confirm', (tester) async {
    await pump(tester, authResult: DeviceAuthResult.unavailable);
    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    expect(find.textContaining("Your device couldn't confirm"), findsOne);
    expect(find.text('Enter your PIN'), findsOneWidget);
  });

  testWidgets('forgot PIN without device recovery: says what is left', (
    tester,
  ) async {
    await pump(tester, deviceRecovery: false);
    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    expect(auth.prompts, isEmpty);
    expect(find.textContaining('restore a backup'), findsOneWidget);
  });

  testWidgets('unreadable lock settings keep the app covered', (tester) async {
    await pump(tester, storageError: Exception('keystore'));
    expect(find.text("Centsy couldn't check its lock"), findsOneWidget);
    expect(home(), findsNothing);

    store.failWith = null;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your PIN'), findsOneWidget);
  });

  testWidgets('dark and desktop layouts have no overflow', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pump(tester);
    tester.view.physicalSize = const Size(1280, 800);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
