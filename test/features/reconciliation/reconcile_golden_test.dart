@Tags(['golden'])
library;

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

/// Golden images of the reconcile screen on the sample Cash account: the
/// statement form, and a reconciliation in progress with one of two
/// transactions ticked.
/// Regenerate after intentional visual changes:
///   flutter test --update-goldens test/features/reconciliation/reconcile_golden_test.dart
void main() {
  final cases = <(String, Size, Brightness, bool)>[
    (
      'reconcile_start_phone_light',
      const Size(390, 900),
      Brightness.light,
      false,
    ),
    (
      'reconcile_progress_phone_dark',
      const Size(390, 1100),
      Brightness.dark,
      true,
    ),
    (
      'reconcile_progress_desktop_light',
      const Size(1280, 800),
      Brightness.light,
      true,
    ),
  ];

  for (final (name, size, brightness, started) in cases) {
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      EditableText.debugDeterministicCursor = true;
      addTearDown(() => EditableText.debugDeterministicCursor = false);
      final app = await SeededApp.create();
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await app.db.close();
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: appOverrides(
            app.db,
            location: app.location('/accounts/{cash}/reconcile'),
          ),
          child: const CentsyApp(),
        ),
      );
      await tester.pumpAndSettle();
      if (started) {
        await tester.enterText(
          find.widgetWithText(TextField, 'Closing balance on the statement'),
          '2350',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Start'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mercury Drug'));
        await tester.pumpAndSettle();
      }
      await expectLater(
        find.byType(CentsyApp),
        matchesGoldenFile('goldens/$name.png'),
      );
    });
  }
}
