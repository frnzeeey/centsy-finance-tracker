import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/accounts/application/account_service.dart';
import 'package:centsy_finance_tracker/features/accounts/data/account_repository.dart';
import 'package:centsy_finance_tracker/features/exchange_rates/data/exchange_rate_repository.dart';
import 'package:centsy_finance_tracker/features/exchange_rates/presentation/exchange_rates_screen.dart';
import 'package:centsy_finance_tracker/features/exchange_rates/presentation/rate_label.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/activity_query_repository.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/live_view_models.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/view_models.dart';
import 'package:centsy_finance_tracker/features/transactions/presentation/transactions_screen.dart'
    show spentOn;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

const phone = Size(390, 1800);

Money usd(int minor) => Money(minor, Currencies.usd);
Money php(int minor) => Money(minor, Currencies.php);

ExchangeRateRepository ratesOf(SeededApp app) => ExchangeRateRepository(
  app.db,
  clock: sampleClock,
  ids: UuidV7Generator(clock: sampleClock),
);

/// The sample data plus a dollar account ("Dollar Wallet", $500).
Future<SeededApp> seeded() async {
  final app = await SeededApp.create();
  final ids = UuidV7Generator(clock: sampleClock);
  final ledgerRepo = LedgerRepository(app.db, clock: sampleClock, ids: ids);
  await AccountService(
    AccountRepository(app.db, clock: sampleClock, ids: ids),
    LedgerService(ledgerRepo),
    ledgerRepo,
  ).create(
    profileId: app.profileId,
    name: 'Dollar Wallet',
    kind: AccountKind.cash,
    currency: Currencies.usd,
    openedOn: CalendarDate(2026, 11, 1),
    openingBalance: usd(50000),
  );
  return app;
}

Future<SeededApp> pumpAt(
  WidgetTester tester,
  String location, {
  SeededApp? app,
}) async {
  tester.view
    ..physicalSize = phone
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final a = app ?? await seeded();
  addTearDown(a.db.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: appOverrides(a.db, location: location),
      child: const CentsyApp(),
    ),
  );
  await tester.pumpAndSettle();
  return a;
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<void> choose(WidgetTester tester, Finder menu, String entry) async {
  await tap(tester, menu);
  // The entry in the open menu, not a field showing the same text.
  await tap(tester, find.widgetWithText(MenuItemButton, entry).last);
}

/// The text field inside the [i]th amount input.
Finder amountField(int i) => find.descendant(
  of: find.byType(AmountInput).at(i),
  matching: find.byType(TextField),
);

Future<Activity> newest(SeededApp app) async =>
    (await ActivityQueryRepository(app.db).watchActivity(app.profileId).first)
        .firstWhere((a) => a.occurredOn == sampleToday);

void main() {
  group('account form (M4.4b)', () {
    testWidgets('a new account can hold another currency', (tester) async {
      final app = await pumpAt(tester, '/accounts');
      await tap(tester, find.widgetWithText(OutlinedButton, 'Add account'));
      expect(
        find.widgetWithText(DropdownMenu<Currency>, 'Currency'),
        findsOneWidget,
      );
      expect(find.text('Fixed once the account is created.'), findsOneWidget);
      await choose(
        tester,
        find.widgetWithText(DropdownMenu<Currency>, 'Currency'),
        'USD · US Dollar',
      );
      expect(find.textContaining('exchange rates you keep'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Name'),
        'Payoneer',
      );
      await tester.enterText(amountField(0), '120.50');
      await tap(tester, find.widgetWithText(FilledButton, 'Add account'));
      expect(find.text('Payoneer added'), findsOneWidget);

      final row = await (app.db.select(
        app.db.accountTable,
      )..where((a) => a.name.equals('Payoneer'))).getSingle();
      expect(row.currencyCode, 'USD');
      final opening = await ActivityQueryRepository(
        app.db,
      ).watchActivity(app.profileId, accountId: row.id).first;
      expect(
        opening.single.entries.firstWhere((e) => e.accountId == row.id).amount,
        usd(12050),
      );
    });
  });

  group('currency exchange in Add (M4.4b)', () {
    Future<void> fillExchange(WidgetTester tester) async {
      await choose(
        tester,
        find.widgetWithText(DropdownMenu<String>, 'From'),
        'Dollar Wallet',
      );
      await choose(
        tester,
        find.widgetWithText(DropdownMenu<String>, 'To'),
        'BPI Savings',
      );
      expect(find.text('Amount received'), findsOneWidget);
      await tester.enterText(amountField(0), '100');
      await tester.enterText(amountField(1), '5812.50');
      await tester.pump();
    }

    testWidgets('records the exchange and keeps its rate', (tester) async {
      final app = await pumpAt(tester, '/add?kind=transfer');
      await fillExchange(tester);
      expect(find.text('Amount sent'), findsOneWidget);
      expect(find.textContaining('Rate 1 USD = 58.125 PHP'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(
        find.text('Exchange saved. Rate kept: 1 USD = 58.125 PHP'),
        findsOneWidget,
      );

      final tx = await newest(app);
      expect(tx.type, TransactionType.fx);
      expect(listItemOf(tx).category, 'Currency exchange');
      expect(listItemOf(tx).amount, php(581250));
      final rate = (await ratesOf(app).all(app.profileId)).single;
      expect(rateLabel(rate.rate), '1 USD = 58.125 PHP');
      expect(rate.asOf, sampleToday);
    });

    testWidgets('with "Keep this rate" off, only the exchange is saved', (
      tester,
    ) async {
      final app = await pumpAt(tester, '/add?kind=transfer');
      await fillExchange(tester);
      await tap(tester, find.widgetWithText(SwitchListTile, 'Keep this rate'));
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.text('Exchange saved'), findsOneWidget);
      expect((await newest(app)).type, TransactionType.fx);
      expect(await ratesOf(app).all(app.profileId), isEmpty);
    });

    testWidgets('the amount received is required', (tester) async {
      final app = await pumpAt(tester, '/add?kind=transfer');
      await fillExchange(tester);
      await tester.enterText(amountField(1), '');
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.text('Enter the amount received'), findsOneWidget);
      expect(find.widgetWithText(AppBar, 'New transaction'), findsOneWidget);
      expect(await ratesOf(app).all(app.profileId), isEmpty);
    });

    testWidgets('a same-currency transfer is unchanged', (tester) async {
      await pumpAt(tester, '/add?kind=transfer');
      await choose(
        tester,
        find.widgetWithText(DropdownMenu<String>, 'To'),
        'BPI Savings',
      );
      expect(find.text('Amount received'), findsNothing);
      expect(find.text('Keep this rate'), findsNothing);
      expect(find.textContaining('Transfers move money'), findsOneWidget);
    });
  });

  group('exchange rates screen (M4.4b)', () {
    testWidgets('empty, then a typed rate is listed and in use', (
      tester,
    ) async {
      final app = await pumpAt(tester, exchangeRatesPath);
      expect(find.text('No rates yet'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, 'Add a rate'));
      // Defaults: the dollar account's currency, in the main currency.
      expect(find.text('1 USD = this many PHP'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Rate'), '0');
      await tap(tester, find.text('Save rate'));
      expect(find.text('Enter a rate above zero, like 58.125'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Rate'), '58.10');
      await tap(tester, find.text('Save rate'));

      expect(find.text('Rate saved: 1 USD = 58.1 PHP'), findsOneWidget);
      expect(find.text('USD and PHP'), findsOneWidget);
      expect(find.text('1 USD = 58.1 PHP'), findsOneWidget);
      expect(find.textContaining('In use since'), findsOneWidget);
      expect(
        (await ratesOf(app).all(app.profileId)).single.rate.rateText,
        '58.1',
      );
    });

    testWidgets('the same two currencies are refused', (tester) async {
      await pumpAt(tester, exchangeRatesPath);
      await tap(tester, find.widgetWithText(FilledButton, 'Add a rate'));
      await choose(
        tester,
        find.widgetWithText(DropdownMenu<Currency>, '1 unit of'),
        'PHP · Philippine Peso',
      );
      await tester.enterText(find.widgetWithText(TextField, 'Rate'), '1');
      await tap(tester, find.text('Save rate'));
      expect(find.text('Choose two different currencies'), findsOneWidget);
    });

    testWidgets('deleting a rate can be undone', (tester) async {
      final app = await seeded();
      await ratesOf(app).save(
        app.profileId,
        ExchangeRate.parse(Currencies.usd, Currencies.php, '57'),
        asOf: CalendarDate(2026, 11, 1),
        today: sampleToday,
      );
      await ratesOf(app).save(
        app.profileId,
        ExchangeRate.parse(Currencies.usd, Currencies.php, '58'),
        asOf: sampleToday,
        today: sampleToday,
      );
      await pumpAt(tester, exchangeRatesPath, app: app);
      expect(find.textContaining('In use since'), findsOneWidget);
      expect(find.textContaining('From Nov 1'), findsOneWidget);

      await tap(tester, find.byTooltip(RegExp('^Delete the rate of Nov 1')));
      expect(find.text('1 USD = 57 PHP'), findsNothing);
      expect(await ratesOf(app).all(app.profileId), hasLength(1));
      await tap(tester, find.text('Undo'));
      expect(find.text('1 USD = 57 PHP'), findsOneWidget);
      expect(await ratesOf(app).all(app.profileId), hasLength(2));
    });

    testWidgets('Settings links to the rates', (tester) async {
      await pumpAt(tester, '/settings');
      expect(find.text('None yet'), findsOneWidget);
      await tap(tester, find.text('Exchange rates'));
      expect(find.widgetWithText(AppBar, 'Exchange rates'), findsOneWidget);
    });
  });

  group('other currencies on existing screens (M4.4b)', () {
    testWidgets('Accounts: a dollar account is listed under the total until '
        'a rate, then counted in it', (tester) async {
      final app = await seeded();
      await pumpAt(tester, '/accounts', app: app);
      expect(find.text('Dollar Wallet'), findsOneWidget);
      expect(find.text('Plus \$500.00 (no exchange rate yet)'), findsOneWidget);
      final before = tester.widget<MoneyText>(find.byType(MoneyText).first);

      await ratesOf(app).save(
        app.profileId,
        ExchangeRate.parse(Currencies.usd, Currencies.php, '58'),
        asOf: sampleToday,
        today: sampleToday,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('no exchange rate yet'), findsNothing);
      final after = tester.widget<MoneyText>(find.byType(MoneyText).first);
      // $500 × 58 = ₱29,000.
      expect(after.amount - before.amount, php(2900000));
    });

    test('a day spent in two currencies has a total for each', () {
      TransactionListItem item(String id, TxKind kind, Money amount) =>
          TransactionListItem(
            id: id,
            date: sampleToday,
            title: id,
            category: 'Food',
            categoryIcon: 'restaurant',
            account: 'Cash',
            amount: amount,
            kind: kind,
          );
      expect(
        spentOn(sampleToday, [
          item('a', TxKind.expense, php(10000)),
          item('b', TxKind.expense, usd(1500)),
          item('c', TxKind.refund, usd(500)),
          item('d', TxKind.income, php(99900)),
        ]),
        [php(10000), usd(1000)],
      );
    });
  });

  group('rateGroupsOf', () {
    StoredRate stored(String id, Currency b, Currency q, String text, int d) =>
        StoredRate(
          id: id,
          rate: ExchangeRate.parse(b, q, text),
          asOf: CalendarDate(2026, 11, d),
        );

    test('a rate and its inverse are one pair, newest first', () {
      final groups = rateGroupsOf([
        stored('a', Currencies.usd, Currencies.php, '57', 1),
        stored('b', Currencies.php, Currencies.usd, '0.0172', 9),
        stored('c', Currencies.eur, Currencies.php, '63', 5),
      ]);
      expect(groups.map((g) => g.title), ['EUR and PHP', 'PHP and USD']);
      expect(groups[1].rates.map((r) => r.id), ['b', 'a']);
    });
  });

  test('rateLabel reads an inverted rate from its quote', () {
    final rate = ExchangeRate.parse(Currencies.usd, Currencies.php, '58');
    expect(rateLabel(rate), '1 USD = 58 PHP');
    expect(rate.inverse.base, Currencies.php);
    expect(rateLabel(rate.inverse), '1 USD = 58 PHP');
  });
}
