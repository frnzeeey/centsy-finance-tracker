@Tags(['golden'])
library;

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

/// Golden images of the prototype screens (the review set), plus glass
/// overlays over real content.
/// Regenerate after intentional visual changes:
///   flutter test --update-goldens test/features/prototype/prototype_golden_test.dart
Future<void> tapAndSettle(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

/// Scrolls Activity's list by [by] px, so rows pass under its header.
Future<void> scrollActivity(WidgetTester tester, double by) async {
  await tester.drag(find.byType(CustomScrollView), Offset(0, -by));
  await tester.pumpAndSettle();
}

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
        // 360 dp: common Android width; Manrope figures are wide (tabular).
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
        // Three zones (a 1440+ px window with the sidebar).
        (
          'dashboard_desktop_wide_light',
          '/',
          const Size(1600, 1100),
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
          '/transactions?selected={t03}',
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
          '/accounts/{bdo-card}',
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
        // Wallets and budgets (R5).
        (
          'accounts_phone_light',
          '/accounts',
          const Size(390, 1000),
          Brightness.light,
          null,
        ),
        (
          'accounts_desktop_light',
          '/accounts',
          const Size(1280, 800),
          Brightness.light,
          null,
        ),
        (
          'card_detail_desktop_light',
          '/accounts/{bdo-card}',
          const Size(1280, 900),
          Brightness.light,
          null,
        ),
        (
          'budgets_desktop_light',
          '/budgets',
          const Size(1280, 800),
          Brightness.light,
          null,
        ),
        // Glass over real content (R2).
        (
          'more_sheet_phone_light',
          '/',
          const Size(390, 844),
          Brightness.light,
          (t) => tapAndSettle(t, 'More'),
        ),
        (
          'more_sheet_phone_dark',
          '/',
          const Size(390, 844),
          Brightness.dark,
          (t) => tapAndSettle(t, 'More'),
        ),
        (
          'add_all_categories_phone_light',
          '/add',
          const Size(390, 844),
          Brightness.light,
          (t) => tapAndSettle(t, 'All categories'),
        ),
        // Activity (redesign v2 D5): dark, the header once the list is
        // under it (phone: tint only, the nav bar blurs; desktop: blurred)
        // and the details sheet.
        (
          'transactions_phone_dark',
          '/transactions',
          const Size(390, 1250),
          Brightness.dark,
          null,
        ),
        (
          'transactions_scrolled_phone_light',
          '/transactions',
          const Size(390, 844),
          Brightness.light,
          (t) => scrollActivity(t, 420),
        ),
        (
          'transactions_scrolled_desktop_dark',
          '/transactions?selected={t03}',
          const Size(1280, 800),
          Brightness.dark,
          (t) => scrollActivity(t, 420),
        ),
        (
          'transaction_sheet_phone_light',
          '/transactions',
          const Size(390, 844),
          Brightness.light,
          (t) => tapAndSettle(t, 'SM Supermarket'),
        ),
        // Last: drawing "Transfer" here shifts later goldens' glyphs.
        (
          'toast_phone_light',
          '/accounts/{bpi}',
          const Size(390, 844),
          Brightness.light,
          // Transfers between accounts are still a prototype notice.
          (t) async {
            await t.tap(find.widgetWithText(OutlinedButton, 'Transfer'));
            await t.pumpAndSettle();
          },
        ),
      ];

  for (final (name, location, size, brightness, action) in cases) {
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      EditableText.debugDeterministicCursor = true;
      addTearDown(() => EditableText.debugDeterministicCursor = false);
      final app = await SeededApp.create();
      addTearDown(app.db.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: appOverrides(app.db, location: app.location(location)),
          child: const CentsyApp(),
        ),
      );
      await tester.pumpAndSettle();
      if (action != null) await action(tester);
      await expectLater(
        find.byType(CentsyApp),
        matchesGoldenFile('goldens/$name.png'),
      );
    });
  }
}
