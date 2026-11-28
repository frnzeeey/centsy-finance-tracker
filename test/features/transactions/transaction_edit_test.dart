import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_integrity_service.dart';
import 'package:centsy_finance_tracker/features/settings/presentation/data_check_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

const phone = Size(390, 1600);

Future<SeededApp> pumpAt(
  WidgetTester tester,
  String location, {
  IntegrityReport? integrity,
}) async {
  tester.view
    ..physicalSize = phone
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final app = await SeededApp.create();
  addTearDown(app.db.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...appOverrides(app.db, location: app.location(location)),
        if (integrity != null)
          startupIntegrityProvider.overrideWith((ref) async => integrity),
      ],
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

/// The list row (TransactionTile) whose title is [title].
Finder row(String title) => find.widgetWithText(TransactionTile, title);

void main() {
  group('edit', () {
    testWidgets('prefilled; a subcategory stays itself; saved everywhere', (
      tester,
    ) async {
      await pumpAt(tester, '/transactions');
      await tap(tester, row('Jollibee'));
      await tap(tester, find.widgetWithText(OutlinedButton, 'Edit'));

      expect(find.widgetWithText(AppBar, 'Edit transaction'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Jollibee'), findsOneWidget);
      expect(find.widgetWithText(TextField, '289.00'), findsOneWidget);
      // "Dining Out" is a subcategory: shown and selected, not swapped for
      // its parent "Food".
      final dining = find.widgetWithText(CategoryTile, 'Dining Out');
      expect(dining, findsOneWidget);
      expect(tester.widget<CategoryTile>(dining).selected, isTrue);

      await tester.enterText(find.widgetWithText(TextField, '289.00'), '300');
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.text('Changes saved'), findsOneWidget);
      expect(
        find.descendant(of: row('Jollibee'), matching: find.text('−₱300.00')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: row('Jollibee'),
          matching: find.text('Dining Out · GCash'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('opened directly, the account shows once accounts load', (
      tester,
    ) async {
      // Nothing cached yet: the editor builds before the accounts arrive.
      await pumpAt(tester, '/transactions/{t03}/edit');
      expect(find.widgetWithText(AppBar, 'Edit transaction'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'BDO Credit Card'), findsOneWidget);
    });

    testWidgets('opening balances are not opened in the editor', (
      tester,
    ) async {
      await pumpAt(tester, '/transactions');
      await tap(tester, row('Opening balance').first);
      expect(find.widgetWithText(OutlinedButton, 'Edit'), findsNothing);
      expect(find.widgetWithText(OutlinedButton, 'Delete'), findsOneWidget);
    });
  });

  testWidgets('delete removes it at once; undo brings it back', (tester) async {
    await pumpAt(tester, '/transactions');
    await tap(tester, row('Grab'));
    await tap(tester, find.widgetWithText(OutlinedButton, 'Delete'));
    expect(find.text('Transaction deleted'), findsOneWidget);
    expect(row('Grab'), findsNothing);

    await tap(tester, find.text('Undo'));
    expect(row('Grab'), findsOneWidget);
  });

  testWidgets('a payee becomes the title', (tester) async {
    await pumpAt(tester, '/');
    await tap(tester, find.text('Add'));
    await tester.enterText(find.byType(TextField).first, '180');
    await tester.enterText(
      find.widgetWithText(TextField, 'Payee or description (optional)'),
      'Mang Inasal',
    );
    await tap(tester, find.widgetWithText(CategoryTile, 'Food'));
    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(row('Mang Inasal'), findsOneWidget);
  });

  group('startup data check', () {
    testWidgets('a healthy ledger shows nothing', (tester) async {
      // The real check, on the seeded database.
      await pumpAt(tester, '/');
      expect(find.byType(DataCheckBanner), findsOneWidget);
      expect(find.textContaining('found a problem'), findsNothing);
    });

    testWidgets('a problem shows a calm banner; details explain, app usable', (
      tester,
    ) async {
      await pumpAt(
        tester,
        '/',
        integrity: IntegrityReport(const [
          IntegrityIssue(
            IntegrityIssueKind.unbalancedTransaction,
            'transactions',
            'tx-1',
          ),
        ], Duration.zero),
      );
      expect(
        find.text('Centsy found a problem in your data. Nothing was changed.'),
        findsOneWidget,
      );
      // Still usable: the figures are there (available to spend; what you
      // have equals it in the sample data, so it is not repeated, v2 D3).
      expect(find.text('₱52,000.00'), findsOneWidget);

      await tap(tester, find.widgetWithText(TextButton, 'Details'));
      expect(find.widgetWithText(AppBar, 'Data check'), findsOneWidget);
      expect(
        find.text("A transaction whose amounts don't add up"),
        findsOneWidget,
      );
      expect(
        find.text('unbalancedTransaction(transactions:tx-1)'),
        findsOneWidget,
        reason: 'ids for support, nothing personal',
      );
    });

    test('every kind of problem has plain words', () {
      for (final k in IntegrityIssueKind.values) {
        expect(integrityIssueLabel(k), isNotEmpty);
        expect(integrityIssueLabel(k), isNot(contains(k.name)));
      }
    });
  });
}
