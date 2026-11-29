import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:centsy_finance_tracker/features/goals/data/goal_repository.dart';
import 'package:centsy_finance_tracker/features/goals/presentation/goals_screen.dart';
import 'package:centsy_finance_tracker/features/goals/presentation/goals_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/sample_goals.dart';

const phone = Size(390, 1600);

void main() {
  late SeededApp app;

  Future<void> pump(
    WidgetTester tester, {
    String location = '/goals',
    bool goals = true,
    EntitlementService? entitlements,
  }) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    app = await SeededApp.create();
    if (goals) await seedSampleGoals(app);
    final container = ProviderContainer(
      overrides: [
        ...appOverrides(app.db, location: app.location(location)),
        if (entitlements != null)
          entitlementServiceProvider.overrideWithValue(entitlements),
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

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> openGoal(WidgetTester tester, String name) async {
    await tap(tester, find.text(name).first);
    expect(find.widgetWithText(AppBar, name), findsOneWidget);
  }

  Future<void> menu(WidgetTester tester, String item) async {
    await tap(tester, find.byTooltip('More actions'));
    await tap(tester, find.text(item).last);
  }

  /// The split on goal [name]'s card: saved, then still to go.
  SplitSummary splitOf(WidgetTester tester, String name) =>
      tester.widget<SplitSummary>(
        find.descendant(
          of: find
              .ancestor(of: find.text(name), matching: find.byType(InkWell))
              .first,
          matching: find.byType(SplitSummary),
        ),
      );

  testWidgets('the list: counter, figures and words from the engine', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('3 of 3 free goals'), findsOneWidget);
    expect(
      find.text('Mark a goal done or archive it to free a slot.'),
      findsOneWidget,
    );
    // 50,000 − 18,000 over Nov 2026 … Jun 2027 (8 months).
    expect(find.text('₱4,000.00 a month until June 2027'), findsOneWidget);
    expect(find.text('Reached'), findsOneWidget);
    expect(find.text('Target date passed (Oct 31, 2026)'), findsOneWidget);
    expect(find.text('Follows BPI Savings'), findsOneWidget);
    expect(find.text('Set aside by hand'), findsNWidgets(2)); // active only
    expect(splitOf(tester, 'Emergency fund').first, php(1800000));
    expect(splitOf(tester, 'New laptop').first, php(4362950));
    // Done goals are listed apart and do not count.
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Phone'), findsOneWidget);
  });

  testWidgets('a new user creates a first goal; undo removes it', (
    tester,
  ) async {
    await pump(tester, goals: false);
    expect(find.text('Save towards something'), findsOneWidget);
    expect(
      find.textContaining('Free includes 3 active goals.'),
      findsOneWidget,
    );
    await tap(tester, find.text('Create a goal'));
    final create = find.widgetWithText(FilledButton, 'Create goal');
    expect(tester.widget<FilledButton>(create).onPressed, isNull);
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Bike');
    await tester.enterText(find.widgetWithText(TextField, 'Target'), '15000');
    await tester.pumpAndSettle();
    await tap(tester, create);
    expect(find.text('Goal created: Bike'), findsOneWidget);
    expect(find.text('1 of 3 free goals'), findsOneWidget);
    expect(find.text('₱15,000.00 to go'), findsOneWidget);
    await tap(tester, find.text('Undo'));
    expect(find.text('Save towards something'), findsOneWidget);
  });

  testWidgets('a goal can follow an account, with a target date', (
    tester,
  ) async {
    await pump(tester, goals: false);
    await tap(tester, find.text('Create a goal'));
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'House');
    await tap(tester, find.text('Follow an account'));
    final create = find.widgetWithText(FilledButton, 'Create goal');
    // No account picked yet: the target field waits for its currency.
    expect(find.widgetWithText(TextField, 'Target'), findsNothing);
    await tap(tester, find.widgetWithText(ChoiceChip, 'BPI Savings'));
    expect(find.widgetWithText(ChoiceChip, 'BDO Credit Card'), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'Target'), '100000');
    await tap(tester, find.text('Add a date'));
    await tap(tester, find.text('OK'));
    expect(find.text('Reach it by Nov 21, 2027'), findsOneWidget);
    await tap(tester, create);
    expect(find.text('Follows BPI Savings'), findsOneWidget);
    expect(splitOf(tester, 'House').first, php(4362950));
    // (100,000 − 43,629.50) over Nov 2026 … Nov 2027 (13 months), up.
    expect(find.text('₱4,336.20 a month until November 2027'), findsOneWidget);
  });

  testWidgets('set aside, take back, with history and undo', (tester) async {
    await pump(tester);
    await openGoal(tester, 'Emergency fund');
    expect(find.text('Bonus'), findsNothing); // in the subtitle only
    expect(find.textContaining('Bonus'), findsOneWidget);
    expect(find.text('Taken back'), findsOneWidget);

    await tap(tester, find.widgetWithText(FilledButton, 'Set aside'));
    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '1000');
    await tester.enterText(
      find.widgetWithText(TextField, 'Note (optional)'),
      'Payday',
    );
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(FilledButton, 'Set aside').last);
    expect(find.text('₱1,000.00 set aside for Emergency fund'), findsOneWidget);
    expect(
      tester.widget<HeroStage>(find.byType(HeroStage)).amount,
      php(1900000),
    );
    expect(find.textContaining('Payday'), findsOneWidget);
    await tap(tester, find.text('Undo'));
    expect(
      tester.widget<HeroStage>(find.byType(HeroStage)).amount,
      php(1800000),
    );
    expect(find.textContaining('Payday'), findsNothing);

    // Taking back more than is set aside is not offered.
    await tap(tester, find.widgetWithText(OutlinedButton, 'Take back'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Amount'),
      '18000.01',
    );
    await tester.pumpAndSettle();
    expect(find.text('Only ₱18,000.00 is set aside.'), findsOneWidget);
    final save = find.widgetWithText(FilledButton, 'Take back');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '18000');
    await tester.pumpAndSettle();
    await tap(tester, save);
    expect(
      find.text('₱18,000.00 taken back from Emergency fund'),
      findsOneWidget,
    );
    expect(tester.widget<HeroStage>(find.byType(HeroStage)).amount, php(0));
    final takeBack = find.widgetWithText(OutlinedButton, 'Take back');
    expect(tester.widget<OutlinedButton>(takeBack).onPressed, isNull);
  });

  testWidgets('reaching the target says so', (tester) async {
    await pump(tester);
    await openGoal(tester, 'Japan trip');
    await tap(tester, find.widgetWithText(FilledButton, 'Set aside'));
    await tester.enterText(find.widgetWithText(TextField, 'Amount'), '70000');
    await tester.pumpAndSettle();
    await tap(tester, find.widgetWithText(FilledButton, 'Set aside').last);
    expect(
      find.text('₱70,000.00 set aside. Japan trip is reached!'),
      findsOneWidget,
    );
    expect(find.textContaining('You reached your target'), findsOneWidget);
  });

  testWidgets('mark as done frees a slot; undo makes it active again', (
    tester,
  ) async {
    await pump(tester);
    await openGoal(tester, 'New laptop');
    // A linked goal has no set-aside buttons; it points at the account.
    expect(find.widgetWithText(FilledButton, 'Set aside'), findsNothing);
    expect(find.text('Open account'), findsOneWidget);
    await tap(tester, find.widgetWithText(TextButton, 'Mark as done'));
    expect(find.text('New laptop marked as done'), findsOneWidget);
    expect(find.text('Done'), findsWidgets);
    await tap(tester, find.text('Undo'));
    await tap(tester, find.byTooltip('Back'));
    expect(find.text('3 of 3 free goals'), findsOneWidget);

    await openGoal(tester, 'New laptop');
    await menu(tester, 'Archive');
    expect(find.text('New laptop archived'), findsOneWidget);
    await tap(tester, find.byTooltip('Back'));
    expect(find.text('2 of 3 free goals'), findsOneWidget);
    expect(find.text('Archived'), findsOneWidget);

    await openGoal(tester, 'New laptop');
    await menu(tester, 'Make active again');
    expect(find.text('New laptop is active again'), findsOneWidget);
  });

  testWidgets('delete goes back to the list; undo brings back its set-asides', (
    tester,
  ) async {
    await pump(tester);
    await openGoal(tester, 'Emergency fund');
    await menu(tester, 'Delete');
    expect(find.text('Emergency fund deleted'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Savings Goals'), findsOneWidget);
    expect(find.text('Emergency fund'), findsNothing);
    expect(find.text('2 of 3 free goals'), findsOneWidget);
    await tap(tester, find.text('Undo'));
    expect(splitOf(tester, 'Emergency fund').first, php(1800000));
  });

  testWidgets('edit name, target and date; undo restores them', (tester) async {
    await pump(tester);
    await openGoal(tester, 'Emergency fund');
    await tap(tester, find.byTooltip('Edit goal'));
    expect(find.text('Set aside by hand'), findsWidgets);
    await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Rainy day');
    await tester.enterText(find.widgetWithText(TextField, 'Target'), '20000');
    await tap(tester, find.byTooltip('Remove target date'));
    await tap(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(find.text('Rainy day saved'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Rainy day'), findsOneWidget);
    expect(find.text('₱2,000.00 to go'), findsOneWidget);
    await tap(tester, find.text('Undo'));
    expect(find.widgetWithText(AppBar, 'Emergency fund'), findsOneWidget);
    expect(find.text('₱4,000.00 a month until June 2027'), findsOneWidget);
  });

  testWidgets('more active goals than the plan includes: said plainly', (
    tester,
  ) async {
    await pump(tester);
    await openGoal(tester, 'Phone');
    await menu(tester, 'Make active again');
    await tap(tester, find.byTooltip('Back'));
    expect(find.text('4 active goals'), findsOneWidget);
    expect(
      find.textContaining('Extra goals keep working for now.'),
      findsOneWidget,
    );
  });

  testWidgets('once limits are enforced, a full plan refuses with a reason', (
    tester,
  ) async {
    await pump(
      tester,
      entitlements: const EntitlementService(enforcesLimits: true),
    );
    await openGoal(tester, 'Phone');
    await menu(tester, 'Make active again');
    expect(
      find.text(
        'The free plan includes 3 active goals. Mark one done or archive it '
        'first.',
      ),
      findsOneWidget,
    );
    // In the upgrade sheet, with what Pro adds (M6.5).
    expect(find.text('Centsy Pro'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsWidgets, reason: 'still done');
  });

  testWidgets('a deleted goal link says it is gone', (tester) async {
    await pump(tester, location: '/goals/nope');
    expect(find.text('Goal not found'), findsOneWidget);
  });

  group('goalStatusText', () {
    final today = CalendarDate(2026, 11, 21);
    String text(int saved, {CalendarDate? on}) => goalStatusText(
      goalsViewModelOf(
        [
          GoalState(
            id: 'g',
            name: 'G',
            target: php(100000),
            saved: php(saved),
            mode: GoalMode.allocations,
            status: GoalStatus.active,
            targetOn: on,
          ),
        ],
        today: today,
        freeLimit: 3,
      ).active.single,
    );

    test('every case in words', () {
      expect(text(100000), 'Reached');
      expect(text(25000), '₱750.00 to go');
      expect(
        text(0, on: CalendarDate(2026, 11, 30)),
        '₱1,000.00 to go by Nov 30, 2026',
      );
      expect(
        text(0, on: CalendarDate(2027, 1, 1)),
        '₱333.34 a month until January 2027',
      );
      expect(
        text(0, on: CalendarDate(2026, 11, 20)),
        'Target date passed (Nov 20, 2026)',
      );
    });

    test('ring percent: rounded down, never below zero', () {
      expect(GoalRing.percentOf(php(33333), php(100000)), 33);
      expect(GoalRing.percentOf(php(-500), php(100000)), 0);
      expect(GoalRing.percentOf(php(150000), php(100000)), 150);
    });
  });
}
