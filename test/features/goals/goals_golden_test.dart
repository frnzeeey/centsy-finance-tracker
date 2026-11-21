@Tags(['golden'])
library;

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_goals.dart';

/// Golden images of the Goals screens on the sample goals.
/// Regenerate after intentional visual changes:
///   flutter test --update-goldens test/features/goals/goals_golden_test.dart
void main() {
  final cases = <(String, String?, Size, Brightness)>[
    ('goals_phone_light', null, const Size(390, 1100), Brightness.light),
    ('goals_phone360_dark', null, const Size(360, 1150), Brightness.dark),
    ('goals_desktop_light', null, const Size(1280, 800), Brightness.light),
    (
      'goal_detail_phone_light',
      'Emergency fund',
      const Size(390, 1150),
      Brightness.light,
    ),
    (
      'goal_detail_phone_dark',
      'New laptop',
      const Size(390, 1000),
      Brightness.dark,
    ),
  ];

  for (final (name, goal, size, brightness) in cases) {
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final app = await SeededApp.create();
      final ids = await seedSampleGoals(app);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await app.db.close();
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: appOverrides(
            app.db,
            location: goal == null ? '/goals' : '/goals/${ids[goal]}',
          ),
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
