@Tags(['golden'])
library;

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/features/exchange_rates/data/exchange_rate_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

/// Golden images of Settings (M3.9a; list groups since redesign v2 D9)
/// and the pages it opens. Regenerate after intentional visual changes:
///   flutter test --update-goldens test/features/settings/settings_golden_test.dart
void main() {
  final cases = <(String, String, Size, Brightness)>[
    ('settings_phone_light', '/settings', const Size(390, 1500), .light),
    ('settings_phone360_dark', '/settings', const Size(360, 1600), .dark),
    ('settings_desktop_light', '/settings', const Size(1280, 1200), .light),
    ('your_data_phone_light', '/settings/data', const Size(390, 1400), .light),
    ('rates_phone360_dark', '/settings/rates', const Size(360, 800), .dark),
  ];

  for (final (name, location, size, brightness) in cases) {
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
      if (location == '/settings/rates') {
        // Two rates for one pair: a group with a divider.
        final rates = ExchangeRateRepository(
          app.db,
          clock: sampleClock,
          ids: UuidV7Generator(clock: sampleClock),
        );
        for (final (rate, day) in [('57', 1), ('58.25', 21)]) {
          await rates.save(
            app.profileId,
            ExchangeRate.parse(Currencies.usd, Currencies.php, rate),
            asOf: CalendarDate(2026, 11, day),
            today: sampleToday,
          );
        }
      }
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
