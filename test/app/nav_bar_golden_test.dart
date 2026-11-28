@Tags(['golden'])
library;

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/destinations.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

/// The phone's floating bar at 360 dp with every section open (redesign
/// v2 D2): the fifth slot always reads "More" on one line, selected for
/// the sections behind it. Regenerate after intentional changes:
///   flutter test --tags golden --update-goldens test/app/nav_bar_golden_test.dart
void main() {
  for (final (d, brightness) in [
    for (final d in AppDestination.values) (d, Brightness.light),
    (AppDestination.goals, Brightness.dark),
  ]) {
    final name = 'nav_bar_360_${d.name}_${brightness.name}';
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = const Size(360, 800)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final app = await SeededApp.create();
      addTearDown(app.db.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: appOverrides(app.db, location: app.location(d.path)),
          child: const CentsyApp(),
        ),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(FloatingGlassBar),
        matchesGoldenFile('goldens/$name.png'),
      );
    });
  }
}
