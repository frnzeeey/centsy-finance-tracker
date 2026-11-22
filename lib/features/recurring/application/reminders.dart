import 'package:centsy_engine/centsy_engine.dart';
import 'package:intl/intl.dart';

import '../../shared/presentation/date_style.dart';
import '../data/recurring_repository.dart';

/// Reminders for recurring transactions (ADR-031): local notifications
/// planned from the templates each time the app starts, resumes or a
/// template changes. Nothing runs in the background; the operating system
/// delivers what was scheduled.

/// The time of day reminders are delivered, local time.
final reminderTime = ClockTime(9, 0);

/// The choices the form offers, in days before the due date.
const reminderChoices = [0, 1, 2, 3, 7];

/// A reminder setting in words: "Off", "On the due date", "1 day before",
/// "3 days before", "1 week before".
String reminderLabel(int? daysBefore) => switch (daysBefore) {
  null => 'Off',
  0 => 'On the due date',
  1 => '1 day before',
  7 => '1 week before',
  14 => '2 weeks before',
  final n => '$n days before',
};

/// Payloads of credit card payment reminders start with this, then the
/// card's account id (M4.2). Recurring reminders carry the bare template
/// id, as they always have (notifications scheduled by older versions
/// still open the right screen).
const cardReminderPrefix = 'card:';

/// The screen a tapped reminder opens: the card, or the recurring item.
String reminderLocation(String payload) =>
    payload.startsWith(cardReminderPrefix)
    ? '/accounts/${payload.substring(cardReminderPrefix.length)}'
    : '/recurring/$payload';

/// One notification to schedule.
final class ReminderNotification {
  const ReminderNotification({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.payload,
  });

  /// Stable for the occurrence ([PlannedReminder.notificationId]).
  final int id;

  /// When to deliver it, local time.
  final DateTime at;
  final String title;
  final String body;

  /// What the notification opens when tapped ([reminderLocation]): a
  /// recurring template id, or `card:` and a credit card's account id.
  final String payload;

  @override
  bool operator ==(Object other) =>
      other is ReminderNotification &&
      other.id == id &&
      other.at == at &&
      other.title == title &&
      other.body == body &&
      other.payload == payload;

  @override
  int get hashCode => Object.hash(id, at, title, body, payload);

  @override
  String toString() => 'ReminderNotification($id, $at, $title: $body)';
}

/// What a reminder says, read on its own day: "₱8,000.00 due tomorrow",
/// "₱549.00 will be recorded today", "₱36,500.00 expected on Nov 30".
/// Automatic ones that can't record (a deleted account or category) wait
/// for the user like manual ones.
String reminderBody(RecurringTemplate t, PlannedReminder r) {
  final ahead = r.remindOn.daysUntil(r.dueOn);
  final when = switch (ahead) {
    0 => 'today',
    1 => 'tomorrow',
    _ => 'on ${DateFormat(DateStyle.current.weekday).format(_noon(r.dueOn))}',
  };
  final amount = const MoneyFormatter().format(t.amount);
  if (t.autoPost && !t.missingReference) {
    return '$amount will be recorded $when';
  }
  final verb = t.type == TransactionType.income ? 'expected' : 'due';
  return '$amount $verb $when';
}

/// The notifications to schedule for [templates]: active ones with a
/// reminder, inside the planning window ([ReminderPlanner]), delivered at
/// [reminderTime] and still in the future at [now] (local time).
List<ReminderNotification> remindersFor(
  Iterable<RecurringTemplate> templates, {
  required CalendarDate today,
  required DateTime now,
}) {
  final byId = {
    for (final t in templates)
      if (t.active && t.input.remindDaysBefore != null) t.id: t,
  };
  final plan = ReminderPlanner.plan([
    for (final t in byId.values)
      ReminderSource(
        templateId: t.id,
        schedule: t.schedule,
        nextDueOn: t.nextDueOn,
        daysBefore: t.input.remindDaysBefore,
      ),
  ], today: today);
  return [
    for (final r in plan)
      if (reminderAt(r.remindOn) case final at when at.isAfter(now))
        ReminderNotification(
          id: r.notificationId,
          at: at,
          title: byId[r.templateId]!.name,
          body: reminderBody(byId[r.templateId]!, r),
          payload: r.templateId,
        ),
  ];
}

/// When a reminder planned for [day] is delivered: [reminderTime], local.
DateTime reminderAt(CalendarDate day) => DateTime(
  day.year,
  day.month,
  day.day,
  reminderTime.hour,
  reminderTime.minute,
);

DateTime _noon(CalendarDate day) => DateTime(day.year, day.month, day.day, 12);

/// Delivers reminders through the operating system. The app has one
/// implementation per platform plus a no-op where notifications are not
/// supported; tests use a fake.
abstract interface class ReminderScheduler {
  /// Replaces every scheduled reminder with [reminders]. Never throws:
  /// a failure leaves the previous schedule and is retried next time.
  Future<void> schedule(List<ReminderNotification> reminders);

  /// Asks the user to allow notifications where the platform requires it
  /// (Android 13+); true when they are allowed.
  Future<bool> requestPermission();

  /// Payloads ([ReminderNotification.payload]) of reminders tapped while
  /// the app is running.
  Stream<String> get opened;

  /// The payload of the reminder that launched the app, if any.
  Future<String?> launchedFrom();
}

/// For platforms without notifications: schedules nothing.
final class NoReminderScheduler implements ReminderScheduler {
  const NoReminderScheduler();

  @override
  Future<void> schedule(List<ReminderNotification> reminders) async {}

  @override
  Future<bool> requestPermission() async => false;

  @override
  Stream<String> get opened => const Stream.empty();

  @override
  Future<String?> launchedFrom() async => null;
}
