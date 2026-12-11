import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/app/startup_screens.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/database_exceptions.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/categories/domain/default_categories.dart';
import 'package:centsy_finance_tracker/features/dashboard/presentation/dashboard_screen.dart';
import 'package:centsy_finance_tracker/features/ledger/data/activity_query_repository.dart';
import 'package:centsy_finance_tracker/features/onboarding/presentation/onboarding_screen.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:flutter/rendering.dart' show SemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/activatable_buttons_guideline.dart';
import '../../support/app_harness.dart';

const phone = Size(390, 1100);

Future<CentsyDatabase> pumpFirstRun(WidgetTester tester) async {
  tester.view
    ..physicalSize = phone
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = emptyDatabase();
  addTearDown(db.close);
  await tester.pumpWidget(
    ProviderScope(overrides: appOverrides(db), child: const CentsyApp()),
  );
  await tester.pumpAndSettle();
  return db;
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Future<List<AccountState>> accountsIn(CentsyDatabase db) async {
  final profile = (await db.select(db.profileTable).getSingle()).id;
  return ActivityQueryRepository(db).watchAccounts(profile).first;
}

void main() {
  testWidgets('first run shows onboarding, not the app', (tester) async {
    await pumpFirstRun(tester);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Know your money. Own your future.'), findsOneWidget);
    expect(find.text('Step 1 of 3'), findsOneWidget);
    expect(find.byType(DashboardScreen), findsNothing);
  });

  testWidgets('full path: currency, first account with balance, categories', (
    tester,
  ) async {
    final db = await pumpFirstRun(tester);
    await tap(tester, find.widgetWithText(FilledButton, 'Continue'));

    expect(find.text('Your first account'), findsOneWidget);
    await tap(tester, find.widgetWithText(CategoryTile, 'E-wallet'));
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      'E-wallet',
      reason: 'name follows the type until typed',
    );
    await tester.enterText(find.byType(TextField).first, 'GCash');
    await tester.enterText(find.byType(TextField).last, '1234.50');
    await tap(tester, find.widgetWithText(FilledButton, 'Continue'));

    expect(find.text('Starter categories'), findsOneWidget);
    await tap(tester, find.widgetWithText(FilterChip, 'Travel'));
    // Selected and unselected look different, not by fill alone.
    final travel = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Travel'),
    );
    final food = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Food'),
    );
    expect(travel.selected, isFalse);
    expect(travel.side, isNot(BorderSide.none), reason: 'outlined');
    expect(food.selected && (food.showCheckmark ?? false), isTrue);
    await tap(tester, find.widgetWithText(FilledButton, 'Continue'));

    expect(find.text("You're all set"), findsOneWidget);
    expect(find.textContaining('GCash is ready in PHP'), findsOneWidget);
    await tap(
      tester,
      find.widgetWithText(OutlinedButton, 'Go to the dashboard'),
    );

    expect(find.byType(DashboardScreen), findsOneWidget);
    final accounts = await accountsIn(db);
    expect(accounts, hasLength(1));
    expect(accounts.single.row.name, 'GCash');
    expect(accounts.single.kind, AccountKind.ewallet);
    expect(accounts.single.displayBalance, Money(123450, Currencies.php));
    final names = {
      for (final c in await db.select(db.categoryTable).get()) c.name,
    };
    expect(names, isNot(contains('Travel')));
    expect(names, containsAll(['Food', 'Salary', 'Opening Balances']));
    expect(
      await SettingsRepository(
        db,
        clock: const SystemClock(),
      ).read(SettingKeys.onboardingComplete),
      'true',
    );
  });

  testWidgets('a screen reader can choose the account type: every button '
      'on each step activates (M7.5, found with TalkBack)', (tester) async {
    final semantics = tester.ensureSemantics();
    final db = await pumpFirstRun(tester);
    await expectLater(tester, meetsGuideline(activatableButtonsGuideline));
    await tap(tester, find.widgetWithText(FilledButton, 'Continue'));
    await expectLater(tester, meetsGuideline(activatableButtonsGuideline));
    // TalkBack's double-tap on the tile: a tap action, no touch.
    final ewallet = tester.getSemantics(find.bySemanticsLabel('E-wallet'));
    ewallet.owner!.performAction(ewallet.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CategoryTile>(find.widgetWithText(CategoryTile, 'E-wallet'))
          .selected,
      isTrue,
    );
    await tap(tester, find.widgetWithText(FilledButton, 'Continue'));
    await expectLater(tester, meetsGuideline(activatableButtonsGuideline));
    await tap(tester, find.widgetWithText(FilledButton, 'Continue'));
    await tap(
      tester,
      find.widgetWithText(OutlinedButton, 'Go to the dashboard'),
    );
    expect((await accountsIn(db)).single.kind, AccountKind.ewallet);
    semantics.dispose();
  });

  testWidgets('skip setup: PHP, a Cash wallet, every starter category', (
    tester,
  ) async {
    final db = await pumpFirstRun(tester);
    await tap(tester, find.text('Skip setup'));
    expect(find.byType(DashboardScreen), findsOneWidget);
    final accounts = await accountsIn(db);
    expect(accounts.single.row.name, 'Cash');
    expect(accounts.single.displayBalance, Money.zero(Currencies.php));
    final top = await (db.select(
      db.categoryTable,
    )..where((c) => c.parentId.isNull() & c.systemKey.isNull())).get();
    expect(
      top,
      hasLength(
        DefaultCategories.expense.length + DefaultCategories.income.length,
      ),
    );
  });

  testWidgets('the account name is required; back returns a step', (
    tester,
  ) async {
    await pumpFirstRun(tester);
    await tap(tester, find.widgetWithText(FilledButton, 'Continue'));
    await tester.enterText(find.byType(TextField).first, '   ');
    await tap(tester, find.widgetWithText(FilledButton, 'Continue'));
    expect(find.text('Give the account a name'), findsOneWidget);
    expect(find.text('Your first account'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 3'), findsOneWidget);
  });

  testWidgets('"Add your first transaction" opens Add after setup', (
    tester,
  ) async {
    await pumpFirstRun(tester);
    await tap(tester, find.widgetWithText(FilledButton, 'Continue'));
    await tap(tester, find.text('Skip (start with a Cash wallet)'));
    await tap(tester, find.text('Skip (keep them all)'));
    await tap(
      tester,
      find.widgetWithText(FilledButton, 'Add your first transaction'),
    );
    expect(find.widgetWithText(AppBar, 'New transaction'), findsOneWidget);
  });

  testWidgets('a finished setup skips onboarding on the next start', (
    tester,
  ) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = await SeededApp.create();
    addTearDown(app.db.close);
    await tester.pumpWidget(
      ProviderScope(overrides: appOverrides(app.db), child: const CentsyApp()),
    );
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  group('startup errors', () {
    testWidgets('explain what happened, never delete, and retry', (
      tester,
    ) async {
      var attempts = 0;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWith((ref) async {
              attempts++;
              throw const DatabaseKeyMissingException('centsy.db');
            }),
          ],
          child: const CentsyApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(StartupErrorScreen), findsOneWidget);
      expect(find.text('Your data is locked'), findsOneWidget);
      expect(find.textContaining('has not been deleted'), findsOneWidget);
      await tap(tester, find.text('Try again'));
      expect(attempts, 2);
    });

    test('every open failure says nothing was deleted or changed', () {
      for (final e in <Object>[
        const DatabaseKeyMissingException('f'),
        const DatabaseKeyMismatchException(),
        const DatabaseNewerThanAppException(2, 1),
        const DatabaseCorruptException(),
        const DatabaseEncryptionUnavailableException(),
        StateError('anything else'),
      ]) {
        final (_, title, message) = StartupErrorScreen.describe(e);
        expect(title, isNotEmpty);
        expect(
          message,
          anyOf(contains('not been deleted'), contains('Nothing has been')),
          reason: '$e',
        );
      }
    });
  });
}
