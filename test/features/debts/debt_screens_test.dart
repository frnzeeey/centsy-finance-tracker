import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/debts/data/debt_repository.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';
import 'package:centsy_finance_tracker/features/reconciliation/application/reconciliation_service.dart';
import 'package:centsy_finance_tracker/features/reconciliation/data/reconciliation_repository.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_debts.dart';

const phone = Size(390, 2000);

Money php(int minor) => Money(minor, Currencies.php);

void main() {
  late SeededApp app;
  late Map<String, String> debtIds;

  Future<void> pump(
    WidgetTester tester, {
    String location = '/accounts',
    bool debts = true,
  }) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    app = await SeededApp.create();
    debtIds = debts ? await seedSampleDebts(app) : {};
    final container = ProviderContainer(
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
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> openDebt(WidgetTester tester, String name) async {
    await tap(tester, find.text(name).first);
    expect(find.widgetWithText(AppBar, name), findsOneWidget);
  }

  Future<DebtState> stateOf(String name) async {
    final repo = DebtRepository(
      app.db,
      clock: const SystemClock(),
      ids: UuidV7Generator(clock: const SystemClock()),
    );
    return (await repo.find(app.profileId, debtIds[name]!))!;
  }

  Future<AccountRow> accountNamed(String name) => (app.db.select(
    app.db.accountTable,
  )..where((a) => a.name.equals(name) & a.deletedAt.isNull())).getSingle();

  FilledButton filled(WidgetTester tester, String label) => tester
      .widget<FilledButton>(find.widgetWithText(FilledButton, label).last);

  group('Accounts screen', () {
    testWidgets('debts by direction, with totals and status in words', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text('Debts'), findsOneWidget);
      expect(find.text('Owed to you'), findsOneWidget);
      expect(find.text('You owe'), findsOneWidget);
      // Juan 5,000 − 2,000; Ana paid back (nothing owed); Home Credit
      // 12,000 − 1,500.
      expect(find.text('₱3,000.00'), findsWidgets);
      expect(find.text('₱10,500.00'), findsWidgets);
      expect(find.text('Due Dec 31, 2026 (in 40 days)'), findsOneWidget);
      expect(find.text('Overdue since Nov 15, 2026'), findsOneWidget);
      expect(find.text('Paid back'), findsOneWidget);
      // Debt accounts are not repeated as wallet cards.
      expect(find.byType(WalletCard), findsNWidgets(5));
      // Paid back against still owed, as the split (redesign v2 D6).
      final bars = tester.widgetList<SplitBar>(find.byType(SplitBar));
      expect(
        bars.map((b) => splitPerMille(b.first, b.second)),
        containsAll([400, 125, 1000]),
      );
    });

    testWidgets('without debts it explains them and offers to add one', (
      tester,
    ) async {
      await pump(tester, debts: false);
      expect(
        find.textContaining('Track who owes you and who you owe'),
        findsOneWidget,
      );
      await tap(tester, find.text('New debt'));
      expect(find.widgetWithText(AppBar, 'New debt'), findsOneWidget);
    });
  });

  group('new debt', () {
    testWidgets('lent through an account: the account pays it out', (
      tester,
    ) async {
      await pump(tester, debts: false);
      await tap(tester, find.text('New debt'));
      final add = find.widgetWithText(FilledButton, 'Add debt');
      expect(tester.widget<FilledButton>(add).onPressed, isNull);
      await tester.enterText(
        find.widgetWithText(TextField, 'Who owes you'),
        'Pedro',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Amount lent'),
        '2500',
      );
      await tester.pumpAndSettle();
      // The first spendable account is picked: Cash.
      expect(find.widgetWithText(DropdownMenu<String>, 'Cash'), findsOneWidget);
      await tap(tester, add);
      expect(find.text('Debt with Pedro added'), findsOneWidget);
      // Opens the new debt's page.
      expect(find.widgetWithText(AppBar, 'Pedro'), findsOneWidget);
      expect(find.text('₱0.00 of ₱2,500.00 paid back'), findsOneWidget);
      expect(find.text('Lent'), findsWidgets);
      final cash = await accountNamed('Cash');
      expect(cash.isSpendable, isTrue);
      final pedro = await accountNamed('Pedro');
      expect(pedro.kind, AccountKind.receivable);
      expect(pedro.isSpendable, isFalse);
    });

    testWidgets('v2 (D9): the amount is the hero; the name counts down late', (
      tester,
    ) async {
      await pump(tester, debts: false);
      await tap(tester, find.text('New debt'));
      final amount = tester.widget<AmountInput>(find.byType(AmountInput));
      expect(amount.plain, isTrue);
      expect(amount.label, 'Amount lent');
      // No "0/100" under an empty name; the counter shows near the limit.
      final name = find.widgetWithText(TextField, 'Who owes you');
      expect(find.textContaining('characters left'), findsNothing);
      await tester.enterText(name, 'P' * 95);
      await tester.pump();
      expect(find.text('5 characters left'), findsOneWidget);
    });

    testWidgets('owed from before, I owe, with rate, due date and notes', (
      tester,
    ) async {
      await pump(tester, debts: false);
      await tap(tester, find.text('New debt'));
      await tap(tester, find.text('I owe'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Who you owe'),
        'Mom',
      );
      await tap(tester, find.text('Owed from before'));
      expect(find.byType(DropdownMenu<String>), findsNothing);
      await tester.enterText(
        find.widgetWithText(TextField, 'Amount you owe now'),
        '8000',
      );
      final rate = find.widgetWithText(
        TextField,
        'Yearly interest rate (optional)',
      );
      await tester.enterText(rate, '1.234');
      await tester.pumpAndSettle();
      expect(
        find.text('Enter a rate up to 1000, with up to 2 decimals.'),
        findsOneWidget,
      );
      await tester.enterText(rate, '2.5');
      await tap(tester, find.text('Add a due date'));
      await tap(tester, find.text('OK'));
      expect(find.text('Due Nov 21, 2026'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Notes (optional)'),
        'For the laptop',
      );
      await tap(tester, find.widgetWithText(FilledButton, 'Add debt'));
      expect(find.widgetWithText(AppBar, 'Mom'), findsOneWidget);
      expect(find.text('You owe'), findsOneWidget);
      expect(find.text('Already owed'), findsOneWidget);
      expect(find.text('2.5 %'), findsOneWidget);
      expect(find.text('For the laptop'), findsOneWidget);
      expect(find.text('Due Nov 21, 2026 (today)'), findsOneWidget);
      final mom = await accountNamed('Mom');
      expect(mom.kind, AccountKind.loan);
    });

    testWidgets('a loan in the account form points to debts', (tester) async {
      await pump(tester, debts: false, location: '/accounts/new');
      await tap(tester, find.text('Loan'));
      await tap(tester, find.text('Add a debt instead'));
      expect(find.widgetWithText(AppBar, 'New debt'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Who you owe'), findsOneWidget);
    });
  });

  group('debt page', () {
    testWidgets('figures, details and history from the ledger', (tester) async {
      await pump(tester);
      await openDebt(tester, 'Juan');
      expect(find.text('Still owed'), findsOneWidget);
      expect(find.text('₱2,000.00 of ₱5,000.00 paid back'), findsOneWidget);
      expect(find.text('Interest received'), findsOneWidget);
      expect(find.text('₱100.00'), findsOneWidget);
      expect(find.text('Received'), findsOneWidget);
      expect(
        find.text('Sun, Nov 15 · GCash · + ₱100.00 interest · First half'),
        findsOneWidget,
      );
      expect(find.text('Lent'), findsWidgets);
      expect(find.text('Sun, Nov 1 · BPI Savings'), findsOneWidget);
    });

    testWidgets('the account page of a debt is the debt page', (tester) async {
      await pump(tester);
      final juan = await debtAccountId(app.db, debtIds['Juan']!);
      GoRouter.of(
        tester.element(find.byType(Scaffold).first),
      ).go('/accounts/$juan');
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Juan'), findsOneWidget);
      expect(find.text('Record money received'), findsOneWidget);
    });

    testWidgets('record a payment with interest; undo removes it', (
      tester,
    ) async {
      await pump(tester);
      await openDebt(tester, 'Home Credit');
      await tap(tester, find.text('Record payment'));
      expect(find.text('Pay back Home Credit'), findsOneWidget);
      expect(find.text('Still owed: ₱10,500.00'), findsOneWidget);
      expect(filled(tester, 'Record payment').onPressed, isNull);
      await tester.enterText(
        find.widgetWithText(TextField, 'Amount paid back'),
        '1500',
      );
      await tap(tester, find.text('Includes interest'));
      await tester.enterText(find.widgetWithText(TextField, 'Interest'), '250');
      await tester.pumpAndSettle();
      // The starter expense category for interest is picked.
      expect(
        find.widgetWithText(DropdownMenu<String>, 'Interest & Finance Charges'),
        findsOneWidget,
      );
      await tap(
        tester,
        find.widgetWithText(FilledButton, 'Record payment').last,
      );
      expect(find.text('₱1,500.00 paid to Home Credit'), findsOneWidget);
      var debt = await stateOf('Home Credit');
      expect(debt.outstanding, php(900000));
      expect(debt.interest, php(55000));
      expect(find.text('₱3,000.00 of ₱12,000.00 paid back'), findsOneWidget);
      await tap(tester, find.text('Undo'));
      debt = await stateOf('Home Credit');
      expect(debt.outstanding, php(1050000));
      expect(debt.interest, php(30000));
    });

    testWidgets('paying more than is owed warns first', (tester) async {
      await pump(tester);
      await openDebt(tester, 'Juan');
      await tap(tester, find.text('Record money received'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Amount received'),
        '3500',
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          "That's ₱500.00 more than is owed. The debt will show as overpaid.",
        ),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(FilledButton, 'Record anyway'),
        findsOneWidget,
      );
      // "Pay it all" fills in exactly what is owed: no warning.
      await tap(tester, find.text('Pay it all'));
      expect(find.textContaining('more than is owed'), findsNothing);
      await tap(
        tester,
        find.widgetWithText(FilledButton, 'Record payment').last,
      );
      expect(
        find.text('₱3,000.00 recorded. Juan is paid back!'),
        findsOneWidget,
      );
      expect((await stateOf('Juan')).outstanding, php(0));
      // Settled: the page offers to archive it.
      expect(find.textContaining('All paid back.'), findsOneWidget);
    });

    testWidgets('a payment opens for editing; undo puts it back', (
      tester,
    ) async {
      await pump(tester);
      await openDebt(tester, 'Juan');
      await tap(tester, find.text('Received'));
      expect(find.text('Edit payment'), findsOneWidget);
      // Owed before it: 3,000 now + the 2,000 being edited.
      expect(find.text('Still owed: ₱5,000.00'), findsOneWidget);
      expect(
        find.widgetWithText(SwitchListTile, 'Includes interest'),
        findsOne,
      );
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Amount received'),
        '2500',
      );
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.text('Payment saved'), findsOneWidget);
      expect((await stateOf('Juan')).outstanding, php(250000));
      await tap(tester, find.text('Undo'));
      final juan = await stateOf('Juan');
      expect(juan.outstanding, php(300000));
      expect(juan.interest, php(10000));
    });

    testWidgets('a payment can be deleted; undo restores it', (tester) async {
      await pump(tester);
      await openDebt(tester, 'Juan');
      await tap(tester, find.text('Received'));
      await tap(tester, find.text('Delete payment'));
      expect(find.text('Payment deleted'), findsOneWidget);
      expect((await stateOf('Juan')).outstanding, php(500000));
      await tap(tester, find.text('Undo'));
      expect((await stateOf('Juan')).outstanding, php(300000));
    });

    testWidgets('lend more through an account', (tester) async {
      await pump(tester);
      await openDebt(tester, 'Juan');
      await tap(tester, find.text('Lend more'));
      expect(find.text('Lend more to Juan'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Amount'), '700');
      await tester.pumpAndSettle();
      await tap(tester, find.widgetWithText(FilledButton, 'Lend'));
      expect(find.text('₱700.00 more lent to Juan'), findsOneWidget);
      final juan = await stateOf('Juan');
      expect(juan.principal, php(570000));
      expect(juan.outstanding, php(370000));
    });

    testWidgets('edit: the account is renamed with the debt', (tester) async {
      await pump(tester);
      await openDebt(tester, 'Home Credit');
      await tap(tester, find.byTooltip('Edit debt'));
      expect(find.widgetWithText(AppBar, 'Edit debt'), findsOneWidget);
      expect(find.text('Amount you owe now'), findsNothing);
      expect(
        find.widgetWithText(TextField, 'Yearly interest rate (optional)'),
        findsOneWidget,
      );
      expect(find.text('3.5'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Who you owe'),
        'Home Credit PH',
      );
      await tap(tester, find.byTooltip('Remove due date'));
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.widgetWithText(AppBar, 'Home Credit PH'), findsOneWidget);
      expect(find.text('₱10,500.00 still owed'), findsOneWidget);
      expect((await accountNamed('Home Credit PH')).kind, AccountKind.loan);
    });

    testWidgets('a paid-back debt is archived, and comes back', (tester) async {
      await pump(tester);
      await openDebt(tester, 'Ana');
      expect(find.textContaining('All paid back.'), findsOneWidget);
      await tap(tester, find.widgetWithText(TextButton, 'Archive'));
      expect(find.text('Debt with Ana archived'), findsOneWidget);
      expect(find.text('Owed to you · Archived'), findsOneWidget);
      expect(find.text('Record money received'), findsNothing);
      expect((await stateOf('Ana')).isArchived, isTrue);
      await tap(tester, find.byTooltip('Debt actions'));
      await tap(tester, find.text('Unarchive'));
      expect((await stateOf('Ana')).isArchived, isFalse);
    });

    testWidgets('a debt with history is archived instead of deleted', (
      tester,
    ) async {
      await pump(tester);
      await openDebt(tester, 'Juan');
      await tap(tester, find.byTooltip('Debt actions'));
      await tap(tester, find.text('Delete'));
      await tap(tester, find.widgetWithText(FilledButton, 'Delete'));
      expect(find.text('This debt has history'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, 'Archive'));
      expect((await stateOf('Juan')).isArchived, isTrue);
      // Archived debts sit with the archived accounts.
      await tap(tester, find.byTooltip('Back'));
      expect(find.text('Archived'), findsOneWidget);
      expect(find.text('Due Dec 31, 2026 (in 40 days)'), findsNothing);
    });
  });

  testWidgets('a reconciled payment is changed or deleted only after asking '
      '(M4.3b)', (tester) async {
    await pump(tester);
    // Juan's account reconciled: lent 5,000, received 2,000.
    const clock = SystemClock();
    final ids = UuidV7Generator(clock: clock);
    final ledgerRepo = LedgerRepository(app.db, clock: clock, ids: ids);
    final reconciliations = ReconciliationService(
      ReconciliationRepository(app.db, clock: clock, ids: ids),
      ledgerRepo,
      LedgerService(ledgerRepo),
    );
    final juan = await accountNamed('Juan');
    final rec = await reconciliations.start(
      app.profileId,
      accountId: juan.id,
      statementOn: sampleToday,
      statementBalance: php(300000),
      today: sampleToday,
    );
    final items = await reconciliations.items(app.profileId, rec);
    await reconciliations.setCleared(app.profileId, rec, [
      for (final i in items) i.entryId,
    ], cleared: true);
    await reconciliations.complete(app.profileId, rec);
    Future<bool> reopened() async =>
        (await reconciliations.find(app.profileId, rec)).isOpen;

    await openDebt(tester, 'Juan');
    await tap(tester, find.text('Received'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Amount received'),
      '2500',
    );
    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.text('This transaction is reconciled'), findsOneWidget);
    await tap(tester, find.text('Cancel'));
    // Still in the sheet, nothing saved, and it can be saved again.
    expect(find.text('Edit payment'), findsOneWidget);
    expect((await stateOf('Juan')).outstanding, php(300000));
    expect(filled(tester, 'Save').onPressed, isNotNull);

    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    await tap(tester, find.text('Save anyway'));
    expect(find.text('Payment saved'), findsOneWidget);
    expect((await stateOf('Juan')).outstanding, php(250000));
    expect(await reopened(), isTrue);

    // Reconciled again, then deleted.
    final again = await reconciliations.items(app.profileId, rec);
    await reconciliations.setCleared(app.profileId, rec, [
      for (final i in again) i.entryId,
    ], cleared: true);
    await reconciliations.complete(app.profileId, rec, adjust: true);
    expect(await reopened(), isFalse);
    await tap(tester, find.text('Received').first);
    // The "Payment saved" toast would cover the sheet's buttons.
    ScaffoldMessenger.of(
      tester.element(find.text('Edit payment')),
    ).removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tap(tester, find.text('Delete payment'));
    await tap(tester, find.text('Delete anyway'));
    expect(find.text('Payment deleted'), findsOneWidget);
    expect(await reopened(), isTrue);
  });
}
