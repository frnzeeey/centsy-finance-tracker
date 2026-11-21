import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/budgets/presentation/budget_alerts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

const phone = Size(390, 1600);

/// M3.4c overspend alerts. Sample month: Food has ₱2,635.75 spent of a
/// ₱10,000.00 limit; Shopping ₱1,400.00 of ₱5,000.00.
void main() {
  Future<void> pumpDashboard(WidgetTester tester) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = await SeededApp.create();
    // Unmount the app before closing its database: otherwise a failing
    // test leaves live queries behind and the next test never starts.
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await app.db.close();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: appOverrides(app.db, location: '/'),
        child: const CentsyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> addExpense(
    WidgetTester tester,
    String amount, {
    String category = 'Food',
    String kind = 'Expense',
  }) async {
    // A previous save's toast sits over the bottom of the screen: let it
    // go, so every tap below reaches its target.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    if (kind != 'Expense') {
      await tester.tap(find.text(kind).last);
      await tester.pumpAndSettle();
    }
    await tester.enterText(find.byType(TextField).first, amount);
    await tester.tap(find.widgetWithText(CategoryTile, category).first);
    await tester.pump();
    await tester.tap(
      find.widgetWithText(FilledButton, 'Save'),
      warnIfMissed: false,
    );
    await tester.pumpAndSettle();
    expect(find.text('New transaction'), findsNothing, reason: 'saved');
  }

  ToastTone toastTone(WidgetTester tester) =>
      tester.widget<ToastCard>(find.byType(ToastCard)).tone;

  testWidgets('a save that takes a limit over says by how much (problem '
      'tone); the dashboard keeps a notice until it is resolved', (
    tester,
  ) async {
    await pumpDashboard(tester);
    expect(find.textContaining('over budget'), findsNothing);
    await addExpense(tester, '7400');
    expect(
      find.text('Expense saved. Food is now ₱35.75 over budget.'),
      findsOneWidget,
    );
    expect(toastTone(tester), ToastTone.problem);
    expect(find.text('Food is ₱35.75 over budget this month.'), findsOneWidget);

    // Undo the expense: back under the limit, the notice goes.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('over budget this month'), findsNothing);
  });

  testWidgets('near the limit (80 %): a gentle warning, success tone', (
    tester,
  ) async {
    await pumpDashboard(tester);
    await addExpense(tester, '5500');
    expect(
      find.text('Expense saved. Food has used 81% of its budget.'),
      findsOneWidget,
    );
    expect(toastTone(tester), ToastTone.success);
    expect(find.textContaining('over budget this month'), findsNothing);
  });

  testWidgets('already over: a further expense does not warn again', (
    tester,
  ) async {
    await pumpDashboard(tester);
    await addExpense(tester, '7400');
    await addExpense(tester, '100');
    expect(find.text('Expense saved'), findsOneWidget);
    expect(
      find.text('Food is ₱135.75 over budget this month.'),
      findsOneWidget,
    );
  });

  testWidgets('small expenses and unbudgeted categories: plain toast', (
    tester,
  ) async {
    await pumpDashboard(tester);
    await addExpense(tester, '100');
    expect(find.text('Expense saved'), findsOneWidget);
    await addExpense(tester, '99999', category: 'Health & Medicine');
    expect(find.text('Expense saved'), findsOneWidget);
  });

  testWidgets('two limits over: the notice names both; See budgets opens '
      'them', (tester) async {
    await pumpDashboard(tester);
    await addExpense(tester, '7400');
    await addExpense(tester, '3601', category: 'Shopping');
    expect(
      find.text('Expense saved. Shopping is now ₱1.00 over budget.'),
      findsOneWidget,
    );
    expect(
      find.text('2 budgets are over this month: Food, Shopping.'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, 'See budgets'));
    await tester.pumpAndSettle();
    expect(find.text('2 over'), findsOneWidget);
  });

  group('budgetAlertText', () {
    BudgetLineProgress progress(String id, int spent, int limit) =>
        const BudgetCalculator()
            .progress(
              currency: Currencies.php,
              lines: [
                BudgetLineInfo(
                  id: 'l',
                  categoryId: id,
                  limit: Money(limit, Currencies.php),
                ),
              ],
              categories: [CategoryInfo(id: id, kind: CategoryKind.expense)],
              categorySums: {
                id: CurrencyTotals.of([Money(spent, Currencies.php)]),
              },
            )
            .lines
            .single;
    String name(String id) => id.toUpperCase();

    test('nothing crossed: null', () {
      expect(budgetAlertText(const [], name), isNull);
      expect(anyOver(const []), isFalse);
    });

    test('one sentence per crossed limit, in order', () {
      final crossed = [progress('a', 12000, 10000), progress('b', 9050, 10000)];
      expect(
        budgetAlertText(crossed, name),
        'A is now ₱20.00 over budget. B has used 90% of its budget.',
      );
      expect(anyOver(crossed), isTrue);
      expect(anyOver([crossed.last]), isFalse);
    });
  });
}
