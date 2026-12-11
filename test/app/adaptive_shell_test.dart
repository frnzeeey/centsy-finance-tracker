import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/destinations.dart';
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

/// The More sheet's summaries for the sample data.
const moreSummaries = [
  ('Accounts', '5 accounts'),
  ('Budgets', '28% used this month'),
  ('Savings Goals', 'No goals yet'),
  ('Recurring', 'Nothing scheduled'),
  ('Settings', 'Security, backup, sync and more'),
];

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
Finder page(String title) =>
    title == 'Dashboard' ? find.byType(DashboardScreen) : titledAppBar(title);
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
      expect(find.byType(GlassDock), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(page('Dashboard'), findsOneWidget);
      for (final label in ['Home', 'Activity', 'Add', 'Reports', 'More']) {
        expect(
          find.descendant(
            of: find.byType(GlassDock),
            matching: find.text(label),
          ),
          findsOneWidget,
          reason: label,
        );
      }

      await tester.tap(find.text('Activity'));
      await tester.pumpAndSettle();
      expect(page('Activity'), findsOneWidget);

      await tester.tap(find.text('Reports'));
      await tester.pumpAndSettle();
      expect(page('Reports'), findsOneWidget);
    });

    testWidgets('with the keyboard up the dock stays down behind it (F3)', (
      tester,
    ) async {
      await pumpApp(tester, phone);
      await tester.tap(find.text('Activity'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).first);
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      addTearDown(tester.view.resetViewInsets);
      await tester.pump(const Duration(milliseconds: 400));
      final keyboardTop = phone.height - 320;
      final dock = tester.getRect(find.byType(GlassDock));
      expect(
        dock.top,
        greaterThanOrEqualTo(keyboardTop),
        reason: 'the dock does not ride up over the page',
      );
      expect(
        tester.getRect(find.byType(TextField).first).bottom,
        lessThan(keyboardTop),
        reason: 'the search field stays in view',
      );
      tester.view.resetViewInsets();
      await tester.pump(const Duration(milliseconds: 400));
      // Keyboard gone: the glass floats above the bottom edge again.
      expect(
        tester
            .getRect(
              find.descendant(
                of: find.byType(GlassDock),
                matching: find.byType(GlassSurface),
              ),
            )
            .bottom,
        phone.height - Space.md,
      );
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
        find.descendant(of: find.byType(GlassDock), matching: glass),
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
          matching: find.byType(ListGroup),
        ),
      );
      expect(lastCard.bottom, lessThanOrEqualTo(barTop));
      // Nor does the raised Add button (F1) cover it.
      final raisedTop = tester
          .getRect(
            find.descendant(
              of: find.byType(GlassDock),
              matching: find.byIcon(Symbols.add_rounded),
            ),
          )
          .top;
      expect(raisedTop, lessThan(barTop));
      expect(lastCard.bottom, lessThanOrEqualTo(barTop - GlassDock.actionRise));
    });

    testWidgets('Add opens the new-transaction screen above the shell', (
      tester,
    ) async {
      await pumpApp(tester, phone);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(page('New transaction'), findsOneWidget);
      expect(find.byType(GlassDock), findsNothing, reason: 'full screen');

      await tester.tap(find.byIcon(Symbols.close_rounded));
      await tester.pumpAndSettle();
      expect(page('Dashboard'), findsOneWidget);

      // The raised round button (F1) opens the same screen.
      await tester.tap(
        find.descendant(
          of: find.byType(GlassDock),
          matching: find.byIcon(Symbols.add_rounded),
        ),
      );
      await tester.pumpAndSettle();
      expect(page('New transaction'), findsOneWidget);
      await tester.tap(find.byIcon(Symbols.close_rounded));
      await tester.pumpAndSettle();
      expect(page('Dashboard'), findsOneWidget);
    });

    testWidgets('More lists the other sections and navigates', (tester) async {
      await pumpApp(tester, phone);
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      // Each place with its live summary (sample data; counts, no amounts).
      for (final (label, summary) in moreSummaries) {
        final tile = find.widgetWithText(ListTile, label);
        expect(tile, findsOneWidget, reason: label);
        expect(
          find.descendant(of: tile, matching: find.text(summary)),
          findsOneWidget,
          reason: label,
        );
      }
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.textContaining('₱'),
        ),
        findsNothing,
        reason: 'no amounts on the glass sheet',
      );
      await tester.tap(find.widgetWithText(ListTile, 'Budgets'));
      await tester.pumpAndSettle();
      expect(page('Budgets'), findsOneWidget);
      // The More slot is selected but keeps its own label and icon (the
      // place's label wrapped and its icon clipped, redesign v2 D2).
      final bar = tester.widget<GlassDock>(find.byType(GlassDock));
      expect(bar.selectedIndex, 4);
      final inBar = find.descendant(
        of: find.byType(GlassDock),
        matching: find.text('More'),
      );
      expect(inBar, findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(GlassDock),
          matching: find.text('Budgets'),
        ),
        findsNothing,
      );

      // Reopened, the sheet marks the open place.
      await tester.tap(inBar);
      await tester.pumpAndSettle();
      final budgets = tester.widget<ListTile>(
        find.widgetWithText(ListTile, 'Budgets'),
      );
      expect(budgets.selected, isTrue);
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Budgets'),
          matching: find.text('Open'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('every place keeps the bar on one line at 360 px', (
      tester,
    ) async {
      await pumpApp(tester, const Size(360, 800));
      for (final d in AppDestination.compactMore) {
        await tester.tap(find.text('More'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ListTile, d.label));
        await tester.pumpAndSettle();
        final heights = {
          for (final label in ['Home', 'Activity', 'Add', 'Reports', 'More'])
            label: tester
                .getSize(
                  find.descendant(
                    of: find.byType(GlassDock),
                    matching: find.text(label),
                  ),
                )
                .height,
        };
        expect(heights.values.toSet(), hasLength(1), reason: d.name);
        expect(tester.takeException(), isNull);
      }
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
      expect(find.byType(GlassDock), findsNothing);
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
      expect(find.byType(GlassDock), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(page('Budgets'), findsOneWidget);

      setSize(tester, desktop);
      await tester.pumpAndSettle();
      expect(extendedRail(), findsOneWidget);
      expect(page('Budgets'), findsOneWidget);
    },
  );

  // D10: the labelled rail needs about 640 px, but Windows lets the window
  // shrink to 560 px (530 inside the frame), and large text needs more.
  // It overflowed by 110 px at 900 x 530 (190 at 150 %, 270 at 200 %).
  for (final (size, scale) in [
    (const Size(900, 530), 1.0),
    (const Size(900, 530), 2.0),
    (const Size(1280, 530), 2.0),
  ]) {
    testWidgets('a short window: the sidebar scrolls instead of overflowing '
        '(${size.width.round()} x ${size.height.round()}, '
        '${(scale * 100).round()} % text)', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpApp(tester, size);
      expect(tester.takeException(), isNull);
      final settings = find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Settings'),
      );
      await tester.ensureVisible(settings);
      await tester.pumpAndSettle();
      await tester.tap(settings);
      await tester.pumpAndSettle();
      expect(page('Settings'), findsOneWidget);
    });
  }

  // M7.5, A4 tablet at 200 % text: scrolled, the rail's items slid under
  // the status bar (its own top padding was inside the scroll view).
  for (final extended in [false, true]) {
    testWidgets('a short window under a status bar: the scrolled '
        '${extended ? 'sidebar' : 'rail'} stays below it', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view
        ..padding = const FakeViewPadding(top: 24)
        ..viewPadding = const FakeViewPadding(top: 24);
      await pumpApp(tester, Size(extended ? 1280 : 853, 533));
      expect(extended ? extendedRail() : compactRail(), findsOneWidget);
      final settings = find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('Settings'),
      );
      await tester.ensureVisible(settings);
      await tester.pumpAndSettle();
      final scroll = find.ancestor(
        of: find.byType(NavigationRail),
        matching: find.byType(SingleChildScrollView),
      );
      expect(tester.getTopLeft(scroll).dy, 24);
      expect(
        tester
            .state<ScrollableState>(
              find.descendant(of: scroll, matching: find.byType(Scrollable)),
            )
            .position
            .pixels,
        greaterThan(0),
        reason: 'the rail scrolled',
      );
    });
  }
}
