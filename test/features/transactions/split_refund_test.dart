import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/ledger/data/activity_query_repository.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/view_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

const phone = Size(390, 1800);

Future<SeededApp> pumpAt(WidgetTester tester, String location) async {
  tester.view
    ..physicalSize = phone
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final app = await SeededApp.create();
  addTearDown(app.db.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: appOverrides(app.db, location: app.location(location)),
      child: const CentsyApp(),
    ),
  );
  await tester.pumpAndSettle();
  return app;
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// The text field inside the [i]th amount input (0 = the total).
Finder amountField(int i) => find.descendant(
  of: find.byType(AmountInput).at(i),
  matching: find.byType(TextField),
);

Finder row(String title) => find.widgetWithText(TransactionTile, title);

/// The newest transaction in the database, as stored.
Future<Activity> newest(SeededApp app) async =>
    (await ActivityQueryRepository(app.db).watchActivity(app.profileId).first)
        .firstWhere((a) => a.occurredOn == sampleToday);

Money php(int minor) => Money(minor, Currencies.php);

Future<void> chooseForLine(WidgetTester tester, int line, String name) async {
  await tap(tester, find.bySemanticsLabel(RegExp('^Category for line $line:')));
  await tap(tester, find.widgetWithText(CategoryTile, name).last);
}

void main() {
  group('split', () {
    testWidgets('one payment across two categories; saved as two lines', (
      tester,
    ) async {
      final app = await pumpAt(tester, '/add');
      await tester.enterText(amountField(0), '1000');
      await tap(tester, find.widgetWithText(CategoryTile, 'Food'));
      await tap(tester, find.text('Split'));
      expect(find.text('Split between'), findsOneWidget);

      await tester.enterText(amountField(1), '600');
      await tester.pump();
      expect(find.text('Left to assign ₱400.00'), findsOneWidget);
      await chooseForLine(tester, 2, 'Shopping');
      await tester.enterText(amountField(2), '450');
      await tester.pump();
      expect(find.text('Over by ₱50.00'), findsOneWidget);
      await tester.enterText(amountField(2), '400');
      await tester.pump();
      expect(find.text('All assigned'), findsOneWidget);

      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.text('Expense saved'), findsOneWidget);
      final saved = await newest(app);
      expect(saved.type, TransactionType.expense);
      expect(
        {
          for (final e in saved.entries)
            if (e.categoryName != null) e.categoryName!: e.amount,
        },
        {'Food': php(60000), 'Shopping': php(40000)},
      );
    });

    testWidgets('lines must add up to the total before saving', (tester) async {
      await pumpAt(tester, '/add');
      await tester.enterText(amountField(0), '1000');
      await tap(tester, find.text('Split'));
      await chooseForLine(tester, 1, 'Food');
      await tester.enterText(amountField(1), '600');
      await chooseForLine(tester, 2, 'Shopping');
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(
        find.text('Each line needs a category and an amount'),
        findsOneWidget,
      );
      await tester.enterText(amountField(2), '100');
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(
        find.text('The lines add up to ₱700.00; the total is ₱1,000.00'),
        findsOneWidget,
      );
      expect(find.widgetWithText(AppBar, 'New transaction'), findsOneWidget);
    });

    testWidgets('a saved split opens split in the editor', (tester) async {
      final app = await pumpAt(tester, '/add');
      await tester.enterText(amountField(0), '1000');
      await tap(tester, find.text('Split'));
      await chooseForLine(tester, 1, 'Food');
      await tester.enterText(amountField(1), '700');
      await chooseForLine(tester, 2, 'Shopping');
      await tester.enterText(amountField(2), '300');
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      final id = (await newest(app)).id;

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        ProviderScope(
          overrides: appOverrides(app.db, location: '/transactions/$id/edit'),
          child: const CentsyApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Split between'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Category for line 1: Food'),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextField, '700.00'), findsOneWidget);
      expect(find.text('All assigned'), findsOneWidget);
    });
  });

  group('refund', () {
    testWidgets('from an expense: prefilled, partial, saved as a refund', (
      tester,
    ) async {
      final app = await pumpAt(tester, '/transactions');
      await tap(tester, row('Shopee'));
      await tap(tester, find.text('Record a refund'));

      expect(find.text('Refund'), findsOneWidget);
      expect(
        find.text('Money back for Shopee · Nov 18 · ₱1,899.00'),
        findsOneWidget,
      );
      expect(find.byType(CentsySegmented<TxKind>), findsNothing);
      expect(find.widgetWithText(TextField, '1899.00'), findsOneWidget);
      final shopping = find.widgetWithText(CategoryTile, 'Shopping');
      expect(tester.widget<CategoryTile>(shopping).selected, isTrue);
      expect(find.text('Refunded to'), findsOneWidget);

      await tester.enterText(amountField(0), '500');
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.text('Refund saved'), findsOneWidget);
      final saved = await newest(app);
      expect(saved.type, TransactionType.refund);
      expect(saved.refundOfId, app.transactionIds['t07']);
      expect(saved.payee, 'Shopee');
    });

    testWidgets("can't refund more than the original", (tester) async {
      await pumpAt(tester, '/transactions');
      await tap(tester, row('Shopee'));
      await tap(tester, find.text('Record a refund'));
      await tester.enterText(amountField(0), '2000');
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(
        find.text("A refund can't be more than the original ₱1,899.00"),
        findsOneWidget,
      );
    });

    testWidgets('only expenses offer a refund', (tester) async {
      await pumpAt(tester, '/transactions');
      await tap(tester, row('Salary'));
      expect(find.text('Record a refund'), findsNothing);
    });
  });
}
