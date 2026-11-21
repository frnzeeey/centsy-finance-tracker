import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/layout/window_size.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/dashboard/presentation/dashboard_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

const phone = Size(390, 844);
const tablet = Size(800, 1000);
const desktop = Size(1280, 800);

Future<void> pumpApp(WidgetTester tester, Size size) async {
  setSize(tester, size);
  final app = await SeededApp.create();
  addTearDown(app.db.close);
  await tester.pumpWidget(
    ProviderScope(overrides: appOverrides(app.db), child: const CentsyApp()),
  );
  await tester.pumpAndSettle();
}

void setSize(WidgetTester tester, Size size) {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// A section's screen: Dashboard shows the logo, others their title.
Finder page(String title) => title == 'Dashboard'
    ? find.byType(DashboardScreen)
    : find.widgetWithText(AppBar, title);
Finder extendedRail() =>
    find.byWidgetPredicate((w) => w is NavigationRail && w.extended);
Finder compactRail() =>
    find.byWidgetPredicate((w) => w is NavigationRail && !w.extended);

Future<void> ctrl(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

void main() {
  group('WindowSizeClass', () {
    test('breakpoints', () {
      expect(WindowSizeClass.fromWidth(0), WindowSizeClass.compact);
      expect(WindowSizeClass.fromWidth(599.9), WindowSizeClass.compact);
      expect(WindowSizeClass.fromWidth(600), WindowSizeClass.medium);
      expect(WindowSizeClass.fromWidth(1023.9), WindowSizeClass.medium);
      expect(WindowSizeClass.fromWidth(1024), WindowSizeClass.expanded);
      expect(WindowSizeClass.fromWidth(1440), WindowSizeClass.large);
      expect(WindowSizeClass.large.hasSidebar, isTrue);
      expect(WindowSizeClass.medium.hasSidebar, isFalse);
    });
  });

  group('compact (phone)', () {
    testWidgets('bottom bar with Home, Activity, Add, Reports, More', (
      tester,
    ) async {
      await pumpApp(tester, phone);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(page('Dashboard'), findsOneWidget);
      for (final label in ['Home', 'Activity', 'Add', 'Reports', 'More']) {
        expect(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text(label),
          ),
          findsOneWidget,
          reason: label,
        );
      }

      await tester.tap(find.text('Activity'));
      await tester.pumpAndSettle();
      expect(page('Transactions'), findsOneWidget);

      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle();
      expect(page('Analytics'), findsOneWidget);
    });

    testWidgets('the bar floats on glass and pages scroll clear of it', (
      tester,
    ) async {
      await pumpApp(tester, phone);
      final glass = find.descendant(
        of: find.byType(FloatingGlassBar),
        matching: find.byType(GlassSurface),
      );
      expect(
        find.descendant(of: glass, matching: find.byType(NavigationBar)),
        findsOneWidget,
      );
      final barTop = tester.getRect(glass).top;
      expect(barTop, lessThan(phone.height - Heights.navBar + 1));

      // Scroll the dashboard to its end: the last card ends above the bar.
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -10000),
      );
      await tester.pumpAndSettle();
      final lastCard = tester.getRect(
        find.ancestor(
          of: find.text('Recent'),
          matching: find.byType(SectionCard),
        ),
      );
      expect(lastCard.bottom, lessThanOrEqualTo(barTop));
    });

    testWidgets('Add opens the new-transaction screen above the shell', (
      tester,
    ) async {
      await pumpApp(tester, phone);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(page('New transaction'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing, reason: 'full screen');

      await tester.tap(find.byIcon(Symbols.close_rounded));
      await tester.pumpAndSettle();
      expect(page('Dashboard'), findsOneWidget);
    });

    testWidgets('More lists the other sections and navigates', (tester) async {
      await pumpApp(tester, phone);
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      for (final label in [
        'Accounts',
        'Budgets',
        'Savings Goals',
        'Recurring',
        'Settings',
      ]) {
        expect(find.widgetWithText(ListTile, label), findsOneWidget);
      }
      await tester.tap(find.widgetWithText(ListTile, 'Budgets'));
      await tester.pumpAndSettle();
      expect(page('Budgets'), findsOneWidget);
      // The More slot is selected and shows where the user is.
      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(bar.selectedIndex, 4);
      expect(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Budgets'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Android back: section → Dashboard → exit', (tester) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          calls.add(call.method);
          return null;
        },
      );
      await pumpApp(tester, phone);
      await tester.tap(find.text('Activity'));
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(page('Dashboard'), findsOneWidget);
      expect(calls, isNot(contains('SystemNavigator.pop')));

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(calls, contains('SystemNavigator.pop'));
    });

    testWidgets('Android back closes the add screen first', (tester) async {
      await pumpApp(tester, phone);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(page('Dashboard'), findsOneWidget);
    });
  });

  group('medium (rail)', () {
    testWidgets('rail with all eight sections and an add button', (
      tester,
    ) async {
      await pumpApp(tester, tablet);
      expect(compactRail(), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.destinations, hasLength(8));
      expect(find.byType(FloatingActionButton), findsOneWidget);

      await tester.tap(find.text('Savings Goals'));
      await tester.pumpAndSettle();
      expect(page('Savings Goals'), findsOneWidget);
    });
  });

  group('expanded (desktop sidebar)', () {
    testWidgets('extended sidebar with New transaction', (tester) async {
      await pumpApp(tester, desktop);
      expect(extendedRail(), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, 'New transaction'),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'New transaction'));
      await tester.pumpAndSettle();
      expect(page('New transaction'), findsOneWidget);
    });

    testWidgets('keyboard: Ctrl+1…8 switch sections, Ctrl+N adds', (
      tester,
    ) async {
      await pumpApp(tester, desktop);
      await ctrl(tester, LogicalKeyboardKey.digit3);
      expect(page('Accounts'), findsOneWidget);
      await ctrl(tester, LogicalKeyboardKey.digit8);
      expect(page('Settings'), findsOneWidget);
      await ctrl(tester, LogicalKeyboardKey.digit1);
      expect(page('Dashboard'), findsOneWidget);
      await ctrl(tester, LogicalKeyboardKey.keyN);
      expect(page('New transaction'), findsOneWidget);
      // A second Ctrl+N does not stack another add screen.
      await ctrl(tester, LogicalKeyboardKey.keyN);
      await tester.tap(find.byIcon(Symbols.close_rounded));
      await tester.pumpAndSettle();
      expect(page('Dashboard'), findsOneWidget);
      expect(page('New transaction'), findsNothing);
    });
  });

  testWidgets(
    'resizing a running window switches layout and keeps the section',
    (tester) async {
      await pumpApp(tester, desktop);
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text('Budgets'),
        ),
      );
      await tester.pumpAndSettle();
      expect(extendedRail(), findsOneWidget);

      setSize(tester, tablet);
      await tester.pumpAndSettle();
      expect(compactRail(), findsOneWidget);
      expect(page('Budgets'), findsOneWidget);

      setSize(tester, phone);
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(page('Budgets'), findsOneWidget);

      setSize(tester, desktop);
      await tester.pumpAndSettle();
      expect(extendedRail(), findsOneWidget);
      expect(page('Budgets'), findsOneWidget);
    },
  );
}
