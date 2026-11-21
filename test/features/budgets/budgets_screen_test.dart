import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/onboarding/application/onboarding_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

const phone = Size(390, 1600);

/// The sample month (November 2026), all figures from the ledger:
/// limits Food 10,000 · Transportation 3,000 · Shopping 5,000 ·
/// Bills & Utilities 4,500 · Entertainment 1,500.
void main() {
  Future<ProviderContainer> pumpSeeded(WidgetTester tester) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = await SeededApp.create();
    addTearDown(app.db.close);
    final container = ProviderContainer(
      overrides: appOverrides(app.db, location: '/budgets'),
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CentsyApp()),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Finder bar(String category) => find.byWidgetPredicate(
    (w) => w is BudgetProgressBar && w.label == category,
  );
  BudgetProgressBar barOf(WidgetTester tester, String category) =>
      tester.widget<BudgetProgressBar>(bar(category));
  Money php(int minor) => Money(minor, Currencies.php);

  testWidgets('the month: totals, status counts, one bar per limit by name', (
    tester,
  ) async {
    await pumpSeeded(tester);
    expect(find.text('November 2026'), findsOneWidget);
    final labels = [
      for (final b in tester.widgetList<BudgetProgressBar>(
        find.byType(BudgetProgressBar),
      ))
        b.label,
    ];
    expect(labels, [
      'Bills & Utilities',
      'Entertainment',
      'Food',
      'Shopping',
      'Transportation',
    ]);
    // The engine's figures, subcategories included (Food = Groceries +
    // Dining Out), refunds subtracted (Shopping: 1,899 − 499).
    expect(barOf(tester, 'Food').spent, php(263575));
    expect(barOf(tester, 'Shopping').spent, php(140000));
    expect(barOf(tester, 'Entertainment').spent, php(0));
    final ring = tester.widget<BudgetRing>(find.byType(BudgetRing));
    expect(ring.limit, php(2400000));
    expect(
      ring.spent,
      Money.sum([
        for (final b in tester.widgetList<BudgetProgressBar>(
          find.byType(BudgetProgressBar),
        ))
          b.spent,
      ], Currencies.php),
    );
    expect(find.text('5 on track'), findsOneWidget);
  });

  testWidgets('months before the budget started say so', (tester) async {
    await pumpSeeded(tester);
    await tap(tester, find.byTooltip('Previous month'));
    expect(find.text('No budget for October 2026'), findsOneWidget);
    expect(find.text('Your budget starts in November 2026.'), findsOneWidget);
    expect(find.byType(BudgetRing), findsNothing);
    await tap(tester, find.byTooltip('Next month'));
    await tap(tester, find.byTooltip('Next month'));
    expect(find.text('December 2026'), findsOneWidget);
    expect(barOf(tester, 'Food').spent, php(0), reason: 'nothing yet');
  });

  testWidgets('add a limit; undo removes it', (tester) async {
    await pumpSeeded(tester);
    await tap(tester, find.widgetWithText(TextButton, 'Add limit'));
    expect(find.text('New limit'), findsOneWidget);
    // Categories that already have a limit are not offered.
    expect(find.widgetWithText(CategoryTile, 'Food'), findsNothing);
    final save = find.widgetWithText(FilledButton, 'Set limit');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    await tap(tester, find.widgetWithText(CategoryTile, 'Health & Medicine'));
    await tester.enterText(find.byType(TextField).last, '1000');
    await tester.pumpAndSettle();
    await tap(tester, save);
    expect(find.text('Health & Medicine: ₱1,000.00 a month'), findsOneWidget);
    expect(barOf(tester, 'Health & Medicine').limit, php(100000));
    expect(barOf(tester, 'Health & Medicine').spent, php(35600));

    await tap(tester, find.text('Undo'));
    expect(bar('Health & Medicine'), findsNothing);
  });

  testWidgets('change a limit: the bar and counts follow; undo restores', (
    tester,
  ) async {
    await pumpSeeded(tester);
    await tap(tester, bar('Food'));
    expect(find.text('Food limit'), findsOneWidget);
    expect(
      find.textContaining('Includes Groceries, Dining Out'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField).last, '2000');
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.text('Food limit changed to ₱2,000.00'), findsOneWidget);
    expect(barOf(tester, 'Food').limit, php(200000));
    expect(find.text('1 over'), findsOneWidget);
    expect(find.text('4 on track'), findsOneWidget);

    await tap(tester, find.text('Undo'));
    expect(barOf(tester, 'Food').limit, php(1000000));
    expect(find.text('5 on track'), findsOneWidget);
  });

  testWidgets('remove a limit; undo brings it back', (tester) async {
    await pumpSeeded(tester);
    await tap(tester, bar('Shopping'));
    await tap(tester, find.widgetWithText(TextButton, 'Remove limit'));
    expect(find.text('Shopping limit removed'), findsOneWidget);
    expect(bar('Shopping'), findsNothing);
    await tap(tester, find.text('Undo'));
    expect(barOf(tester, 'Shopping').limit, php(500000));
  });

  testWidgets('figures follow new spending at once', (tester) async {
    final container = await pumpSeeded(tester);
    final before = barOf(tester, 'Food').spent;
    final profile = container.read(profileIdProvider);
    final food = await container
        .read(dbProvider)
        .customSelect("SELECT id FROM categories WHERE name = 'Food'")
        .getSingle();
    final cash = await container
        .read(dbProvider)
        .customSelect("SELECT id FROM accounts WHERE name = 'Cash'")
        .getSingle();
    await tester.runAsync(
      () => container
          .read(ledgerServiceProvider)
          .record(
            profile,
            ExpenseDraft(
              accountId: cash.read<String>('id'),
              lines: [CategoryLine(food.read<String>('id'), php(10000))],
              occurredOn: sampleToday,
            ),
          ),
    );
    await tester.pumpAndSettle();
    expect(barOf(tester, 'Food').spent, before + php(10000));
  });

  testWidgets('a new user is invited to set a first limit', (tester) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = emptyDatabase();
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: appOverrides(db, location: '/budgets'),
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

    expect(find.text('Plan your month'), findsOneWidget);
    await tap(tester, find.widgetWithText(FilledButton, 'Set a limit'));
    await tap(tester, find.widgetWithText(CategoryTile, 'Food'));
    await tester.enterText(find.byType(TextField).last, '5000');
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(FilledButton, 'Set limit'));
    expect(barOf(tester, 'Food').limit, php(500000));
    expect(barOf(tester, 'Food').spent, php(0));
    expect(find.text('Plan your month'), findsNothing);
  });
}
