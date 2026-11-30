import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/app/router.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';
import 'package:centsy_finance_tracker/features/reconciliation/presentation/reconcile_screen.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

const phone = Size(390, 2000);

Money php(int minor) => Money(minor, Currencies.php);

/// Reconciliation on screen (M4.3b). The sample Cash account holds its
/// opening balance (₱2,706.00, Nov 1) and Mercury Drug (−₱356.00,
/// Nov 14): ₱2,350.00.
void main() {
  late SeededApp app;
  late ProviderContainer container;

  String cash() => app.accountIds['cash']!;

  Future<void> pump(WidgetTester tester, String location) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    app = await SeededApp.create();
    container = ProviderContainer(
      overrides: appOverrides(app.db, location: app.location(location)),
    );
    addTearDown(() async {
      // Unmount before closing: live queries must not outlive the db.
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await app.db.close();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CentsyApp()),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await reveal(tester, f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> go(WidgetTester tester, String location) async {
    container.read(routerProvider).go(app.location(location));
    await tester.pumpAndSettle();
  }

  Future<void> openReconcile(WidgetTester tester) async {
    await tap(tester, find.widgetWithText(OutlinedButton, 'Reconcile'));
    expect(find.widgetWithText(AppBar, 'Reconcile Cash'), findsOneWidget);
  }

  Future<void> start(WidgetTester tester, String balance) async {
    await tester.enterText(
      find.widgetWithText(TextField, 'Closing balance on the statement'),
      balance,
    );
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(FilledButton, 'Start'));
  }

  /// Clear statuses of Cash's live postings.
  Future<List<String>> statuses() async => [
    for (final r
        in await app.db
            .customSelect(
              'SELECT clear_status FROM ledger_entries '
              'WHERE account_id = ? AND is_live = 1 ORDER BY occurred_on',
              variables: [Variable.withString(cash())],
            )
            .get())
      r.read<String>('clear_status'),
  ];

  /// Reconciles all of Cash to ₱2,350.00 through the service.
  Future<String> reconcileCash() async {
    final s = container.read(reconciliationServiceProvider);
    final id = await s.start(
      app.profileId,
      accountId: cash(),
      statementOn: sampleToday,
      statementBalance: php(235000),
      today: sampleToday,
    );
    final items = await s.items(app.profileId, id);
    await s.setCleared(app.profileId, id, [
      for (final i in items) i.entryId,
    ], cleared: true);
    await s.complete(app.profileId, id);
    return id;
  }

  Future<bool> isOpen() async =>
      await container
          .read(reconciliationServiceProvider)
          .openFor(app.profileId, cash()) !=
      null;

  testWidgets('start, tick off, finish: locked and shown on the account', (
    tester,
  ) async {
    await pump(tester, '/accounts/{cash}');
    await openReconcile(tester);
    expect(find.textContaining('Tick off each transaction'), findsOneWidget);
    final startButton = find.widgetWithText(FilledButton, 'Start');
    expect(tester.widget<FilledButton>(startButton).onPressed, isNull);

    await start(tester, '2350');
    expect(find.text('Statement of Nov 21, 2026'), findsOneWidget);
    expect(find.text('Opening balance'), findsOneWidget);
    expect(find.text('Mercury Drug'), findsOneWidget);
    expect(find.text('0 of 2 ticked'), findsOneWidget);
    expect(
      find.text(
        'The statement says the account holds more by ₱2,350.00 than the '
        'ticked transactions',
      ),
      findsOneWidget,
    );

    await tap(tester, find.text('Tick all'));
    expect(find.text('2 of 2 ticked'), findsOneWidget);
    expect(find.text('Matches the statement'), findsOneWidget);
    expect(find.text('Untick all'), findsOneWidget);
    expect(await statuses(), ['cleared', 'cleared']);

    await tap(tester, find.widgetWithText(FilledButton, 'Finish'));
    expect(find.text('Reconciled to Nov 21, 2026'), findsOneWidget);
    // Back on the account page.
    expect(find.widgetWithText(AppBar, 'Cash'), findsOneWidget);
    expect(
      find.text('Last reconciled: statement of Nov 21, 2026'),
      findsOneWidget,
    );
    expect(await statuses(), ['reconciled', 'reconciled']);
  });

  testWidgets('a difference is settled only with an approved adjustment; '
      'undo takes both back', (tester) async {
    await pump(tester, '/accounts/{cash}');
    await openReconcile(tester);
    await start(tester, '2300');
    await tap(tester, find.text('Tick all'));
    expect(
      find.text(
        'The statement says the account holds less by ₱50.00 than the '
        'ticked transactions',
      ),
      findsOneWidget,
    );

    await tap(tester, find.widgetWithText(FilledButton, 'Finish'));
    expect(find.text('Finish with an adjustment?'), findsOneWidget);
    expect(
      find.textContaining('balance adjustment of −₱50.00 on Nov 21, 2026'),
      findsOneWidget,
    );
    // Declined: nothing changes.
    await tap(tester, find.text('Keep checking'));
    expect(find.text('2 of 2 ticked'), findsOneWidget);
    expect(await statuses(), ['cleared', 'cleared']);

    await tap(tester, find.widgetWithText(FilledButton, 'Finish'));
    await tap(tester, find.text('Record adjustment'));
    expect(
      find.text('Reconciled to Nov 21, 2026 with an adjustment of −₱50.00'),
      findsOneWidget,
    );
    expect(find.text('₱2,300.00'), findsWidgets);
    expect(await statuses(), ['reconciled', 'reconciled', 'reconciled']);

    await tap(tester, find.text('Undo'));
    expect(await statuses(), ['cleared', 'cleared']);
    expect(await isOpen(), isTrue);
    expect(find.text('₱2,350.00'), findsWidgets);
    expect(
      find.widgetWithText(OutlinedButton, 'Continue reconciling'),
      findsOneWidget,
    );
    expect(
      find.text('Reconciling to the statement of Nov 21, 2026'),
      findsOneWidget,
    );
  });

  testWidgets('stopping keeps the ticks for next time', (tester) async {
    await pump(tester, '/accounts/{cash}');
    await openReconcile(tester);
    await start(tester, '2350');
    await tap(tester, find.text('Mercury Drug'));
    expect(find.text('1 of 2 ticked'), findsOneWidget);

    await tap(tester, find.byTooltip('Reconciliation actions'));
    await tap(tester, find.text('Stop reconciling'));
    expect(find.text('Stop reconciling?'), findsOneWidget);
    await tap(tester, find.widgetWithText(FilledButton, 'Stop'));
    expect(find.text('Reconciliation stopped'), findsOneWidget);
    expect(find.text('New statement'), findsOneWidget);
    expect(await isOpen(), isFalse);
    expect(await statuses(), ['uncleared', 'cleared']);

    await start(tester, '2350');
    expect(find.text('1 of 2 ticked'), findsOneWidget);
  });

  testWidgets('the statement can be corrected while reconciling', (
    tester,
  ) async {
    await pump(tester, '/accounts/{cash}');
    await openReconcile(tester);
    await start(tester, '2350');
    await tap(tester, find.widgetWithText(TextButton, 'Edit'));
    expect(find.text('Edit statement'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Closing balance on the statement'),
      '2706',
    );
    await tap(
      tester,
      find.widgetWithText(
        SwitchListTile,
        'The statement '
        'shows a negative balance (overdrawn)',
      ),
    );
    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.text('Edit statement'), findsNothing);
    expect(find.text('−₱2,706.00'), findsWidgets);
    final rec = await container
        .read(reconciliationServiceProvider)
        .openFor(app.profileId, cash());
    expect(rec!.statementBalance, php(-270600));
  });

  testWidgets('the last reconciliation can be undone from the screen', (
    tester,
  ) async {
    await pump(tester, '/accounts');
    await reconcileCash();
    await go(tester, '/accounts/{cash}');
    expect(
      find.text('Last reconciled: statement of Nov 21, 2026'),
      findsOneWidget,
    );
    await openReconcile(tester);
    expect(find.text('Last reconciled'), findsOneWidget);
    await tap(tester, find.widgetWithText(TextButton, 'Undo'));
    expect(
      find.text('Undo the reconciliation of Nov 21, 2026?'),
      findsOneWidget,
    );
    await tap(tester, find.text('Undo it'));
    expect(find.text('2 of 2 ticked'), findsOneWidget);
    expect(await statuses(), ['cleared', 'cleared']);
  });

  group('reconciled transactions', () {
    testWidgets('delete asks first, then reopens the reconciliation', (
      tester,
    ) async {
      await pump(tester, '/transactions');
      await reconcileCash();
      final mercury = find.widgetWithText(TransactionTile, 'Mercury Drug');
      await tap(tester, mercury);
      await tap(tester, find.widgetWithText(OutlinedButton, 'Delete'));
      expect(find.text('This transaction is reconciled'), findsOneWidget);
      await tap(tester, find.text('Cancel'));
      expect(await statuses(), ['reconciled', 'reconciled']);

      await tap(tester, find.widgetWithText(OutlinedButton, 'Delete'));
      await tap(tester, find.text('Delete anyway'));
      expect(find.text('Transaction deleted'), findsOneWidget);
      expect(mercury, findsNothing);
      expect(await statuses(), ['cleared']);
      expect(await isOpen(), isTrue);
    });

    testWidgets('an edit asks first, then reopens the reconciliation', (
      tester,
    ) async {
      await pump(tester, '/transactions');
      await reconcileCash();
      await go(tester, '/transactions/{t12}/edit');
      await tester.enterText(find.widgetWithText(TextField, '356.00'), '400');
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.text('This transaction is reconciled'), findsOneWidget);
      await tap(tester, find.text('Cancel'));
      // Still editing; nothing saved.
      expect(find.widgetWithText(AppBar, 'Edit transaction'), findsOneWidget);
      expect(await isOpen(), isFalse);

      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      await tap(tester, find.text('Save anyway'));
      expect(find.text('Changes saved'), findsOneWidget);
      expect(await isOpen(), isTrue);
      // The edited posting is the same amount no more: it is unticked.
      expect(await statuses(), ['cleared', 'uncleared']);
    });
  });

  testWidgets('a long first reconciliation builds a page of items; "Tick '
      'all" and the counts still cover every one (M7.3)', (tester) async {
    await pump(tester, '/accounts/{cash}');
    final clock = FixedClock(1763700000000);
    final ledger = LedgerService(
      LedgerRepository(
        app.db,
        clock: clock,
        ids: UuidV7Generator(clock: clock),
      ),
    );
    final food = (await (app.db.select(
      app.db.categoryTable,
    )..where((c) => c.name.equals('Food'))).get()).first.id;
    for (var i = 0; i < 200; i++) {
      await ledger.record(
        app.profileId,
        ExpenseDraft(
          accountId: cash(),
          lines: [CategoryLine(food, php(100))],
          occurredOn: CalendarDate.today(
            DateTime(2026, 10).subtract(Duration(days: i)),
          ),
          payee: 'Bulk $i',
        ),
      );
    }
    await container
        .read(reconciliationServiceProvider)
        .start(
          app.profileId,
          accountId: cash(),
          statementOn: sampleToday,
          statementBalance: php(215000),
          today: sampleToday,
        );
    await go(tester, reconcilePath(cash()));

    expect(find.text('0 of 202 ticked'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNWidgets(reconcilePageSize));
    final more = find.text('Show more transactions');
    expect(more, findsOneWidget);

    await tap(tester, find.text('Tick all'));
    expect(find.text('202 of 202 ticked'), findsOneWidget);
    expect((await statuses()).toSet(), {'cleared'});

    await tap(tester, more);
    expect(find.byType(CheckboxListTile), findsNWidgets(202));
    expect(more, findsNothing);
  });
}
