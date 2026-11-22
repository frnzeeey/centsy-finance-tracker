@Tags(['golden'])
library;

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_debts.dart';

/// Golden images of the debt screens on the sample debts.
/// Regenerate after intentional visual changes:
///   flutter test --update-goldens test/features/debts/debts_golden_test.dart
void main() {
  final cases = <(String, String?, Size, Brightness)>[
    (
      'debts_accounts_phone_light',
      null,
      const Size(390, 1500),
      Brightness.light,
    ),
    (
      'debts_accounts_desktop_dark',
      null,
      const Size(1280, 900),
      Brightness.dark,
    ),
    (
      'debt_detail_phone_light',
      'Juan',
      const Size(390, 1400),
      Brightness.light,
    ),
    (
      'debt_detail_phone360_dark',
      'Home Credit',
      const Size(360, 1450),
      Brightness.dark,
    ),
    (
      'debt_detail_desktop_light',
      'Ana',
      const Size(1280, 800),
      Brightness.light,
    ),
  ];

  for (final (name, debt, size, brightness) in cases) {
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final app = await SeededApp.create();
      final ids = await seedSampleDebts(app);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await app.db.close();
      });
      final location = debt == null
          ? '/accounts'
          : '/accounts/${await debtAccountId(app.db, ids[debt]!)}';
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
