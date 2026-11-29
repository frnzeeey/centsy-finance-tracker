import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/analytics/presentation/analytics_view_model.dart';
import 'package:centsy_finance_tracker/features/onboarding/application/onboarding_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_history.dart';

void main() {
  Future<(SeededApp, ProviderContainer)> pump(
    WidgetTester tester, {
    bool history = true,
    Size size = const Size(390, 2600),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = await SeededApp.create();
    if (history) await seedSampleHistory(app);
    final container = ProviderContainer(
      overrides: appOverrides(app.db, location: '/analytics'),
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

  Future<void> previousMonth(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
  }

  testWidgets('the sample month: summary, trend and categories', (
    tester,
  ) async {
    await pump(tester);
    expect(find.widgetWithText(AppBar, 'Reports'), findsOneWidget);
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.widgetWithText(HeroStage, 'Cash flow'), findsOneWidget);
    expect(find.text('Insights'), findsOneWidget);
    expect(find.text('Last 6 months'), findsOneWidget);
    expect(find.text('Where it went'), findsOneWidget);
    expect(find.text('Where it came from'), findsOneWidget);
    expect(find.textContaining('a day so far'), findsOneWidget);
    // Part of a month against a whole one: no percentage, and categories
    // show October's amount rather than a difference.
    expect(
      find.text('Spending so far: ₱10,925.25 less than all of October'),
      findsOneWidget,
    );
    expect(
      find.text('Income so far: the same as all of October'),
      findsOneWidget,
    );
    expect(find.text('37% of spending · Oct: ₱3,300.00'), findsOneWidget);
  });

  testWidgets('October: totals, comparisons and a refund rolled into Food', (
    tester,
  ) async {
    await pump(tester);
    await previousMonth(tester);
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('+₱36,500.00'), findsWidgets);
    expect(find.text('−₱18,240.00'), findsOneWidget);
    expect(find.text('₱18,260.00'), findsOneWidget); // cash flow
    expect(find.text('You kept 50% of what came in'), findsOneWidget);
    expect(
      find.text('Spending: ₱3,060.00 less than September (−14%)'),
      findsOneWidget,
    );
    expect(find.text('Income: the same as September'), findsOneWidget);
    // Average over the whole month (31 days), not "so far".
    expect(find.text('Average spending ₱588.39 a day'), findsOneWidget);
    // Groceries (a child of Food) net of its refund: 4,640 − 250.
    expect(find.text('₱4,390.00'), findsOneWidget);
    expect(find.text('Groceries'), findsNothing);
    expect(find.text('44% of spending · same as Sep'), findsOneWidget); // rent
  });

  testWidgets('tapping a month in the chart opens it', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    final june = find.bySemanticsLabel(RegExp(r'^June 2026: money in'));
    expect(june, findsOneWidget);
    await tester.tap(june);
    await tester.pumpAndSettle();
    expect(find.text('June 2026'), findsOneWidget);
    // May had nothing: no percentage, and categories say "none in May".
    expect(find.text('Income: ₱36,500.00 more than May'), findsOneWidget);
    expect(find.textContaining('none in May'), findsWidgets);
    semantics.dispose();
  });

  testWidgets('a future month that has not started', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    expect(
      find.text("December hasn't started. Transactions dated in it show here."),
      findsOneWidget,
    );
    expect(find.text('Nothing planned yet.'), findsOneWidget);
    expect(find.text('Nothing expected yet.'), findsOneWidget);
  });

  testWidgets('an empty past month', (tester) async {
    await pump(tester, history: false);
    await previousMonth(tester);
    expect(find.text('Nothing recorded in October 2026.'), findsOneWidget);
    expect(find.text('Nothing spent in October.'), findsOneWidget);
    expect(find.text('Nothing came in during October.'), findsOneWidget);
  });

  testWidgets('live: recording a transaction updates the report', (
    tester,
  ) async {
    final (app, container) = await pump(tester);
    await previousMonth(tester);
    final shopping = (await tester.runAsync(
      () => (app.db.select(
        app.db.categoryTable,
      )..where((c) => c.name.equals('Shopping'))).getSingle(),
    ))!.id;
    await tester.runAsync(
      () => container
          .read(ledgerServiceProvider)
          .record(
            app.profileId,
            ExpenseDraft(
              accountId: app.accountIds['cash']!,
              lines: [CategoryLine(shopping, Money(176000, Currencies.php))],
              occurredOn: CalendarDate(2026, 10, 30),
            ),
          ),
    );
    await tester.pumpAndSettle();
    expect(find.text('−₱20,000.00'), findsOneWidget);
    expect(find.text('₱2,410.00'), findsOneWidget); // shopping 650 + 1,760
  });

  testWidgets('v2: the result is the hero, with money in against spent', (
    tester,
  ) async {
    await pump(tester);
    await previousMonth(tester);
    final hero = tester.widget<HeroStage>(find.byType(HeroStage));
    expect(hero.label, 'Cash flow');
    expect(hero.amount, Money(1826000, Currencies.php));
    expect(hero.role, MoneyRole.balance);
    expect(hero.caption, 'Money in minus spending');
    final split = tester.widget<SplitSummary>(find.byType(SplitSummary));
    expect(split.first, Money(3650000, Currencies.php));
    expect(split.second, Money(1824000, Currencies.php));
    // Insights are one list, in order: what was kept first.
    final insights = find.ancestor(
      of: find.text('Insights'),
      matching: find.byType(ListGroup),
    );
    expect(
      find.descendant(
        of: insights,
        matching: find.text('You kept 50% of what came in'),
      ),
      findsOneWidget,
    );
    final kept = tester.getTopLeft(find.text('You kept 50% of what came in'));
    final average = tester.getTopLeft(
      find.text('Average spending ₱588.39 a day'),
    );
    expect(kept.dy, lessThan(average.dy));
  });

  testWidgets('v2: spending more than came in is the hero, in words', (
    tester,
  ) async {
    final (app, container) = await pump(tester);
    await previousMonth(tester);
    final shopping = (await tester.runAsync(
      () => (app.db.select(
        app.db.categoryTable,
      )..where((c) => c.name.equals('Shopping'))).getSingle(),
    ))!.id;
    await tester.runAsync(
      () => container
          .read(ledgerServiceProvider)
          .record(
            app.profileId,
            ExpenseDraft(
              accountId: app.accountIds['cash']!,
              lines: [CategoryLine(shopping, Money(2000000, Currencies.php))],
              occurredOn: CalendarDate(2026, 10, 30),
            ),
          ),
    );
    await tester.pumpAndSettle();
    final hero = tester.widget<HeroStage>(find.byType(HeroStage));
    expect(hero.label, 'Spent more than came in');
    expect(hero.amount, Money(-174000, Currencies.php));
    expect(hero.role, MoneyRole.problem);
  });

  testWidgets('v2: 360 px at 200 % text, month and year, without overflow', (
    tester,
  ) async {
    await pump(tester, size: const Size(360, 6000), textScale: 2);
    expect(tester.takeException(), isNull);
    expect(find.byType(HeroStage), findsOneWidget);
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(ComparisonChart), findsOneWidget);
  });

  testWidgets('v2: the current month says "so far"', (tester) async {
    await pump(tester);
    final hero = tester.widget<HeroStage>(find.byType(HeroStage));
    expect(hero.caption, 'Money in minus spending, so far');
  });

  testWidgets('a new user: an empty state that leads to Add', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = emptyDatabase();
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: appOverrides(db, location: '/analytics'),
    );
    addTearDown(container.dispose);
    await container.read(databaseProvider.future);
    await container
        .read(onboardingServiceProvider)
        .complete(const OnboardingChoices(), today: sampleToday);
    container.invalidate(sessionProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CentsyApp()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Your monthly report'), findsOneWidget);
    await tester.tap(find.text('Add a transaction'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'New transaction'), findsOneWidget);
  });

  group('view model', () {
    Money p(int minor) => Money(minor, Currencies.php);
    AnalyticsViewModel vm(List<(int, int)> months, {CalendarDate? today}) =>
        analyticsViewModelOf(
          year: 2026,
          month: 11,
          categories: const {},
          today: today ?? CalendarDate(2026, 12, 5),
          report: const ReportCalculator().monthly(
            year: 2026,
            month: 11,
            currency: Currencies.php,
            today: today ?? CalendarDate(2026, 12, 5),
            flows: [
              for (final (inc, exp) in months)
                CashFlow(
                  income: CurrencyTotals.of([p(inc)]),
                  expenses: CurrencyTotals.of([p(exp)]),
                  incomeByCategory: {
                    'x': CurrencyTotals.of([p(inc)]),
                  },
                  expensesByCategory: {
                    'y': CurrencyTotals.of([p(exp)]),
                  },
                ),
            ],
          ),
        );

    test('percentages and month names', () {
      expect(percentText(2349), '23%');
      expect(percentText(2350), '24%');
      expect(percentText(-2350), '−24%');
      expect(percentText(-40), '0%');
      expect(signedPercentText(1200), '+12%');
      expect(signedPercentText(-800), '−8%');
      expect(signedPercentText(10), '0%');
      expect(monthName(2), 'February');
      expect(shortMonthName(2), 'Feb');
    });

    test('sentences', () {
      final over = vm([(100000, 50000), (100000, 150000)]);
      expect(over.savingsSentence, 'You spent ₱500.00 more than came in');
      expect(
        over.spendingComparison,
        'Spending: ₱1,000.00 more than October (+200%)',
      );
      expect(over.incomeComparison, 'Income: the same as October');
      expect(over.isBlank, isFalse);
      expect(over.spending.single.name, 'Other'); // unknown category

      final fromNothing = vm([(0, 0), (0, 5000)]);
      expect(fromNothing.savingsSentence, isNull);
      expect(
        fromNothing.spendingComparison,
        'Spending: ₱50.00 more than October',
      );
      expect(fromNothing.incomeComparison, isNull);

      final underWay = vm([
        (100000, 50000),
        (100000, 150000),
      ], today: sampleToday);
      expect(
        underWay.spendingComparison,
        'Spending so far: ₱1,000.00 more than all of October',
      );
      expect(underWay.isCurrentMonth, isTrue);

      final single = vm([(100, 0)]);
      expect(single.spendingComparison, isNull);
      expect(single.savingsSentence, 'You kept 100% of what came in');
      expect(single.otherCurrencyNotes, isEmpty);
    });
  });
}
