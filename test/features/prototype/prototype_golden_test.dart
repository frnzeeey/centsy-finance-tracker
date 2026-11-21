@Tags(['golden'])
library;

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Golden images of the M1.4 prototype screens (the review set).
/// Regenerate after intentional visual changes:
///   flutter test --update-goldens test/features/prototype/prototype_golden_test.dart
void main() {
  final cases =
      <
        (String, String, Size, Brightness, Future<void> Function(WidgetTester)?)
      >[
        (
          'dashboard_phone_light',
          '/',
          const Size(390, 2050),
          Brightness.light,
          null,
        ),
        // 360 dp: common Android width; Montserrat is wider than Inter.
        (
          'dashboard_phone360_light',
          '/',
          const Size(360, 2150),
          Brightness.light,
          null,
        ),
        (
          'add_phone360_light',
          '/add',
          const Size(360, 1250),
          Brightness.light,
          null,
        ),
        (
          'dashboard_phone_dark',
          '/',
          const Size(390, 2050),
          Brightness.dark,
          null,
        ),
        (
          'dashboard_desktop_light',
          '/',
          const Size(1280, 1180),
          Brightness.light,
          null,
        ),
        (
          'transactions_phone_light',
          '/transactions',
          const Size(390, 1250),
          Brightness.light,
          null,
        ),
        (
          'transactions_desktop_light',
          '/transactions?selected=t03',
          const Size(1280, 900),
          Brightness.light,
          null,
        ),
        (
          'add_phone_light',
          '/add',
          const Size(390, 1150),
          Brightness.light,
          null,
        ),
        (
          'card_detail_phone_light',
          '/accounts/bdo-card',
          const Size(390, 1150),
          Brightness.light,
          null,
        ),
        (
          'budgets_phone_dark',
          '/budgets',
          const Size(390, 1000),
          Brightness.dark,
          null,
        ),
      ];

  for (final (name, location, size, brightness, _) in cases) {
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      EditableText.debugDeterministicCursor = true;
      addTearDown(() => EditableText.debugDeterministicCursor = false);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            routerProvider.overrideWithValue(
              buildRouter(initialLocation: location),
            ),
          ],
          child: const CentsyApp(),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(CentsyApp),
        matchesGoldenFile('goldens/$name.png'),
      );
    });
  }
}
