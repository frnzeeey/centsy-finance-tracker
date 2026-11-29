import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_goals.dart';
import '../../support/sample_recurring.dart';

/// Redesign v2 D7: budgets with what is left as the hero, goals as
/// objects with the saved / to go split, recurring rows in two lines,
/// list groups instead of boxes, and opaque sheets with the large amount
/// field wherever an amount is entered.
Money php(int minor) => Money(minor, Currencies.php);

enum Seed { none, goals, recurring }

/// Pumps the app at [location]; `{Name}` stands for a recurring template.
Future<ProviderContainer> pumpAt(
  WidgetTester tester,
  String location, {
  Seed seed = Seed.none,
  Size size = const Size(390, 2000),
  double textScale = 1,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final app = await SeededApp.create();
  var ids = const <String, String>{};
  switch (seed) {
    case Seed.goals:
      await seedSampleGoals(app);
    case Seed.recurring:
      ids = await seedSampleRecurring(app);
    case Seed.none:
  }
  final container = ProviderContainer(
    overrides: appOverrides(
      app.db,
      location: app.location(
        location.replaceAllMapped(
          RegExp(r'\{([^}]+)\}'),
          (m) => ids[m[1]] ?? m[0]!,
        ),
      ),
    ),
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
  return container;
}

Future<void> tapOn(WidgetTester tester, Finder f) async {
  await reveal(tester, f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

Finder heroLabelled(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(HeroStage));

Finder listGroupTitled(String title) => find.byWidgetPredicate(
  (w) => w is ListGroup && w.title == title,
  description: 'ListGroup "$title"',
);

/// The open sheet holding [text] has no glass and no blur behind it.
void expectOpaqueSheet(WidgetTester tester, String text) {
  final sheet = find.ancestor(
    of: find.text(text),
    matching: find.byType(BottomSheet),
  );
  expect(sheet, findsOneWidget, reason: '"$text" is in a sheet');
  expect(
    find.descendant(of: sheet, matching: find.byType(GlassSurface)),
    findsNothing,
  );
  expect(
    find.descendant(of: sheet, matching: find.byType(BackdropFilter)),
    findsNothing,
  );
}

void main() {
  group('budgets', () {
    testWidgets('what is left is the hero, with the ring and totals in it', (
      tester,
    ) async {
      await pumpAt(tester, '/budgets');
      final hero = heroLabelled('Left to spend');
      expect(hero, findsOneWidget);
      final ring = tester.widget<BudgetRing>(
        find.descendant(of: hero, matching: find.byType(BudgetRing)),
      );
      final stage = tester.widget<HeroStage>(hero);
      expect(stage.amount, ring.limit - ring.spent);
      expect(stage.role, MoneyRole.balance);
      expect(stage.caption, 'In November 2026, across 5 categories');
      for (final label in ['Budgeted', 'Spent', '5 on track']) {
        expect(
          find.descendant(of: hero, matching: find.text(label)),
          findsOneWidget,
          reason: label,
        );
      }
      expect(find.byType(SectionCard), findsNothing, reason: 'no boxes');
    });

    testWidgets('past the limits the hero says "Over budget", as a problem', (
      tester,
    ) async {
      final container = await pumpAt(tester, '/budgets');
      final db = container.read(dbProvider);
      final food = await db
          .customSelect("SELECT id FROM categories WHERE name = 'Food'")
          .getSingle();
      final cash = await db
          .customSelect("SELECT id FROM accounts WHERE name = 'Cash'")
          .getSingle();
      // ₱6,958.75 spent of ₱24,000; ₱20,000 more puts it ₱2,958.75 over.
      await tester.runAsync(
        () => container
            .read(ledgerServiceProvider)
            .record(
              container.read(profileIdProvider),
              ExpenseDraft(
                accountId: cash.read<String>('id'),
                lines: [CategoryLine(food.read<String>('id'), php(2000000))],
                occurredOn: sampleToday,
              ),
            ),
      );
      await tester.pumpAndSettle();
      expect(heroLabelled('Left to spend'), findsNothing);
      final hero = heroLabelled('Over budget');
      expect(hero, findsOneWidget);
      expect(tester.widget<HeroStage>(hero).amount, php(295875));
      expect(tester.widget<HeroStage>(hero).role, MoneyRole.problem);
      expect(
        find.descendant(of: hero, matching: find.text('1 over')),
        findsOneWidget,
      );
    });

    testWidgets('the limits are one list group, divided under the text', (
      tester,
    ) async {
      await pumpAt(tester, '/budgets');
      final group = listGroupTitled('Categories');
      expect(group, findsOneWidget);
      expect(
        tester.widget<ListGroup>(group).dividerIndent,
        ListGroup.iconRowIndent,
      );
      expect(
        find.descendant(of: group, matching: find.byType(BudgetProgressBar)),
        findsNWidgets(5),
      );
      expect(
        find.descendant(
          of: group,
          matching: find.widgetWithText(TextButton, 'Add limit'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the limit sheet is opaque, with the large amount field', (
      tester,
    ) async {
      await pumpAt(tester, '/budgets');
      await tapOn(tester, find.widgetWithText(TextButton, 'Add limit'));
      expect(
        tester.widget<AmountInput>(find.byType(AmountInput)).plain,
        isTrue,
      );
      expectOpaqueSheet(tester, 'Set limit');
    });

    testWidgets('360 px at 200 % text: no overflow', (tester) async {
      await pumpAt(
        tester,
        '/budgets',
        size: const Size(360, 3200),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      expect(heroLabelled('Left to spend'), findsOneWidget);
    });
  });

  group('goals', () {
    testWidgets('active goals are objects with the split: saved, to go', (
      tester,
    ) async {
      await pumpAt(tester, '/goals', seed: Seed.goals);
      final card = find
          .ancestor(
            of: find.text('Emergency fund'),
            matching: find.byType(ObjectSurface),
          )
          .first;
      final split = tester.widget<SplitSummary>(
        find.descendant(of: card, matching: find.byType(SplitSummary)),
      );
      // ₱18,000 of ₱50,000.
      expect((split.first, split.second), (php(1800000), php(3200000)));
      expect((split.firstLabel, split.secondLabel), ('Saved', 'To go'));
      expect(
        find.descendant(of: card, matching: find.byType(GoalRing)),
        findsNothing,
        reason: 'the split replaces the ring on cards',
      );
      expect(
        find.descendant(of: card, matching: find.text('36%')),
        findsOneWidget,
      );
      expect(find.byType(SectionCard), findsNothing, reason: 'no boxes');
    });

    testWidgets('a reached goal says so with an icon, not colour alone', (
      tester,
    ) async {
      await pumpAt(tester, '/goals', seed: Seed.goals);
      final row = find.ancestor(
        of: find.text('Reached'),
        matching: find.byType(Row),
      );
      expect(
        find.descendant(
          of: row.first,
          matching: find.byIcon(Symbols.check_circle_rounded),
        ),
        findsOneWidget,
      );
    });

    testWidgets('done goals are a list group of rows with a row-sized ring', (
      tester,
    ) async {
      await pumpAt(tester, '/goals', seed: Seed.goals);
      final done = listGroupTitled('Done');
      expect(done, findsOneWidget);
      final ring = tester.widget<GoalRing>(
        find.descendant(of: done, matching: find.byType(GoalRing)),
      );
      expect(ring.size, 40);
      expect(
        tester.widget<ListGroup>(done).dividerIndent,
        ListGroup.iconRowIndent,
      );
    });

    testWidgets('detail: saved is the hero with the split; details and '
        'history are list groups', (tester) async {
      await pumpAt(tester, '/goals', seed: Seed.goals);
      await tapOn(tester, find.text('Emergency fund').first);
      final hero = heroLabelled('Saved');
      expect(hero, findsOneWidget);
      expect(tester.widget<HeroStage>(hero).amount, php(1800000));
      expect(tester.widget<HeroStage>(hero).caption, 'Target ₱50,000.00');
      final split = tester.widget<SplitBar>(
        find.descendant(of: hero, matching: find.byType(SplitBar)),
      );
      expect((split.first, split.second), (php(1800000), php(3200000)));
      expect(find.text('36% saved'), findsOneWidget);
      expect(listGroupTitled('Details'), findsOneWidget);
      expect(listGroupTitled('History'), findsOneWidget);
      expect(find.byType(SectionCard), findsNothing, reason: 'no boxes');
    });

    testWidgets('detail facts are heard as one: label and value', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpAt(tester, '/goals', seed: Seed.goals);
      await tapOn(tester, find.text('Emergency fund').first);
      expect(
        find.bySemanticsLabel(RegExp(r'^Still to save\n.*32,000\.00')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp(r'^How you save\nSet aside by hand$')),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('the form and set-aside sheets are opaque, with the large '
        'amount field; counters wait for the limit', (tester) async {
      await pumpAt(tester, '/goals', seed: Seed.goals);
      await tapOn(tester, find.byTooltip('New goal'));
      expect(
        tester.widget<AmountInput>(find.byType(AmountInput)).plain,
        isTrue,
      );
      expectOpaqueSheet(tester, 'Create goal');
      expect(find.textContaining('/100'), findsNothing);
      expect(find.textContaining('characters left'), findsNothing);
      await tester.enterText(find.widgetWithText(TextField, 'Name'), 'x' * 85);
      await tester.pumpAndSettle();
      expect(find.text('15 characters left'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tapOn(tester, find.text('Emergency fund').first);
      await tapOn(tester, find.widgetWithText(FilledButton, 'Set aside'));
      expect(
        tester.widget<AmountInput>(find.byType(AmountInput)).plain,
        isTrue,
      );
      expectOpaqueSheet(tester, 'Set aside for Emergency fund');
    });

    testWidgets('360 px at 200 % text: no overflow', (tester) async {
      await pumpAt(
        tester,
        '/goals',
        seed: Seed.goals,
        size: const Size(360, 4000),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      await tapOn(tester, find.text('Emergency fund').first);
      expect(tester.takeException(), isNull);
      expect(heroLabelled('Saved'), findsOneWidget);
    });
  });

  group('recurring', () {
    testWidgets('sections are list groups; every row is two lines', (
      tester,
    ) async {
      await pumpAt(tester, '/recurring', seed: Seed.recurring);
      for (final title in ['Due', 'Coming up', 'Paused']) {
        final group = listGroupTitled(title);
        expect(group, findsOneWidget, reason: title);
        expect(
          tester.widget<ListGroup>(group).dividerIndent,
          ListGroup.iconRowIndent,
        );
      }
      // The second line: the status, and the account under the amount;
      // each cut rather than wrapped, side by side.
      final row = find
          .ancestor(of: find.text('Rent'), matching: find.byType(InkWell))
          .first;
      Finder inRent(String text) =>
          find.descendant(of: row, matching: find.text(text));
      for (final line in ['Due Nov 20 · yesterday', 'BPI Savings']) {
        final text = tester.widget<Text>(inRent(line));
        expect(text.maxLines, 1, reason: line);
        expect(text.overflow, TextOverflow.ellipsis, reason: line);
      }
      final account = tester.getRect(inRent('BPI Savings'));
      expect(account.top, tester.getRect(inRent('Due Nov 20 · yesterday')).top);
      expect(
        account.right,
        moreOrLessEquals(tester.getRect(inRent('−₱8,000.00')).right),
        reason: 'the account sits under the amount',
      );
      expect(find.textContaining('last day in shorter months'), findsNothing);
      expect(find.byType(SectionCard), findsNothing, reason: 'no boxes');
    });

    testWidgets('detail: the amount is the hero with its schedule; the rest '
        'are list groups', (tester) async {
      await pumpAt(tester, '/recurring/{Salary}', seed: Seed.recurring);
      final hero = heroLabelled('Each time');
      expect(hero, findsOneWidget);
      final stage = tester.widget<HeroStage>(hero);
      expect(stage.role, MoneyRole.income);
      expect(stage.caption, 'Monthly on the 30th (last day in shorter months)');
      expect(
        find.descendant(
          of: hero,
          matching: find.text('Records Nov 30 · in 9 days'),
        ),
        findsOneWidget,
      );
      for (final title in ['Details', 'Next dates', 'Recorded']) {
        expect(listGroupTitled(title), findsOneWidget, reason: title);
      }
      expect(find.byType(SectionCard), findsNothing, reason: 'no boxes');
    });

    testWidgets('the record sheet is opaque, with the large amount field', (
      tester,
    ) async {
      await pumpAt(tester, '/recurring', seed: Seed.recurring);
      await tapOn(tester, find.bySemanticsLabel('Record Rent'));
      expect(
        tester.widget<AmountInput>(find.byType(AmountInput)).plain,
        isTrue,
      );
      expectOpaqueSheet(tester, 'Record Rent');
    });

    testWidgets('360 px at 200 % text: no overflow', (tester) async {
      await pumpAt(
        tester,
        '/recurring',
        seed: Seed.recurring,
        size: const Size(360, 3600),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      await tapOn(tester, find.text('Salary'));
      expect(tester.takeException(), isNull);
      expect(heroLabelled('Each time'), findsOneWidget);
    });
  });
}
