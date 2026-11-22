import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/accounts/application/card_reminders.dart';
import 'package:centsy_finance_tracker/features/ledger/data/activity_query_repository.dart';
import 'package:centsy_finance_tracker/features/recurring/application/reminders.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/fake_reminder_scheduler.dart';

Money php(int minor) => Money(minor, Currencies.php);
CalendarDate d(int m, int day) => CalendarDate(2026, m, day);

AccountState card(
  String id, {
  int? remind = 1,
  bool archived = false,
  AccountKind kind = AccountKind.creditCard,
}) => AccountState(
  row: AccountRow(
    id: id,
    createdAt: 1,
    updatedAt: 1,
    version: 1,
    profileId: 'p',
    name: id,
    kind: kind,
    accountClass: kind.accountClass,
    currencyCode: 'PHP',
    sortOrder: 0,
    includeInNetWorth: true,
    isSpendable: false,
    isArchived: archived,
    dueReminderDays: remind,
  ),
  displayBalance: php(0),
);

/// Credit card payment reminders (M4.2): what they say, when, and that
/// they join the recurring reminders and open the card when tapped.
void main() {
  final today = d(11, 22);
  final morning = DateTime(2026, 11, 22, 8);

  CardStatus status({
    int owed = 880000,
    int? atStatement,
    int credited = 0,
    int? dueDay = 25,
    CalendarDate? on,
  }) => CardCalculator.status(
    owed: php(owed),
    today: on ?? today,
    statementDay: atStatement == null ? null : 5,
    dueDay: dueDay,
    owedAtStatement: atStatement == null ? null : php(atStatement),
    creditedSinceStatement: atStatement == null ? null : php(credited),
  );

  group('what a reminder says', () {
    test('statement untouched, partly paid, or no statement', () {
      expect(
        cardReminderBody(status(atStatement: 880000), d(11, 24)),
        '₱8,800.00 statement balance due tomorrow',
      );
      expect(
        cardReminderBody(
          status(atStatement: 880000, credited: 320000),
          d(11, 22),
        ),
        '₱5,600.00 left to pay, due on Wed, Nov 25',
      );
      expect(
        cardReminderBody(status(owed: 450000), d(11, 25)),
        '₱4,500.00 owed, due today',
      );
    });
  });

  group('reminders to schedule', () {
    List<String> plan(
      Map<AccountState, CardStatus> cards, {
      DateTime? now,
      CalendarDate? on,
    }) => [
      for (final r in cardRemindersFor(
        cards.keys,
        {for (final e in cards.entries) e.key.id: e.value},
        today: on ?? today,
        now: now ?? morning,
      ))
        '${r.title} ${r.at} ${r.body}',
    ];

    test('cards with a reminder and something due, at 9:00, earliest '
        'first', () {
      expect(
        plan({
          card('Visa', remind: 3): status(atStatement: 880000),
          card('Amex', remind: 0): status(owed: 100000, dueDay: 23),
        }),
        [
          'Amex payment 2026-11-23 09:00:00.000 ₱1,000.00 owed, due today',
          'Visa payment 2026-11-22 09:00:00.000 ₱8,800.00 statement balance '
              'due on Wed, Nov 25',
        ]..sort((a, b) => a.split(' ')[2].compareTo(b.split(' ')[2])),
      );
    });

    test('none when off, archived, not a card, without a due date, or '
        'with nothing due', () {
      expect(
        plan({
          card('Off', remind: null): status(),
          card('Archived', archived: true): status(),
          card('Loan', kind: AccountKind.loan): status(),
          card('No due day'): status(dueDay: null),
          card('Paid'): status(atStatement: 880000, credited: 880000),
          card('Credit'): status(owed: -100),
        }),
        isEmpty,
      );
    });

    test("today's reminder only before 9:00; a passed day is dropped", () {
      final cards = {card('Visa', remind: 3): status(atStatement: 880000)};
      expect(plan(cards), hasLength(1));
      expect(plan(cards, now: DateTime(2026, 11, 22, 9, 30)), isEmpty);
      expect(
        plan({card('Visa', remind: 7): status(atStatement: 880000)}),
        isEmpty,
        reason: 'Nov 18 has passed',
      );
    });

    test('overdue: no reminder (the app shows it)', () {
      expect(
        plan(
          {card('Visa', remind: 0): status(atStatement: 880000, on: d(11, 27))},
          on: d(11, 27),
          now: DateTime(2026, 11, 27, 8),
        ),
        isEmpty,
      );
    });

    test('stable ids, apart from recurring ones; the payload opens the '
        'card', () {
      final r = cardRemindersFor(
        [card('acc-1', remind: 3)],
        {'acc-1': status(atStatement: 880000)},
        today: today,
        now: morning,
      ).single;
      expect(r.payload, 'card:acc-1');
      expect(
        r.id,
        PlannedReminder(
          templateId: 'card:acc-1',
          dueOn: d(11, 25),
          remindOn: d(11, 22),
        ).notificationId,
      );
      expect(
        r.id,
        isNot(
          PlannedReminder(
            templateId: 'acc-1',
            dueOn: d(11, 25),
            remindOn: d(11, 22),
          ).notificationId,
        ),
      );
      expect(reminderLocation(r.payload), '/accounts/acc-1');
      expect(reminderLocation('tpl-1'), '/recurring/tpl-1');
    });
  });

  group('in the app', () {
    late SeededApp app;
    late FakeReminderScheduler reminders;

    Future<void> pump(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(390, 1800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      app = await SeededApp.create();
      // The sample BDO card (₱8,740 owed, due on the 5th): remind 3 days
      // before.
      await app.db.customStatement(
        'UPDATE accounts SET due_reminder_days = 3 WHERE id = ?',
        [app.accountIds['bdo-card']],
      );
      reminders = FakeReminderScheduler();
      final container = ProviderContainer(
        overrides: appOverrides(
          app.db,
          location: '/accounts',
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

    testWidgets('planned at start; a change replans; a tap opens the card', (
      tester,
    ) async {
      await pump(tester);
      final card = reminders.current.singleWhere(
        (r) => r.payload.startsWith(cardReminderPrefix),
      );
      expect(
        '${card.title} ${card.at} ${card.body}',
        'BDO Credit Card payment 2026-12-02 09:00:00.000 ₱8,740.00 owed, '
            'due on Sat, Dec 5',
      );

      // Turning it off (any change to the card) replans without it.
      await tester.runAsync(
        () => app.db.customUpdate(
          'UPDATE accounts SET due_reminder_days = NULL WHERE id = ?',
          variables: [Variable.withString(app.accountIds['bdo-card']!)],
          updates: {app.db.accountTable},
        ),
      );
      await tester.pumpAndSettle();
      expect(
        reminders.current.where(
          (r) => r.payload.startsWith(cardReminderPrefix),
        ),
        isEmpty,
      );

      reminders.tap(card.payload);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'BDO Credit Card'), findsOneWidget);
    });
  });
}
