import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/features/recurring/application/reminders.dart';
import 'package:centsy_finance_tracker/features/recurring/data/recurring_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/fake_reminder_scheduler.dart';
import '../../support/sample_recurring.dart';

CalendarDate d(String iso) => CalendarDate.parse(iso);
final today = d('2026-11-21');

RecurringTemplate template(
  String name, {
  CalendarDate? next,
  int? remind,
  bool paused = false,
  bool auto = false,
  bool broken = false,
  TransactionType type = TransactionType.expense,
  int day = 25,
}) => RecurringTemplate(
  id: name,
  input: RecurringInput(
    name: name,
    type: type,
    accountId: 'a',
    amount: Money(169900, Currencies.php),
    rule: RecurrenceRule.monthly(day: day),
    startsOn: d('2026-01-$day'),
    autoPost: auto,
    remindDaysBefore: remind,
  ),
  nextDueOn: next,
  isPaused: paused,
  accountName: 'BPI',
  missingReference: broken,
);

PlannedReminder planned(String due, String remind) =>
    PlannedReminder(templateId: 'x', dueOn: d(due), remindOn: d(remind));

void main() {
  test('reminder settings in words', () {
    expect([null, 0, 1, 2, 3, 5, 7, 14].map(reminderLabel), [
      'Off',
      'On the due date',
      '1 day before',
      '2 days before',
      '3 days before',
      '5 days before',
      '1 week before',
      '2 weeks before',
    ]);
    expect(reminderChoices.map(reminderLabel), [
      'On the due date',
      '1 day before',
      '2 days before',
      '3 days before',
      '1 week before',
    ]);
  });

  test('what a reminder says, read on its own day', () {
    final bill = template('Bill');
    expect(
      reminderBody(bill, planned('2026-11-25', '2026-11-25')),
      '₱1,699.00 due today',
    );
    expect(
      reminderBody(bill, planned('2026-11-25', '2026-11-24')),
      '₱1,699.00 due tomorrow',
    );
    expect(
      reminderBody(bill, planned('2026-11-25', '2026-11-18')),
      '₱1,699.00 due on Wed, Nov 25',
    );
    expect(
      reminderBody(
        template('Pay', type: TransactionType.income),
        planned('2026-11-30', '2026-11-30'),
      ),
      '₱1,699.00 expected today',
    );
    expect(
      reminderBody(
        template('Auto', auto: true),
        planned('2026-11-25', '2026-11-24'),
      ),
      '₱1,699.00 will be recorded tomorrow',
    );
    // Automatic but unable to record: waits for the user.
    expect(
      reminderBody(
        template('Auto', auto: true, broken: true),
        planned('2026-11-25', '2026-11-25'),
      ),
      '₱1,699.00 due today',
    );
  });

  group('reminders to schedule', () {
    final morning = DateTime(2026, 11, 21, 8);

    List<String> plan(List<RecurringTemplate> ts, {DateTime? now}) => [
      for (final r in remindersFor(ts, today: today, now: now ?? morning))
        '${r.title} ${r.at} ${r.body}',
    ];

    test('active ones with a reminder, at 9:00 local time', () {
      final ts = [
        template('Net', next: d('2026-11-25'), remind: 1, auto: true),
        template('Off', next: d('2026-11-25')),
        template('Paused', next: d('2026-11-25'), remind: 1, paused: true),
        template('Ended', remind: 1),
      ];
      expect(plan(ts), [
        'Net 2026-11-24 09:00:00.000 ₱1,699.00 will be recorded tomorrow',
        'Net 2026-12-24 09:00:00.000 ₱1,699.00 will be recorded tomorrow',
      ]);
      final first = remindersFor(ts, today: today, now: morning).first;
      expect(first.templateId, 'Net');
      expect(
        first.id,
        PlannedReminder(
          templateId: 'Net',
          dueOn: d('2026-11-25'),
          remindOn: d('2026-11-24'),
        ).notificationId,
      );
    });

    test("today's reminder only before 9:00", () {
      final ts = [template('Today', next: today, remind: 0, day: 21)];
      expect(plan(ts), [
        'Today 2026-11-21 09:00:00.000 ₱1,699.00 due today',
        'Today 2026-12-21 09:00:00.000 ₱1,699.00 due today',
      ]);
      expect(plan(ts, now: DateTime(2026, 11, 21, 9)), [
        'Today 2026-12-21 09:00:00.000 ₱1,699.00 due today',
      ]);
    });

    test('value equality', () {
      final a = remindersFor(
        [template('Net', next: d('2026-11-25'), remind: 1)],
        today: today,
        now: morning,
      );
      final b = remindersFor(
        [template('Net', next: d('2026-11-25'), remind: 1)],
        today: today,
        now: morning,
      );
      expect(a, b);
      expect(a.first.hashCode, b.first.hashCode);
      expect(a.first.toString(), contains('Net'));
      expect(a.first == a.last, isFalse);
    });
  });

  test('no scheduler: nothing scheduled, no permission, no taps', () async {
    const none = NoReminderScheduler();
    await none.schedule(const []);
    expect(await none.requestPermission(), isFalse);
    expect(await none.launchedFrom(), isNull);
    expect(await none.opened.isEmpty, isTrue);
  });

  group('in the app', () {
    late SeededApp app;
    late Map<String, String> ids;
    late FakeReminderScheduler reminders;

    Future<void> pump(
      WidgetTester tester, {
      String location = '/recurring',
      FakeReminderScheduler? scheduler,
      Future<void> Function()? before,
    }) async {
      tester.view
        ..physicalSize = const Size(390, 1800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      app = await SeededApp.create();
      ids = await seedSampleRecurring(app);
      reminders = scheduler ?? FakeReminderScheduler();
      await before?.call();
      final container = ProviderContainer(
        overrides: appOverrides(
          app.db,
          location: location,
          reminders: reminders,
        ),
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        container.dispose();
        await app.db.close();
      });
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const CentsyApp(),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    List<String> current() => [
      for (final r in reminders.current) '${r.title} ${r.at} ${r.body}',
    ];

    testWidgets('planned when the app starts', (tester) async {
      await pump(tester);
      expect(current(), [
        'PLDT Fibr 2026-11-24 09:00:00.000 ₱1,699.00 will be recorded tomorrow',
        // Rent is overdue since Nov 20 (already past): the next one.
        'Rent 2026-12-20 09:00:00.000 ₱8,000.00 due today',
        'PLDT Fibr 2026-12-24 09:00:00.000 ₱1,699.00 will be recorded tomorrow',
      ]);
      expect(reminders.current.first.templateId, ids['PLDT Fibr']);
      expect(reminders.permissionRequests, 0);
    });

    testWidgets('a change replans: pausing drops its reminders', (
      tester,
    ) async {
      await pump(tester);
      await tap(tester, find.text('PLDT Fibr'));
      expect(find.text('1 day before'), findsOneWidget);
      await tap(tester, find.byTooltip('More actions'));
      await tap(tester, find.text('Pause').last);
      expect(current(), ['Rent 2026-12-20 09:00:00.000 ₱8,000.00 due today']);
      await tap(tester, find.text('Undo'));
      expect(current(), hasLength(3));
    });

    testWidgets('setting a reminder asks to notify, and saves it', (
      tester,
    ) async {
      await pump(tester);
      await tap(tester, find.text('Salary'));
      expect(find.text('Off'), findsOneWidget);
      await tap(tester, find.byTooltip('Edit'));
      await tap(tester, find.byKey(const ValueKey('remind')));
      await tap(tester, find.text('2 days before').last);
      expect(find.text('A notification at 9:00 AM that day.'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.text('Changes saved'), findsOneWidget);
      expect(reminders.permissionRequests, 1);
      expect(find.text('2 days before'), findsOneWidget);
      expect(
        current(),
        contains(
          'Salary 2026-11-28 09:00:00.000 '
          '₱36,500.00 will be recorded on Mon, Nov 30',
        ),
      );
    });

    testWidgets('notifications not allowed: saved, and the toast says how', (
      tester,
    ) async {
      await pump(
        tester,
        scheduler: FakeReminderScheduler(allowPermission: false),
      );
      await tap(tester, find.text('Salary'));
      await tap(tester, find.byTooltip('Edit'));
      await tap(tester, find.byKey(const ValueKey('remind')));
      await tap(tester, find.text('On the due date').last);
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(
        find.text(
          "Changes saved. Reminders won't show until you allow "
          'notifications for Centsy in system settings',
        ),
        findsOneWidget,
      );
      expect(find.text('On the due date'), findsOneWidget);
    });

    testWidgets('turning a reminder off asks nothing', (tester) async {
      await pump(tester);
      await tap(tester, find.text('PLDT Fibr'));
      await tap(tester, find.byTooltip('Edit'));
      await tap(tester, find.byKey(const ValueKey('remind')));
      await tap(tester, find.text('Off').last);
      expect(find.text('A notification at 9:00 AM that day.'), findsNothing);
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(reminders.permissionRequests, 0);
      expect(current(), ['Rent 2026-12-20 09:00:00.000 ₱8,000.00 due today']);
    });

    testWidgets('a stored setting the menu lacks stays selectable', (
      tester,
    ) async {
      await pump(
        tester,
        before: () => app.db.customStatement(
          'UPDATE recurring_templates SET remind_days_before = 5 '
          "WHERE name = 'Rent'",
        ),
      );
      await tap(tester, find.text('Rent'));
      expect(find.text('5 days before'), findsOneWidget);
      await tap(tester, find.byTooltip('Edit'));
      await tap(tester, find.byKey(const ValueKey('remind')));
      expect(find.text('5 days before'), findsWidgets);
    });

    testWidgets('tapping a reminder opens its recurring item', (tester) async {
      await pump(tester, location: '/');
      reminders.tap(ids['Rent']!);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Rent'), findsOneWidget);
      expect(find.text('On the due date'), findsOneWidget);
    });

    testWidgets('a reminder that launched the app opens its item', (
      tester,
    ) async {
      final scheduler = FakeReminderScheduler();
      await pump(
        tester,
        location: '/',
        scheduler: scheduler,
        before: () async => scheduler.launchTemplate = ids['PLDT Fibr'],
      );
      expect(find.widgetWithText(AppBar, 'PLDT Fibr'), findsOneWidget);
    });
  });
}
