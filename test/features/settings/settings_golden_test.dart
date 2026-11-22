@Tags(['golden'])
library;

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

/// Golden images of Settings (M3.9a). Regenerate after intentional visual
/// changes:
///   flutter test --update-goldens test/features/settings/settings_golden_test.dart
void main() {
  final cases = <(String, Size, Brightness)>[
    ('settings_phone_light', const Size(390, 1500), Brightness.light),
    ('settings_phone360_dark', const Size(360, 1600), Brightness.dark),
    ('settings_desktop_light', const Size(1280, 1200), Brightness.light),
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
      await tester.pumpWidget(
        ProviderScope(
          overrides: appOverrides(app.db, location: '/settings'),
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
