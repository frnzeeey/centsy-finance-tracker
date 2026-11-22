@Tags(['golden'])
library;

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_cards.dart';

/// Golden images of the credit card page and form on the sample card
/// (statement of Nov 5, ₱5,800 left to pay, due Nov 25).
/// Regenerate after intentional visual changes:
///   flutter test --update-goldens test/features/accounts/cards_golden_test.dart
void main() {
  final cases = <(String, String, Size, Brightness)>[
    ('card_detail_phone_light', '', const Size(390, 1300), Brightness.light),
    ('card_detail_phone360_dark', '', const Size(360, 1350), Brightness.dark),
    ('card_detail_desktop_light', '', const Size(1280, 800), Brightness.light),
    ('card_form_phone_light', '/edit', const Size(390, 1300), Brightness.light),
  ];

  for (final (name, suffix, size, brightness) in cases) {
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final app = await SeededApp.create();
      final card = await seedSampleCard(app);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await app.db.close();
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: appOverrides(app.db, location: '/accounts/$card$suffix'),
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
