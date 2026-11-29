import 'dart:ui' show ImageFilter;

import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/transactions/presentation/transactions_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_data.dart';

/// Redesign v2 D5: Activity under a glass header with the search, one
/// segmented filter, each day as a list group, and restyled details.
Future<void> pumpActivity(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final app = await SeededApp.create();
  addTearDown(app.db.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: appOverrides(app.db, location: app.location('/transactions')),
      child: const CentsyApp(),
    ),
  );
  await tester.pumpAndSettle();
}

Finder get header => find.byType(GlassHeader);
Finder get search =>
    find.descendant(of: header, matching: find.byType(TextField));

/// The large title (decoration, outside the semantics tree) and the
/// toolbar's collapsed title.
Finder get largeTitle => find.descendant(
  of: find.descendant(of: header, matching: find.byType(ExcludeSemantics)),
  matching: find.text('Activity'),
);
Finder get collapsedTitle => find.descendant(
  of: find.descendant(of: header, matching: find.byType(NavigationToolbar)),
  matching: find.text('Activity'),
);

Finder inHeader(Type t) =>
    find.descendant(of: header, matching: find.byType(t));

/// The header's fill once content is under it (the box with its hairline).
Finder get headerFill => find.descendant(
  of: header,
  matching: find.byWidgetPredicate(
    (w) =>
        w is DecoratedBox &&
        w.decoration is BoxDecoration &&
        (w.decoration as BoxDecoration).border is Border,
  ),
);

Future<void> scrollList(WidgetTester tester, double by) async {
  await tester.drag(find.byType(CustomScrollView), Offset(0, -by));
  await tester.pumpAndSettle();
}

void main() {
  group('glass header', () {
    Color? fillColor(WidgetTester tester) =>
        (tester.widget<DecoratedBox>(headerFill).decoration as BoxDecoration)
            .color;

    testWidgets('wide windows: clear at the top; blurred glass once the '
        'list scrolls under it', (tester) async {
      await pumpActivity(tester, size: const Size(1280, 800));
      expect(find.byType(AppBar), findsOneWidget, reason: 'the header only');
      expect(headerFill, findsNothing, reason: 'nothing is under it yet');
      expect(inHeader(BackdropFilter), findsNothing);

      await scrollList(tester, 600);
      expect(fillColor(tester), tester.element(header).centsy.glassFill);
      final blur = tester.widget<BackdropFilter>(inHeader(BackdropFilter));
      expect(
        blur.filter,
        ImageFilter.blur(sigmaX: Glass.blurSigma, sigmaY: Glass.blurSigma),
      );
    });

    testWidgets('phones: opaque canvas, no blur (the nav bar is the one '
        'blur; tint alone would ghost rows behind the title)', (tester) async {
      await pumpActivity(tester);
      await scrollList(tester, 600);
      expect(fillColor(tester), tester.element(header).centsy.background);
      expect(inHeader(BackdropFilter), findsNothing);
      expect(
        find.descendant(
          of: find.byType(FloatingGlassBar),
          matching: find.byType(BackdropFilter),
        ),
        findsOneWidget,
      );
      expect(find.byType(BackdropFilter), findsOneWidget, reason: 'one blur');
    });

    testWidgets('reduce transparency: opaque, no blur', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(highContrast: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await pumpActivity(tester, size: const Size(1280, 800));
      await scrollList(tester, 600);
      final fill = tester.widget<DecoratedBox>(headerFill);
      expect(
        (fill.decoration as BoxDecoration).color,
        tester.element(header).centsy.background,
      );
      expect(inHeader(BackdropFilter), findsNothing);
    });

    testWidgets('the large title collapses; the search stays pinned', (
      tester,
    ) async {
      await pumpActivity(tester);
      expect(largeTitle, findsOneWidget);
      expect(collapsedTitle, findsOneWidget);
      double opacityOf(Finder f) => tester
          .widget<Opacity>(
            find.ancestor(of: f, matching: find.byType(Opacity)).first,
          )
          .opacity;
      expect(opacityOf(collapsedTitle), 0, reason: 'collapsed title hidden');
      expect(opacityOf(largeTitle), 1, reason: 'large title shown');
      final searchTop = tester.getRect(search).top;

      await scrollList(tester, 900);
      expect(opacityOf(collapsedTitle), 1);
      expect(opacityOf(largeTitle), 0);
      expect(search, findsOneWidget);
      expect(tester.getRect(search).top, lessThan(searchTop));
      expect(
        tester.getRect(search).top,
        greaterThanOrEqualTo(kToolbarHeight),
        reason: 'pinned under the toolbar, still in reach',
      );
      await tester.enterText(search, 'grab');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionTile), findsOneWidget);
    });

    testWidgets('the page is named once to screen readers', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpActivity(tester);
      expect(largeTitle, findsOneWidget, reason: 'excluded: decoration');
      expect(
        tester.getSemantics(collapsedTitle),
        isSemantics(label: 'Activity', isHeader: true),
        reason: 'heard even while drawn transparent',
      );
      semantics.dispose();
    });

    testWidgets('search has a clear button once something is typed', (
      tester,
    ) async {
      await pumpActivity(tester);
      expect(find.byTooltip('Clear search'), findsNothing);
      await tester.enterText(search, 'zzz');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('Nothing found'), findsOneWidget);

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(search).controller!.text, isEmpty);
      expect(find.text('Nothing found'), findsNothing);
      expect(find.byTooltip('Clear search'), findsNothing);
    });
  });

  group('filters', () {
    Finder segmented() => find.byType(CentsySegmented<TxFilter>);

    testWidgets('one segmented control; no chips', (tester) async {
      await pumpActivity(tester);
      expect(segmented(), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      final control = tester.widget<CentsySegmented<TxFilter>>(segmented());
      expect(control.dense, isTrue);
      expect(control.segments.map((s) => s.value), TxFilter.values);
      expect(control.selected, {TxFilter.all});
      // Stretched across the phone, inside the page's side padding.
      expect(tester.getSize(segmented()).width, 390 - 2 * Space.lg);
    });

    for (final (width, scale) in [(360.0, 1.0), (360.0, 2.0), (390.0, 1.3)]) {
      testWidgets('${width.toInt()} px at ${(scale * 100).toInt()} % text: '
          'no overflow; every segment reachable', (tester) async {
        await pumpActivity(tester, size: Size(width, 844), textScale: scale);
        expect(tester.takeException(), isNull);
        for (final label in ['All', 'Expenses', 'Income', 'Transfers']) {
          final f = find.descendant(
            of: segmented(),
            matching: find.text(label),
          );
          await tester.ensureVisible(f);
          await tester.pumpAndSettle();
          final r = tester.getRect(f);
          expect(r.left, greaterThanOrEqualTo(0), reason: label);
          expect(r.right, lessThanOrEqualTo(width), reason: label);
        }
        await tester.tap(
          find.descendant(of: segmented(), matching: find.text('Transfers')),
        );
        await tester.pumpAndSettle();
        expect(tester.widget<CentsySegmented<TxFilter>>(segmented()).selected, {
          TxFilter.transfers,
        });
      });
    }
  });

  group('days as list groups', () {
    testWidgets('one group per day, under its date and what was spent', (
      tester,
    ) async {
      await pumpActivity(tester, size: const Size(390, 4000));
      final days = {for (final t in SampleData.transactions) t.date};
      final groups = find.byType(ListGroup);
      expect(groups.evaluate().length, greaterThanOrEqualTo(days.length));
      final today = find.ancestor(
        of: find.text('Today'),
        matching: find.byType(ListGroup),
      );
      expect(today, findsOneWidget);
      // Every row of the day is inside that day's group.
      final todays = SampleData.transactions.where(
        (t) => t.date == sampleToday,
      );
      expect(
        find.descendant(of: today, matching: find.byType(TransactionTile)),
        findsNWidgets(todays.length),
      );
      expect(
        tester.widget<ListGroup>(today).dividerIndent,
        ListGroup.iconRowIndent,
      );
    });

    testWidgets('wide: table rows in the groups, columns over them', (
      tester,
    ) async {
      await pumpActivity(tester, size: const Size(1280, 900));
      expect(find.byType(TransactionTile), findsNothing);
      final payee = tester.getRect(find.text('Payee'));
      final first = tester.getRect(find.text('Meralco'));
      expect(payee.left, first.left, reason: 'heading over its column');
    });
  });

  group('details', () {
    testWidgets('facts are read as one: label and value', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpActivity(tester);
      await reveal(tester, find.text('BPI → GCash'));
      await tester.tap(find.text('BPI → GCash'));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'^Type\nTransfer \(not spending\)$')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp(r'^Date\n')), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Account\n')), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('the amount is the sheet\x27s large figure; the sheet scrolls '
        'on a short phone', (tester) async {
      await pumpActivity(tester, size: const Size(360, 640), textScale: 2);
      await tester.scrollUntilVisible(
        find.text('Meralco'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await reveal(tester, find.text('Meralco'));
      await tester.tap(find.text('Meralco'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final money = find.descendant(
        of: find.byType(TransactionDetails),
        matching: find.byType(MoneyText),
      );
      expect(tester.widget<MoneyText>(money.first).size, MoneySize.display);
      expect(
        find.ancestor(
          of: find.byType(TransactionDetails),
          matching: find.byType(SingleChildScrollView),
        ),
        findsWidgets,
      );
      await tester.scrollUntilVisible(
        find.text('Delete'),
        200,
        scrollable: find
            .ancestor(
              of: find.byType(TransactionDetails),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Delete'), findsOneWidget);
    });
  });

  // D10, from the D5 note about focus and the pinned header. GlassHeader
  // is a pinned SliverAppBar, which reports its height as a scroll
  // obstruction, so a focused row is revealed below it. But a row half
  // under the header sits in the search field's reading-order band, so
  // Shift+Tab from the top visible row jumped to the search and the rows
  // above could not be reached. The rows are now one traversal group.
  testWidgets('Shift+Tab walks up the whole list, each row revealed below '
      'the pinned header (D10)', (tester) async {
    // The shortest desktop window Windows allows (560 px with its frame).
    await pumpActivity(tester, size: const Size(1280, 530));
    final position = tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(CustomScrollView),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    final rows = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == '_TableRow',
    );
    Focus.of(
      tester.element(
        find.descendant(of: rows.last, matching: find.byType(Text)).first,
      ),
    ).requestFocus();
    await tester.pumpAndSettle();

    final headerBottom = tester
        .getBottomLeft(
          find.descendant(of: header, matching: find.byType(AppBar)),
        )
        .dy;
    for (var i = 0; i < 10; i++) {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      await tester.pumpAndSettle();
      final focus = FocusManager.instance.primaryFocus!;
      final focused = find.byElementPredicate(
        (e) => identical(e, focus.context),
      );
      expect(
        find.ancestor(of: focused, matching: rows),
        findsOneWidget,
        reason: 'step $i: focus is still on a row, not in the header',
      );
      expect(
        focus.rect.top,
        greaterThanOrEqualTo(headerBottom - 0.5),
        reason: 'step $i: the focused row is not under the header',
      );
    }
  });
}
