import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_history.dart';

/// The Year and Custom views of Analytics (M4.5b). The harness's today is
/// Nov 21, 2026; the sample history runs June–November 2026.
void main() {
  Future<(SeededApp, ProviderContainer)> pump(
    WidgetTester tester, {
    bool enforce = false,
    Future<void> Function(SeededApp)? seed,
    double width = 390,
  }) async {
    tester.view
      ..physicalSize = Size(width, 3200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = await SeededApp.create();
    await seedSampleHistory(app);
    if (seed != null) await seed(app);
    final container = ProviderContainer(
      overrides: [
        ...appOverrides(app.db, location: '/analytics'),
        if (enforce)
          entitlementServiceProvider.overrideWithValue(
            const EntitlementService(enforcesLimits: true),
          ),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await app.db.close();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CentsyApp()),
    );
    await tester.pumpAndSettle();
    return (app, container);
  }

  Future<void> choose(WidgetTester tester, String range) async {
    await tester.tap(find.text(range).first);
    await tester.pumpAndSettle();
  }

  testWidgets('Year: the year so far, marked Pro, against last year', (
    tester,
  ) async {
    await pump(tester);
    await choose(tester, 'Year');
    expect(find.text('2026'), findsWidgets);
    expect(find.text('PRO'), findsOneWidget);
    expect(
      find.text('Open to everyone until Pro is available'),
      findsOneWidget,
    );
    expect(find.text('+₱221,000.00'), findsOneWidget);
    expect(find.text('−₱100,304.75'), findsOneWidget);
    expect(find.text('You kept 55% of what came in'), findsOneWidget);
    expect(find.text('Average spending ₱308.63 a day so far'), findsOneWidget);
    // Nothing in 2025: said once, not as differences from zero.
    expect(
      find.text('Nothing recorded in Jan 1 – Nov 21, 2025 to compare with'),
      findsOneWidget,
    );
    expect(find.text('By month'), findsOneWidget);
    expect(
      find.text('40% of spending · none this time last year'),
      findsOneWidget,
    );
  });

  testWidgets('Year: like for like with last year when it has data', (
    tester,
  ) async {
    await pump(
      tester,
      seed: (app) async {
        final clock = FixedClock(1763800000000);
        final ledger = LedgerService(
          LedgerRepository(
            app.db,
            clock: clock,
            ids: UuidV7Generator(clock: clock),
          ),
        );
        final food = (await app.db.select(app.db.categoryTable).get())
            .firstWhere((c) => c.name == 'Food')
            .id;
        Future<void> spend(CalendarDate on, int pesos) => ledger.record(
          app.profileId,
          ExpenseDraft(
            accountId: app.accountIds['cash']!,
            lines: [CategoryLine(food, Money(pesos * 100, Currencies.php))],
            occurredOn: on,
          ),
        );
        await spend(CalendarDate(2025, 3, 2), 50000);
        // After Nov 21, 2025: outside the like-for-like days.
        await spend(CalendarDate(2025, 12, 5), 9000);
      },
    );
    await choose(tester, 'Year');
    expect(
      find.text(
        'Spending so far: ₱50,304.75 more than Jan 1 – Nov 21, 2025 (+101%)',
      ),
      findsOneWidget,
    );
    expect(
      find.text('25% of spending · ₱24,924.25 less than this time last year'),
      findsOneWidget,
    );

    // 2025 is over: whole year against whole year, no "so far".
    await tester.tap(find.byTooltip('Previous year'));
    await tester.pumpAndSettle();
    // Spent, and the cash flow (no income in 2025).
    expect(find.text('−₱59,000.00'), findsNWidgets(2));
    expect(find.text('Spent more than came in'), findsOneWidget);
    expect(
      find.text('Nothing recorded in 2024 to compare with'),
      findsOneWidget,
    );
    expect(find.text('100% of spending · none last year'), findsOneWidget);
  });

  testWidgets('Year: the chart reads each month and opens it', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    await choose(tester, 'Year');
    final october = find.bySemanticsLabel(RegExp(r'^October 2026: '));
    expect(october, findsOneWidget);
    expect(tester.getSemantics(october).label, contains('last year'));
    // Money in instead of spending.
    await tester.tap(find.text('Money in').last);
    await tester.pumpAndSettle();
    expect(
      tester
          .getSemantics(find.bySemanticsLabel(RegExp(r'^October 2026: ')))
          .label,
      startsWith('October 2026: 36,500.00'),
    );
    await tester.tap(find.bySemanticsLabel(RegExp(r'^October 2026: ')));
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsOneWidget); // the monthly report
    expect(find.text('Last 6 months'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets("Year: a year that hasn't started and an empty one", (
    tester,
  ) async {
    await pump(tester);
    await choose(tester, 'Year');
    await tester.tap(find.byTooltip('Next year'));
    await tester.pumpAndSettle();
    expect(
      find.text("2027 hasn't started. Transactions dated in it show here."),
      findsOneWidget,
    );
    expect(find.text('Nothing planned yet.'), findsOneWidget);
    expect(find.text('Nothing expected yet.'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous year'));
    await tester.tap(find.byTooltip('Previous year'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing recorded in 2025.'), findsOneWidget);
    expect(find.text('Nothing spent.'), findsOneWidget);
    expect(find.text('Nothing came in.'), findsOneWidget);
  });

  testWidgets('Custom: three months against last year and the months before', (
    tester,
  ) async {
    await pump(tester);
    await choose(tester, 'Custom');
    expect(find.text('Sep 1 – Nov 30, 2026'), findsWidgets);
    expect(
      find.text('Nothing recorded in Sep 1 – Nov 21, 2025 to compare with'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Spending so far: ₱6,595.25 less than Jun 1 – Aug 21, 2026 (−12%)',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Income so far: the same as Jun 1 – Aug 21, 2026'),
      findsOneWidget,
    );
  });

  testWidgets('Custom: picking dates; a month goes by day', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    await choose(tester, 'Custom');
    await tester.tap(
      find.widgetWithText(OutlinedButton, 'Sep 1 – Nov 30, 2026'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Report dates'), findsOneWidget);
    // Type the dates rather than tapping the calendar.
    await tester.tap(find.byTooltip('Switch to input'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '10/01/2026');
    await tester.enterText(fields.at(1), '10/31/2026');
    await tester.tap(find.text('OK').last);
    await tester.pumpAndSettle();
    expect(find.text('October 2026'), findsWidgets);
    expect(find.text('By day'), findsOneWidget);
    // A whole month before: September, not "the days before".
    expect(
      find.text('Spending: ₱3,060.00 less than September 2026 (−14%)'),
      findsOneWidget,
    );
    // Days aren't opened from the chart, but each is read.
    final day = find.bySemanticsLabel(RegExp(r'^Oct 15, 2026: '));
    expect(day, findsOneWidget);
    expect(
      tester
          .getSemantics(day)
          .getSemanticsData()
          .hasAction(SemanticsAction.tap),
      isFalse,
    );
    semantics.dispose();
  });

  testWidgets('Custom: cancelling the picker keeps the dates', (tester) async {
    await pump(tester);
    await choose(tester, 'Custom');
    await tester.tap(
      find.widgetWithText(OutlinedButton, 'Sep 1 – Nov 30, 2026'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(OutlinedButton, 'Sep 1 – Nov 30, 2026'),
      findsOneWidget,
    );
  });

  testWidgets('when the plan does not include them, the monthly report stays', (
    tester,
  ) async {
    await pump(tester, enforce: true);
    await choose(tester, 'Year');
    expect(find.text('Year and custom reports'), findsOneWidget);
    expect(find.byType(HeroStage), findsNothing);
    await choose(tester, 'Custom');
    expect(find.text('Compare whole years and any dates'), findsOneWidget);
    await choose(tester, 'Month');
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.byType(HeroStage), findsOneWidget);
  });

  testWidgets('wide windows put categories beside the summary', (tester) async {
    await pump(tester, width: 1280);
    await choose(tester, 'Year');
    final summary = tester.getTopLeft(find.byType(HeroStage));
    final spending = tester.getTopLeft(
      find.ancestor(
        of: find.text('Where it went'),
        matching: find.byType(ListGroup),
      ),
    );
    expect(spending.dx, greaterThan(summary.dx));
    expect(spending.dy, closeTo(summary.dy, 1));
  });
}
