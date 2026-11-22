@Tags(['golden'])
library;

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/features/app_lock/application/pin_hash.dart';
import 'package:centsy_finance_tracker/features/app_lock/data/app_lock_store.dart';
import 'package:centsy_finance_tracker/features/app_lock/data/device_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/fake_app_lock.dart';

/// Golden images of the lock screen (M3.9b), with fingerprint or face on
/// and two digits typed. Regenerate after intentional visual changes:
///   flutter test --update-goldens test/features/app_lock/app_lock_golden_test.dart
void main() {
  final cases = <(String, Size, Brightness)>[
    ('app_lock_phone_light', const Size(390, 844), Brightness.light),
    ('app_lock_phone360_dark', const Size(360, 740), Brightness.dark),
    ('app_lock_desktop_light', const Size(1280, 800), Brightness.light),
  ];

  for (final (name, size, brightness) in cases) {
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final app = await SeededApp.create();
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await app.db.close();
      });
      final store = MemoryAppLockStore({
        AppLockKeys.pin: await PinHash.create('1234', iterations: 1),
        AppLockKeys.biometrics: 'true',
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: appOverrides(
            app.db,
            location: '/',
            lockStore: store,
            deviceAuth: FakeDeviceAuthenticator(
              result: DeviceAuthResult.cancelled,
            ),
          ),
          child: const CentsyApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('2'));
      await tester.tap(find.text('5'));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(CentsyApp),
        matchesGoldenFile('goldens/$name.png'),
      );
    });
  }
}
