import 'package:centsy_engine/centsy_engine.dart';
import 'package:intl/intl.dart';

import '../../shared/presentation/view_models.dart';
import '../../shared/presentation/widgets.dart';
import '../data/recurring_repository.dart';

const _weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// "1st", "2nd", "3rd", "11th", "22nd", "31st".
String ordinal(int n) {
  final suffix = n % 100 >= 11 && n % 100 <= 13
      ? 'th'
      : switch (n % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        };
  return '$n$suffix';
}

/// The repeat pattern in words: "Every day", "Every 2 weeks on Mon, Thu",
/// "Monthly on the 31st (last day in shorter months)", "Every year on
/// Mar 5". Defaults (weekday, day of month, date) come from [startsOn].
String scheduleText(RecurrenceRule rule, CalendarDate startsOn) {
  final n = rule.interval;
  switch (rule.frequency) {
    case RecurrenceFrequency.daily:
      return n == 1 ? 'Every day' : 'Every $n days';
    case RecurrenceFrequency.weekly:
      final days = (rule.weekdays ?? {startsOn.weekday}).toList()..sort();
      final names = days.map((d) => _weekdayNames[d - 1]).join(', ');
      return n == 1 ? 'Weekly on $names' : 'Every $n weeks on $names';
    case RecurrenceFrequency.monthly:
      final day = rule.monthDay ?? startsOn.day;
      final short = day > 28 ? ' (last day in shorter months)' : '';
      return n == 1
          ? 'Monthly on the ${ordinal(day)}$short'
          : 'Every $n months on the ${ordinal(day)}$short';
    case RecurrenceFrequency.yearly:
      final date = DateFormat(
        'MMM d',
      ).format(DateTime(2000, startsOn.month, startsOn.day));
      return n == 1 ? 'Every year on $date' : 'Every $n years on $date';
  }
}

/// Where a template stands, in words: "Paused", "Ended", "Due today",
/// "Due Nov 18 · 3 days ago", "Records Nov 30 · in 9 days" (automatic) or
/// "Due Nov 30 · in 9 days" (confirmed by hand).
String nextDueText(RecurringTemplate t, CalendarDate today) {
  final next = t.nextDueOn;
  if (t.isPaused) return 'Paused';
  if (next == null) return 'Ended';
  if (next == today) {
    return t.autoPost && !t.missingReference ? 'Records today' : 'Due today';
  }
  final verb = t.autoPost && next.isAfter(today) ? 'Records' : 'Due';
  return '$verb ${shortDate(next)} · ${relativeDays(next, today)}';
}

/// Whether [t] waits for the user: due (or overdue) and not recorded
/// automatically, or automatic but unable to record.
bool needsAction(RecurringTemplate t, CalendarDate today) =>
    t.active && !t.nextDueOn!.isAfter(today);

/// The Recurring screen: templates grouped by what they need.
final class RecurringViewModel {
  const RecurringViewModel({
    required this.due,
    required this.upcoming,
    required this.paused,
    required this.ended,
    required this.freeLimit,
  });

  /// Due today or earlier and waiting to be recorded or skipped, oldest
  /// first.
  final List<RecurringTemplate> due;

  /// Active and not due yet, next first.
  final List<RecurringTemplate> upcoming;
  final List<RecurringTemplate> paused;

  /// Past their end date: kept for their history.
  final List<RecurringTemplate> ended;

  /// Active templates the plan includes; null when unlimited (Pro).
  final int? freeLimit;

  int get activeCount => due.length + upcoming.length;

  bool get isEmpty =>
      due.isEmpty && upcoming.isEmpty && paused.isEmpty && ended.isEmpty;

  /// More active templates than the plan includes (possible while limits
  /// are not enforced, FREEMIUM_STRATEGY §6).
  bool get overLimit => freeLimit != null && activeCount > freeLimit!;
}

/// Groups [templates] (already ordered next due first) for the screen
/// (pure).
RecurringViewModel recurringViewModelOf(
  List<RecurringTemplate> templates, {
  required CalendarDate today,
  required int? freeLimit,
}) => RecurringViewModel(
  due: [
    for (final t in templates)
      if (needsAction(t, today)) t,
  ],
  upcoming: [
    for (final t in templates)
      if (t.active && !needsAction(t, today)) t,
  ],
  paused: [
    for (final t in templates)
      if (t.isPaused) t,
  ],
  ended: [
    for (final t in templates)
      if (!t.isPaused && t.ended) t,
  ],
  freeLimit: freeLimit,
);

/// How many days ahead the dashboard's "Coming up" looks.
const upcomingWindowDays = 14;

/// How many rows "Coming up" shows at most.
const upcomingMax = 5;

/// The dashboard's "Coming up": the next occurrence of each active
/// template due within [upcomingWindowDays] (overdue ones included), next
/// first, at most [upcomingMax].
List<UpcomingBill> upcomingBillsOf(
  List<RecurringTemplate> templates,
  CalendarDate today,
) {
  final until = today.addDays(upcomingWindowDays);
  final soon = [
    for (final t in templates)
      if (t.active && !t.nextDueOn!.isAfter(until)) t,
  ]..sort((a, b) => a.nextDueOn!.compareTo(b.nextDueOn!));
  return [
    for (final t in soon.take(upcomingMax))
      UpcomingBill(
        title: t.name,
        dueOn: t.nextDueOn!,
        amount: t.amount,
        icon: t.categoryIcon ?? _typeIcon(t.type),
        templateId: t.id,
        kind: switch (t.type) {
          TransactionType.income => TxKind.income,
          TransactionType.transfer => TxKind.transfer,
          _ => TxKind.expense,
        },
        caption: nextDueText(t, today),
        needsAction: needsAction(t, today),
      ),
  ];
}

String _typeIcon(TransactionType type) => switch (type) {
  TransactionType.transfer => 'swap_horiz',
  TransactionType.income => 'payments',
  _ => 'receipt_long',
};
