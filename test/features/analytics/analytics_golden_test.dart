@Tags(['golden'])
library;

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_history.dart';

/// Golden images of the Analytics screen on the sample data plus five
/// months of history (sample_history.dart). Regenerate after intentional
/// visual changes:
///   flutter test --update-goldens test/features/analytics/analytics_golden_test.dart
void main() {
  // (name, size, brightness, months back from the sample month)
  final cases = <(String, Size, Brightness, int)>[
    ('analytics_phone_light', const Size(390, 2000), Brightness.light, 0),
    ('analytics_phone360_dark', const Size(360, 2100), Brightness.dark, 0),
    (
      'analytics_october_phone_light',
      const Size(390, 2000),
      Brightness.light,
      1,
    ),
    ('analytics_desktop_light', const Size(1280, 1100), Brightness.light, 0),
    ('analytics_desktop_dark', const Size(1280, 1100), Brightness.dark, 1),
  ];

  for (final (name, size, brightness, back) in cases) {
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final app = await SeededApp.create();
      await seedSampleHistory(app);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await app.db.close();
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: appOverrides(app.db, location: '/analytics'),
          child: const CentsyApp(),
        ),
      );
      await tester.pumpAndSettle();
      for (var i = 0; i < back; i++) {
        await tester.tap(find.byTooltip('Previous month'));
        await tester.pumpAndSettle();
      }
      await expectLater(
        find.byType(CentsyApp),
        matchesGoldenFile('goldens/$name.png'),
      );
    });
  }
}
