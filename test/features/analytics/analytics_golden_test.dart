@Tags(['golden'])
library;

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_history.dart';

typedef _Steps = Future<void> Function(WidgetTester tester);

Future<void> _tap(WidgetTester tester, Finder f) async {
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> _none(WidgetTester tester) async {}

Future<void> _october(WidgetTester tester) =>
    _tap(tester, find.byTooltip('Previous month'));

Future<void> _year(WidgetTester tester) => _tap(tester, find.text('Year'));

Future<void> _custom(WidgetTester tester) => _tap(tester, find.text('Custom'));

/// October 2026 typed into the date range picker: a month by day.
Future<void> _customOctober(WidgetTester tester) async {
  await _custom(tester);
  await _tap(tester, find.byType(OutlinedButton));
  await _tap(tester, find.byTooltip('Switch to input'));
  final fields = find.byType(TextField);
  await tester.enterText(fields.at(0), '10/01/2026');
  await tester.enterText(fields.at(1), '10/31/2026');
  await _tap(tester, find.text('OK').last);
}

/// Golden images of the Analytics screen on the sample data plus five
/// months of history (sample_history.dart): the monthly report, and the
/// Year and Custom views (M4.5b). Regenerate after intentional visual
/// changes:
///   flutter test --update-goldens test/features/analytics/analytics_golden_test.dart
void main() {
  final cases = <(String, Size, Brightness, _Steps)>[
    ('analytics_phone_light', const Size(390, 2050), Brightness.light, _none),
    ('analytics_phone360_dark', const Size(360, 2150), Brightness.dark, _none),
    (
      'analytics_october_phone_light',
      const Size(390, 2050),
      Brightness.light,
      _october,
    ),
    (
      'analytics_desktop_light',
      const Size(1280, 1150),
      Brightness.light,
      _none,
    ),
    (
      'analytics_desktop_dark',
      const Size(1280, 1150),
      Brightness.dark,
      _october,
    ),
    (
      'analytics_year_phone_light',
      const Size(390, 2300),
      Brightness.light,
      _year,
    ),
    (
      'analytics_year_desktop_dark',
      const Size(1280, 1250),
      Brightness.dark,
      _year,
    ),
    (
      'analytics_custom_phone360_dark',
      const Size(360, 2400),
      Brightness.dark,
      _custom,
    ),
    (
      'analytics_custom_days_phone_light',
      const Size(390, 2300),
      Brightness.light,
      _customOctober,
    ),
  ];

  for (final (name, size, brightness, steps) in cases) {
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
      await steps(tester);
      await expectLater(
        find.byType(CentsyApp),
        matchesGoldenFile('goldens/$name.png'),
      );
    });
  }
}
