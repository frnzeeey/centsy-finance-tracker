import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';
import 'package:centsy_finance_tracker/features/recurring/data/recurring_repository.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_recurring.dart';

const phone = Size(390, 1800);

void main() {
  late SeededApp app;
  late Map<String, String> ids;

  Future<void> pump(
    WidgetTester tester, {
    String location = '/recurring',
    bool seed = true,
    bool autoDue = false,
    bool enforce = false,
    Future<void> Function()? before,
  }) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    app = await SeededApp.create();
    ids = seed ? await seedSampleRecurring(app, autoDue: autoDue) : {};
    await before?.call();
    final container = ProviderContainer(
      overrides: [
        ...appOverrides(
          app.db,
          // {Name} is a recurring template; other placeholders are sample ids.
          location: app.location(
            location.replaceAllMapped(
              RegExp(r'\{([^}]+)\}'),
              (m) => ids[m[1]] ?? m[0]!,
            ),
          ),
        ),
        if (enforce)
          entitlementServiceProvider.overrideWithValue(
            const EntitlementService(enforcesLimits: true),
          ),
      ],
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

  /// A status: on a list row's second line, as a section title or on the
  /// details' hero.
  Finder status(String text) => find.text(text);

  /// What template [name]'s list row shows.
  Finder inRow(String name, String text) => find.descendant(
    of: find
        .ancestor(of: find.text(name), matching: find.byType(InkWell))
        .first,
    matching: find.text(text),
  );

  Future<void> tap(WidgetTester tester, Finder f) async {
    await reveal(tester, f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String item) async {
    await tap(tester, find.byTooltip('More actions'));
    await tap(tester, find.text(item).last);
  }

  /// Live transactions recorded by template [name]: (amount, date).
  Future<List<(int, String)>> recorded(String name) async {
    final rows = await app.db
        .customSelect(
          'SELECT t.occurred_on AS d, '
          '(SELECT max(abs(e.amount_minor)) FROM ledger_entries e '
          'WHERE e.transaction_id = t.id) AS a '
          'FROM transactions t WHERE t.recurring_template_id = ? '
          'AND t.deleted_at IS NULL ORDER BY t.occurred_on',
          variables: [Variable.withString(ids[name]!)],
        )
        .get();
    return [for (final r in rows) (r.read<int>('a'), r.read<String>('d'))];
  }

  RecurringRepository repository() {
    final clock = FixedClock(1764000000000);
    final idGen = UuidV7Generator(clock: clock);
    return RecurringRepository(
      app.db,
      LedgerRepository(app.db, clock: clock, ids: idGen),
      clock: clock,
      ids: idGen,
    );
  }

  testWidgets('lists them by what they need, with the plan counter', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('3 of 3 free recurring items'), findsOneWidget);
    expect(find.text('Pause or delete one to free a slot.'), findsOneWidget);
    expect(find.text('Due'), findsOneWidget);
    expect(find.text('Coming up'), findsOneWidget);
    expect(status('Paused'), findsNWidgets(2)); // section and status
    // Two lines a row: name and amount, then the status and the account
    // (the schedule is on the details).
    expect(inRow('Rent', 'Due Nov 20 · yesterday'), findsOneWidget);
    expect(inRow('Rent', 'BPI Savings'), findsOneWidget);
    expect(status('Records Nov 25 · in 4 days'), findsOneWidget);
    expect(status('Records Nov 30 · in 9 days'), findsOneWidget);
    expect(inRow('Gym', 'Cash'), findsOneWidget);
    expect(find.textContaining('Monthly on'), findsNothing);
    // Only the due one offers Record and Skip.
    expect(find.bySemanticsLabel('Record Rent'), findsOneWidget);
    expect(find.bySemanticsLabel('Skip Rent'), findsOneWidget);
    expect(find.bySemanticsLabel('Record Salary'), findsNothing);
    // Nothing was recorded at start: no automatic one is due.
    expect(await recorded('PLDT Fibr'), isEmpty);
  });

  testWidgets('record a due one for another amount; undo puts it back', (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, find.bySemanticsLabel('Record Rent'));
    expect(find.text('Record Rent'), findsOneWidget);
    expect(find.text('Due Nov 20, 2026 · BPI Savings'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '8200');
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(FilledButton, 'Record').last);
    expect(find.text('Rent recorded'), findsOneWidget);
    // Recorded on its due date (the past), for the amount entered.
    expect(await recorded('Rent'), [(820000, '2026-11-20')]);
    expect(status('Due Dec 20 · in 29 days'), findsOneWidget);
    expect(find.text('Due'), findsNothing);

    await tap(tester, find.text('Undo'));
    expect(await recorded('Rent'), isEmpty);
    expect(status('Due Nov 20 · yesterday'), findsOneWidget);
    // Recording again after the undo works (the occurrence is revived).
    await tap(tester, find.bySemanticsLabel('Record Rent'));
    await tap(tester, find.widgetWithText(FilledButton, 'Record').last);
    expect(await recorded('Rent'), [(800000, '2026-11-20')]);
  });

  testWidgets('skip moves to the next date and records nothing; undo', (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, find.bySemanticsLabel('Skip Rent'));
    expect(find.text('Skipped Rent for Nov 20'), findsOneWidget);
    expect(status('Due Dec 20 · in 29 days'), findsOneWidget);
    expect(await recorded('Rent'), isEmpty);
    await tap(tester, find.text('Undo'));
    expect(status('Due Nov 20 · yesterday'), findsOneWidget);
  });

  testWidgets('a new user adds a weekly transfer; undo removes it', (
    tester,
  ) async {
    await pump(tester, seed: false);
    expect(find.text('Bills and income on repeat'), findsOneWidget);
    expect(
      find.textContaining('Free includes 3 active items.'),
      findsOneWidget,
    );
    await tap(tester, find.text('Add recurring'));
    expect(find.text('New recurring'), findsOneWidget);
    await tap(tester, find.text('Transfer'));
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Savings');
    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '1000');
    // Saving without a destination says what is missing.
    await tap(tester, find.widgetWithText(FilledButton, 'Add recurring'));
    expect(find.text('Choose where the money goes'), findsOneWidget);
    await tap(tester, find.widgetWithText(DropdownMenu<String>, 'To'));
    await tap(tester, find.text('BPI Savings').last);
    await tap(tester, find.text('Weekly'));
    // Nov 21, 2026 is a Saturday: the start's weekday is chosen.
    final sat = find.widgetWithText(FilterChip, 'Sat');
    expect(tester.widget<FilterChip>(sat).selected, isTrue);
    expect(tester.widget<FilterChip>(sat).onSelected, isNull);
    await tap(tester, find.widgetWithText(FilterChip, 'Mon'));
    expect(
      find.text('Weekly on Mon, Sat. Next: Nov 21, Nov 23, Nov 28'),
      findsOneWidget,
    );
    await tap(tester, find.byTooltip('More apart'));
    expect(
      find.text('Every 2 weeks on Mon, Sat. Next: Nov 21, Nov 30, Dec 5'),
      findsOneWidget,
    );
    // The date buttons' spoken names (M7.5: they read "Set an end ends").
    final semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Change start date'), findsOneWidget);
    expect(find.bySemanticsLabel('Set an end date'), findsOneWidget);
    semantics.dispose();
    await tap(tester, find.widgetWithText(FilledButton, 'Add recurring'));
    expect(find.text('Savings added'), findsOneWidget);
    expect(find.text('1 of 3 free recurring items'), findsOneWidget);
    expect(status('Due today'), findsOneWidget);
    await tap(tester, find.text('Undo'));
    expect(find.text('Bills and income on repeat'), findsOneWidget);
  });

  testWidgets('automatic ones due are recorded when the app starts', (
    tester,
  ) async {
    await pump(tester, autoDue: true);
    expect(find.text('1 recurring transaction recorded'), findsOneWidget);
    expect(await recorded('Netflix'), [(54900, '2026-11-21')]);
    expect(status('Records Dec 21 · in 30 days'), findsOneWidget);
    // The toast's action opens Transactions.
    await tap(tester, find.text('See'));
    expect(titledAppBar('Activity'), findsOneWidget);
  });

  testWidgets('one that cannot record says what to fix; the rest record', (
    tester,
  ) async {
    await pump(
      tester,
      autoDue: true,
      before: () => app.db.customStatement(
        "UPDATE categories SET deleted_at = 1 WHERE name = 'Entertainment'",
      ),
    );
    expect(
      find.text("Couldn't record Netflix: an account or category was deleted"),
      findsOneWidget,
    );
    expect(await recorded('Netflix'), isEmpty);
    expect(
      find.text('Needs a fix: its account or category was deleted'),
      findsOneWidget,
    );
    await tap(tester, find.text('Netflix'));
    expect(
      find.text(
        'Its account or category was deleted. Edit it to choose another.',
      ),
      findsOneWidget,
    );
    // Recording is not offered until it is fixed.
    expect(find.widgetWithText(FilledButton, 'Record'), findsNothing);
  });

  testWidgets('coming back to the app records what came due meanwhile', (
    tester,
  ) async {
    await pump(tester);
    // Another window (or a day passing) leaves an automatic one due.
    final id = await repository().create(
      app.profileId,
      RecurringInput(
        name: 'Spotify',
        type: TransactionType.expense,
        accountId: app.accountIds['bdo-card']!,
        categoryId: (await (app.db.select(
          app.db.categoryTable,
        )..where((c) => c.name.equals('Entertainment'))).getSingle()).id,
        amount: Money(14900, Currencies.php),
        rule: RecurrenceRule.monthly(day: 15),
        startsOn: CalendarDate(2026, 1, 1),
        autoPost: true,
      ),
      today: CalendarDate(2026, 11, 1),
    );
    ids['Spotify'] = id;
    await tester.pumpAndSettle();
    expect(await recorded('Spotify'), isEmpty);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(await recorded('Spotify'), [(14900, '2026-11-15')]);
    expect(find.text('1 recurring transaction recorded'), findsOneWidget);
  });

  testWidgets('details: next dates; pause, resume and delete with undo', (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, find.text('Salary'));
    expect(find.widgetWithText(AppBar, 'Salary'), findsOneWidget);
    expect(
      find.text('Monthly on the 30th (last day in shorter months)'),
      findsOneWidget,
    );
    expect(find.text('Automatically on the due date'), findsOneWidget);
    expect(find.text('Into'), findsOneWidget);
    expect(find.text('Nothing recorded yet.'), findsOneWidget);
    expect(find.text('Mon, Nov 30 · in 9 days'), findsOneWidget);
    expect(find.text('Wed, Dec 30 · in 39 days'), findsOneWidget);
    // February has no 30th: its last day.
    expect(find.textContaining('Feb 28, 2027'), findsOneWidget);
    expect(find.textContaining('Mar 30, 2027'), findsOneWidget);

    await menu(tester, 'Pause');
    expect(find.text('Salary paused'), findsOneWidget);
    expect(find.text('Paused'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Skip'), findsNothing);
    await tap(tester, find.text('Undo'));
    expect(status('Records Nov 30 · in 9 days'), findsOneWidget);

    await menu(tester, 'Delete');
    expect(
      find.text('Salary deleted. What it recorded stays.'),
      findsOneWidget,
    );
    expect(find.text('Recurring'), findsWidgets);
    expect(find.text('Salary'), findsNothing);
    await tap(tester, find.text('Undo'));
    expect(find.text('Salary'), findsOneWidget);
  });

  testWidgets('resuming a paused one starts from today', (tester) async {
    await pump(tester);
    await tap(tester, find.text('Gym'));
    await menu(tester, 'Resume');
    expect(find.text('Gym resumed'), findsOneWidget);
    // The Monday after today; the Mondays while paused are not filled in.
    expect(status('Due Nov 23 · in 2 days'), findsOneWidget);
  });

  testWidgets('enforced, all 3 slots used: resuming opens the upgrade '
      'sheet; it stays paused (M6.5)', (tester) async {
    await pump(tester, enforce: true);
    await tap(tester, find.text('Gym'));
    await menu(tester, 'Resume');
    expect(find.text('Centsy Pro'), findsOneWidget);
    expect(
      find.text(
        'The free plan includes 3 active recurring items. Pause or delete '
        'one first.',
      ),
      findsOneWidget,
    );
    await tap(tester, find.text('Not now'));
    expect(find.text('Gym resumed'), findsNothing);
    expect(status('Paused'), findsWidgets);
  });

  testWidgets('record early from the details; it is dated today', (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, find.text('PLDT Fibr'));
    await tap(tester, find.widgetWithText(FilledButton, 'Record early'));
    await tap(tester, find.widgetWithText(FilledButton, 'Record').last);
    expect(find.text('PLDT Fibr recorded'), findsOneWidget);
    expect(await recorded('PLDT Fibr'), [(169900, '2026-11-21')]);
    expect(status('Records Dec 25 · in 34 days'), findsOneWidget);
    // Its history lists it.
    expect(find.text('Nothing recorded yet.'), findsNothing);
  });

  testWidgets('edit keeps the next date unless the schedule changes', (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, find.text('Rent'));
    // Next dates: a relative day is not repeated ("Yesterday · yesterday").
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Sun, Dec 20 · in 29 days'), findsOneWidget);
    await tap(tester, find.byTooltip('Edit'));
    expect(find.text('Edit recurring'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '8500');
    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.text('Changes saved'), findsOneWidget);
    // Still due: the amount changed, not when.
    expect(status('Due Nov 20 · yesterday'), findsOneWidget);
    expect(
      tester
          .widgetList<MoneyText>(find.byType(MoneyText))
          .any((m) => m.amount == Money(850000, Currencies.php)),
      isTrue,
    );
    await tap(tester, find.text('Undo'));
    expect(
      tester
          .widgetList<MoneyText>(find.byType(MoneyText))
          .any((m) => m.amount == Money(800000, Currencies.php)),
      isTrue,
    );
  });

  testWidgets('edit opened directly shows the account once loaded', (
    tester,
  ) async {
    // Nothing cached yet: the form builds before the accounts arrive.
    await pump(tester, location: '/recurring/{PLDT Fibr}/edit');
    expect(find.text('Edit recurring'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'BPI Savings'), findsOneWidget);
  });

  testWidgets('the dashboard shows what comes up and opens it', (tester) async {
    await pump(tester, location: '/');
    final card = find.ancestor(
      of: find.text('Coming up'),
      matching: find.byType(ListGroup),
    );
    expect(card, findsOneWidget);
    for (final caption in [
      'Due Nov 20 · yesterday',
      'Records Nov 25 · in 4 days',
      'Records Nov 30 · in 9 days',
    ]) {
      expect(
        find.descendant(of: card, matching: find.text(caption)),
        findsOneWidget,
      );
    }
    // Paused ones are not coming up.
    expect(find.descendant(of: card, matching: find.text('Gym')), findsNothing);
    await tap(tester, find.widgetWithText(ListTile, 'Rent'));
    expect(find.widgetWithText(AppBar, 'Rent'), findsOneWidget);
  });
}
