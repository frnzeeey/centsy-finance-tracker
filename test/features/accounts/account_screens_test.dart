import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/onboarding/application/onboarding_service.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

const phone = Size(390, 1400);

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
}

/// The opening balance field (the first amount input of the form).
final openingField = find.descendant(
  of: find.byType(AmountInput).first,
  matching: find.byType(TextField),
);
