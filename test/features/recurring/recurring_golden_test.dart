@Tags(['golden'])
library;

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_recurring.dart';

/// Golden images of the Recurring screens on the sample recurring items.
/// Regenerate after intentional visual changes:
///   flutter test --update-goldens test/features/recurring/recurring_golden_test.dart
void main() {
  // (name, route with {Name} for a template id, size, brightness)
  final cases = <(String, String, Size, Brightness)>[
    (
      'recurring_phone_light',
      '/recurring',
      const Size(390, 1000),
      Brightness.light,
    ),
    (
      'recurring_phone360_dark',
      '/recurring',
      const Size(360, 1050),
      Brightness.dark,
    ),
    (
      'recurring_desktop_light',
      '/recurring',
      const Size(1280, 800),
      Brightness.light,
    ),
    (
      'recurring_detail_phone_light',
      '/recurring/{Rent}',
      const Size(390, 1300),
      Brightness.light,
    ),
    (
      'recurring_detail_phone_dark',
      '/recurring/{PLDT Fibr}',
      const Size(390, 1300),
      Brightness.dark,
    ),
    (
      'recurring_form_phone_light',
      '/recurring/{PLDT Fibr}/edit',
      const Size(390, 1500),
      Brightness.light,
    ),
  ];

  for (final (name, route, size, brightness) in cases) {
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final app = await SeededApp.create();
      final ids = await seedSampleRecurring(app);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await app.db.close();
      });
      final location = route.replaceAllMapped(
        RegExp(r'\{([^}]+)\}'),
        (m) => ids[m[1]]!,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: appOverrides(app.db, location: location),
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
