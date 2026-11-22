import 'package:centsy_engine/centsy_engine.dart';
import 'package:intl/intl.dart';

import '../../ledger/data/activity_query_repository.dart';
import '../../recurring/application/reminders.dart';
import '../../shared/presentation/date_style.dart';

/// Credit card payment reminders (M4.2): local notifications planned with
/// the recurring ones (ADR-031), from each card's status today. The app
/// replans on every start, resume and ledger change, so a reminder always
/// carries the amount still due, and a card paid in full has none.
///
/// One reminder per card: for the payment due date of its last statement
/// (or, without a statement, its next due day), when something is due.
/// The next month's is planned once its statement closes, the next time
/// the app is opened.

/// What a card reminder says, read on [remindOn]:
/// "₱8,800.00 statement balance due tomorrow",
/// "₱5,600.00 left to pay, due on Wed, Nov 25",
/// "₱4,500.00 owed, due today" (no statement).
String cardReminderBody(CardStatus status, CalendarDate remindOn) {
  final dueOn = status.dueOn!;
  final when = switch (remindOn.daysUntil(dueOn)) {
    0 => 'today',
    1 => 'tomorrow',
    _ => 'on ${DateFormat(DateStyle.current.weekday).format(_noon(dueOn))}',
  };
  final amount = const MoneyFormatter().format(status.amountDue);
  final statement = status.statement;
  if (statement == null) return '$amount owed, due $when';
  if (statement.credited.isPositive) return '$amount left to pay, due $when';
  return '$amount statement balance due $when';
}

/// The reminders for [cards] ([statuses] by account id): live, unarchived
/// cards with a reminder set, a due date and something due, reminded
/// [AccountRow.dueReminderDays] days before at [reminderTime]; only those
/// still ahead of [now] (local time) and no further ahead than the
/// planning window ([ReminderPlanner.horizonDays]). Earliest first.
List<ReminderNotification> cardRemindersFor(
  Iterable<AccountState> cards,
  Map<String, CardStatus> statuses, {
  required CalendarDate today,
  required DateTime now,
}) {
  final last = today.addDays(ReminderPlanner.horizonDays);
  final out = <ReminderNotification>[];
  for (final card in cards) {
    final before = card.row.dueReminderDays;
    final status = statuses[card.id];
    final dueOn = status?.dueOn;
    if (card.kind != AccountKind.creditCard ||
        card.row.isArchived ||
        before == null ||
        status == null ||
        dueOn == null ||
        !status.amountDue.isPositive) {
      continue;
    }
    final remindOn = dueOn.addDays(-before);
    final at = reminderAt(remindOn);
    if (remindOn.isAfter(last) || !at.isAfter(now)) continue;
    final planned = PlannedReminder(
      templateId: '$cardReminderPrefix${card.id}',
      dueOn: dueOn,
      remindOn: remindOn,
    );
    out.add(
      ReminderNotification(
        id: planned.notificationId,
        at: at,
        title: '${card.row.name} payment',
        body: cardReminderBody(status, remindOn),
        payload: planned.templateId,
      ),
    );
  }
  out.sort((a, b) {
    final byTime = a.at.compareTo(b.at);
    return byTime != 0 ? byTime : a.payload.compareTo(b.payload);
  });
  return out;
}

DateTime _noon(CalendarDate day) => DateTime(day.year, day.month, day.day, 12);
