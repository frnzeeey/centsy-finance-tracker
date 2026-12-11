import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';
import 'package:centsy_finance_tracker/features/onboarding/application/onboarding_service.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/providers.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

const phone = Size(390, 1400);

Future<SeededApp> pumpAt(
  WidgetTester tester,
  String location, {
  EntitlementService? entitlements,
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
        if (entitlements != null)
          entitlementServiceProvider.overrideWithValue(entitlements),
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

Future<void> menu(WidgetTester tester, String item) async {
  await tap(tester, find.byIcon(Symbols.more_vert_rounded));
  await tap(tester, find.text(item).last);
}

void main() {
  baseCurrencyTests();
  testWidgets('add an account with an opening balance', (tester) async {
    await pumpAt(tester, '/accounts');
    await tap(tester, find.widgetWithText(OutlinedButton, 'Add account'));
    expect(find.widgetWithText(AppBar, 'New account'), findsOneWidget);

    await tap(tester, find.widgetWithText(CategoryTile, 'Savings'));
    await tester.enterText(find.byType(TextField).first, 'Emergency fund');
    await tester.enterText(openingField, '10000');
    await tap(tester, find.widgetWithText(FilledButton, 'Add account'));

    expect(find.widgetWithText(AppBar, 'Accounts'), findsOneWidget);
    final card = find.widgetWithText(WalletCard, 'Emergency fund');
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('₱10,000.00')),
      findsOneWidget,
    );
    expect(find.text('Emergency fund added'), findsOneWidget);
  });

  testWidgets('credit cards ask for a limit and due day', (tester) async {
    await pumpAt(tester, '/accounts');
    await tap(tester, find.widgetWithText(OutlinedButton, 'Add account'));
    expect(find.text('Credit limit (optional)'), findsNothing);
    await tap(tester, find.widgetWithText(CategoryTile, 'Credit card'));
    expect(find.text('Credit limit (optional)'), findsOneWidget);
    expect(find.text('Amount you owe now'), findsOneWidget);
    expect(find.text('Payment due day (optional)'), findsOneWidget);
  });

  testWidgets('a name is required', (tester) async {
    await pumpAt(tester, '/accounts');
    await tap(tester, find.widgetWithText(OutlinedButton, 'Add account'));
    await tester.enterText(find.byType(TextField).first, ' ');
    await tap(tester, find.widgetWithText(FilledButton, 'Add account'));
    expect(find.text('Give the account a name'), findsOneWidget);
  });

  testWidgets('edit renames; type and currency stay fixed', (tester) async {
    await pumpAt(tester, '/accounts/{maya}');
    await menu(tester, 'Edit');
    expect(find.widgetWithText(AppBar, 'Edit account'), findsOneWidget);
    expect(find.textContaining('fixed once created'), findsOneWidget);
    expect(find.byType(CategoryTile), findsNothing, reason: 'no type picker');
    await tester.enterText(find.byType(TextField).first, 'Maya Savings');
    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.widgetWithText(AppBar, 'Maya Savings'), findsOneWidget);
  });

  testWidgets('archive moves an account to Archived; undo brings it back', (
    tester,
  ) async {
    await pumpAt(tester, '/accounts/{maya}');
    await menu(tester, 'Archive');
    expect(find.text('Maya archived'), findsOneWidget);
    await tap(tester, find.text('Undo'));
    await menu(tester, 'Archive');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Archived'), findsOneWidget);
    final archived = tester.getRect(find.text('Archived'));
    final maya = tester.getRect(find.widgetWithText(WalletCard, 'Maya'));
    expect(maya.top, greaterThan(archived.top), reason: 'listed under it');
  });

  group('the plan\'s account limit (M6.1)', () {
    const strict = EntitlementService(enforcesLimits: true);

    Future<void> addAccount(
      WidgetTester tester,
      String kind,
      String name,
    ) async {
      // The last toast covers the Save bar until it goes (Known issues).
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tap(tester, find.widgetWithText(OutlinedButton, 'Add account'));
      await tap(tester, find.widgetWithText(CategoryTile, kind));
      await tester.enterText(find.byType(TextField).first, name);
      await tap(tester, find.widgetWithText(FilledButton, 'Add account'));
    }

    testWidgets('the counter shows what counts before the limit is hit', (
      tester,
    ) async {
      // Cash, GCash, Maya and BPI Savings count; the credit card doesn't.
      await pumpAt(tester, '/accounts');
      expect(find.text('4 of 5 free accounts'), findsOneWidget);
      expect(find.text("Cards, loans and debts don't count."), findsOneWidget);
      await addAccount(tester, 'Savings', 'Emergency fund');
      expect(find.text('5 of 5 free accounts'), findsOneWidget);
      expect(
        find.text(
          "Archive an account to free a slot. Cards, loans and debts don't "
          'count.',
        ),
        findsOneWidget,
      );
      // Not enforced until Pro can be bought: a 6th is added and counted.
      await addAccount(tester, 'Savings', 'Travel');
      expect(find.text('6 accounts'), findsOneWidget);
      expect(
        find.text('The free plan includes 5. Extra accounts keep working.'),
        findsOneWidget,
      );
    });

    testWidgets('enforced: a 6th is refused with a reason; a card is not', (
      tester,
    ) async {
      await pumpAt(tester, '/accounts', entitlements: strict);
      await addAccount(tester, 'Savings', 'Emergency fund');
      await addAccount(tester, 'Savings', 'Travel');
      expect(
        find.text(
          'The free plan includes 5 accounts you spend or save from. Cards, '
          "loans and debts don't count. Archive an account first.",
        ),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(AppBar, 'New account'),
        findsOneWidget,
        reason: 'the form stays, nothing lost',
      );
      // What Pro adds, over the form (M6.5); Not now leaves the form as typed.
      expect(find.text('Centsy Pro'), findsOneWidget);
      await tap(tester, find.text('Not now'));
      expect(find.text('Centsy Pro'), findsNothing);
      expect(find.text('Travel'), findsOneWidget);
      await tap(tester, find.byTooltip('Close'));
      expect(find.widgetWithText(WalletCard, 'Travel'), findsNothing);
      await addAccount(tester, 'Credit card', 'Metrobank Card');
      expect(find.widgetWithText(WalletCard, 'Metrobank Card'), findsOneWidget);
      expect(find.text('5 of 5 free accounts'), findsOneWidget);
    });

    testWidgets('enforced: unarchiving into a full plan is refused', (
      tester,
    ) async {
      await pumpAt(tester, '/accounts/{maya}', entitlements: strict);
      await menu(tester, 'Archive');
      await tester.pageBack();
      await tester.pumpAndSettle();
      await addAccount(tester, 'Savings', 'Emergency fund');
      await addAccount(tester, 'Savings', 'Travel');
      // Maya's slot is taken again.
      expect(find.text('5 of 5 free accounts'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tap(tester, find.widgetWithText(WalletCard, 'Maya'));
      await menu(tester, 'Unarchive');
      expect(
        find.textContaining('The free plan includes 5 accounts'),
        findsOneWidget,
      );
      expect(find.text('Centsy Pro'), findsOneWidget);
      await tap(tester, find.text('Not now'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Archived'), findsOneWidget, reason: 'still archived');
    });
  });

  testWidgets('an account with history cannot be deleted: archive offered', (
    tester,
  ) async {
    await pumpAt(tester, '/accounts/{cash}');
    await menu(tester, 'Delete');
    expect(find.text('Cash has history'), findsOneWidget);
    await tap(tester, find.widgetWithText(FilledButton, 'Archive'));
    expect(find.text('Cash archived'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Cash'), findsOneWidget);
  });

  testWidgets('an unused account can be deleted after confirming', (
    tester,
  ) async {
    await pumpAt(tester, '/accounts');
    await tap(tester, find.widgetWithText(OutlinedButton, 'Add account'));
    await tester.enterText(find.byType(TextField).first, 'Spare wallet');
    await tap(tester, find.widgetWithText(FilledButton, 'Add account'));
    await tap(tester, find.widgetWithText(WalletCard, 'Spare wallet'));

    await menu(tester, 'Delete');
    expect(find.text('Delete Spare wallet?'), findsOneWidget);
    await tap(tester, find.widgetWithText(FilledButton, 'Delete'));
    expect(find.widgetWithText(AppBar, 'Accounts'), findsOneWidget);
    expect(find.widgetWithText(WalletCard, 'Spare wallet'), findsNothing);
    expect(find.text('Spare wallet deleted'), findsOneWidget);
  });
}

/// A profile set up in US dollars: new accounts must be in dollars too, not
/// the app's default currency.
void baseCurrencyTests() {
  testWidgets('new accounts use the profile base currency', (tester) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = emptyDatabase();
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: appOverrides(db, location: '/accounts/new'),
    );
    addTearDown(container.dispose);
    await container.read(databaseProvider.future);
    await container
        .read(onboardingServiceProvider)
        .complete(
          const OnboardingChoices(currency: Currencies.usd),
          today: sampleToday,
        );
    container.invalidate(sessionProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CentsyApp()),
    );
    await tester.pumpAndSettle();

    await tap(tester, find.widgetWithText(CategoryTile, 'Savings'));
    await tester.enterText(find.byType(TextField).first, 'Dollar savings');
    await tester.enterText(openingField, '100');
    await tap(tester, find.widgetWithText(FilledButton, 'Add account'));

    final accounts = await container
        .listen(accountStatesProvider.future, (_, _) {})
        .read();
    final saved = accounts.singleWhere((a) => a.row.name == 'Dollar savings');
    expect(saved.currency, Currencies.usd);
    expect(saved.displayBalance, Money(10000, Currencies.usd));
  });

  // M7.5: a register row's caption "bal." was read as "bal".
  for (final (account, spoken) in [
    ('gcash', 'balance after'),
    ('bdo-card', 'owed after'),
  ]) {
    testWidgets('register rows say "$spoken" to screen readers', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      tester.view
        ..physicalSize = phone
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = await SeededApp.create();
      addTearDown(app.db.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: appOverrides(
            app.db,
            location: app.location('/accounts/{$account}'),
          ),
          child: const CentsyApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp('$spoken\\W+[0-9,.]+ Philippine Peso')),
        findsWidgets,
      );
      expect(find.bySemanticsLabel(RegExp(r'\bbal\.')), findsNothing);
      semantics.dispose();
    });
  }

  testWidgets('a long register shows the newest days first and loads '
      'earlier ones on request (M7.3)', (tester) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = await SeededApp.create();
    addTearDown(app.db.close);
    // 200 older expenses on GCash, one a day, oldest "Bulk 199".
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
          accountId: app.accountIds['gcash']!,
          lines: [CategoryLine(food, Money(100, Currencies.php))],
          occurredOn: CalendarDate.today(
            DateTime(2026, 5).subtract(Duration(days: i)),
          ),
          payee: 'Bulk $i',
        ),
      );
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: appOverrides(
          app.db,
          location: app.location('/accounts/{gcash}'),
        ),
        child: const CentsyApp(),
      ),
    );
    await tester.pumpAndSettle();

    final earlier = find.text('Show earlier transactions');
    expect(find.text('Bulk 0'), findsOneWidget);
    expect(find.text('Bulk 199'), findsNothing);
    expect(earlier, findsOneWidget);
    final firstPage = tester.widgetList(find.byType(TransactionRow)).length;
    expect(firstPage, lessThan(200));

    await tap(tester, earlier);
    expect(find.text('Bulk 199'), findsOneWidget);
    expect(find.text('Bulk 0'), findsOneWidget, reason: 'kept on screen');
    expect(earlier, findsNothing);
    expect(
      tester.widgetList(find.byType(TransactionRow)).length,
      greaterThan(firstPage),
    );
  });
}

/// The opening balance field (the first amount input of the form).
final openingField = find.descendant(
  of: find.byType(AmountInput).first,
  matching: find.byType(TextField),
);
