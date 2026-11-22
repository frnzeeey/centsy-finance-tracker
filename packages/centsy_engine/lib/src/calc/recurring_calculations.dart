import '../ids/id_generator.dart';
import '../time/calendar_date.dart';
import '../time/recurrence_rule.dart';

/// When a recurring template repeats: its rule, anchored at [startsOn],
/// up to [endsOn] (included) if set.
final class RecurringSchedule {
  /// Throws [ArgumentError] if [endsOn] is before [startsOn].
  RecurringSchedule({required this.rule, required this.startsOn, this.endsOn}) {
    if (endsOn != null && endsOn!.isBefore(startsOn)) {
      throw ArgumentError.value(endsOn, 'endsOn', 'Before the start');
    }
  }

  final RecurrenceRule rule;
  final CalendarDate startsOn;
  final CalendarDate? endsOn;

  /// The first occurrence on or after [date]; null when the schedule has
  /// ended by then.
  CalendarDate? nextOnOrAfter(CalendarDate date) {
    final d = rule.firstOnOrAfter(startsOn, date);
    return d == null || (endsOn != null && d.isAfter(endsOn!)) ? null : d;
  }

  /// The first occurrence after [date].
  CalendarDate? nextAfter(CalendarDate date) =>
      date.year == 9999 && date.month == 12 && date.day == 31
      ? null
      : nextOnOrAfter(date.addDays(1));

  /// Up to [count] occurrences from [from] (included), in order.
  List<CalendarDate> upcoming(CalendarDate from, {int count = 3}) {
    final out = <CalendarDate>[];
    for (var d = nextOnOrAfter(from); d != null && out.length < count;) {
      out.add(d);
      d = nextAfter(d);
    }
    return out;
  }
}

/// Occurrences that have come due, and where the template's cursor moves.
final class DueOccurrences {
  const DueOccurrences(this.dates, this.nextDueOn);

  /// Due dates on or before today, oldest first (at most
  /// [RecurringCalculator.maxCatchUp]).
  final List<CalendarDate> dates;

  /// The first occurrence not in [dates]; null when the schedule has ended.
  final CalendarDate? nextDueOn;
}

/// Recurring transactions (FINANCIAL_ENGINE §3, recurring).
///
/// Each template keeps a cursor, `next_due_on`. Generation takes the
/// occurrences from the cursor up to today and moves the cursor past them.
/// Every occurrence has a deterministic id ([occurrenceId]) and key
/// ([occurrenceKey]), so generating twice, after a crash, or on two devices
/// writes the same row once.
abstract final class RecurringCalculator {
  /// Most occurrences one run catches up for one template (a daily
  /// template left for years); the rest follow on the next run.
  static const maxCatchUp = 100;

  /// What is due on [today] for a template whose cursor is [nextDueOn]
  /// (null: finished, nothing due).
  static DueOccurrences due(
    RecurringSchedule schedule, {
    required CalendarDate? nextDueOn,
    required CalendarDate today,
  }) {
    final dates = <CalendarDate>[];
    var d = nextDueOn == null ? null : schedule.nextOnOrAfter(nextDueOn);
    while (d != null && !d.isAfter(today) && dates.length < maxCatchUp) {
      dates.add(d);
      d = schedule.nextAfter(d);
    }
    return DueOccurrences(List.unmodifiable(dates), d);
  }

  /// The cursor for a new or edited template: the first occurrence on or
  /// after both the start and [today]. Past occurrences are never filled in
  /// (they may already be recorded by hand).
  static CalendarDate? firstDue(
    RecurringSchedule schedule, {
    required CalendarDate today,
  }) => schedule.nextOnOrAfter(
    schedule.startsOn.isAfter(today) ? schedule.startsOn : today,
  );

  /// The day to remind about an occurrence due on [dueOn], [daysBefore]
  /// days ahead (0 = the day itself); null without a reminder.
  static CalendarDate? remindOn(CalendarDate dueOn, int? daysBefore) {
    if (daysBefore == null) return null;
    if (daysBefore < 0) {
      throw ArgumentError.value(daysBefore, 'daysBefore', 'Must be >= 0');
    }
    return dueOn.addDays(-daysBefore);
  }

  /// The transaction id of [templateId]'s occurrence due on [dueOn].
  static String occurrenceId(String templateId, CalendarDate dueOn) =>
      uuidV5(templateId, dueOn.toIso());

  /// The unique `recurring_occurrence_key`: `template_id:YYYY-MM-DD` of the
  /// due date (kept when the transaction's own date is edited).
  static String occurrenceKey(String templateId, CalendarDate dueOn) =>
      '$templateId:${dueOn.toIso()}';
}
