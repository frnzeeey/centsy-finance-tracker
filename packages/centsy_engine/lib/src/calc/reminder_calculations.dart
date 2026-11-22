import '../time/calendar_date.dart';
import 'recurring_calculations.dart';

/// A recurring template as reminders see it: where its schedule stands
/// and how many days ahead to remind (null: no reminder).
final class ReminderSource {
  const ReminderSource({
    required this.templateId,
    required this.schedule,
    required this.nextDueOn,
    required this.daysBefore,
  });

  final String templateId;
  final RecurringSchedule schedule;

  /// The template's cursor; null once it has ended.
  final CalendarDate? nextDueOn;
  final int? daysBefore;
}

/// One reminder to deliver on [remindOn] about [templateId]'s occurrence
/// due on [dueOn].
final class PlannedReminder {
  const PlannedReminder({
    required this.templateId,
    required this.dueOn,
    required this.remindOn,
  });

  final String templateId;
  final CalendarDate dueOn;
  final CalendarDate remindOn;

  /// A stable, positive 31-bit id for this occurrence's notification
  /// (FNV-1a of `templateId:YYYY-MM-DD`), so planning twice gives the
  /// same ids and a reschedule replaces rather than duplicates.
  int get notificationId {
    var hash = 0x811c9dc5;
    for (final unit in '$templateId:${dueOn.toIso()}'.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }

  @override
  bool operator ==(Object other) =>
      other is PlannedReminder &&
      other.templateId == templateId &&
      other.dueOn == dueOn &&
      other.remindOn == remindOn;

  @override
  int get hashCode => Object.hash(templateId, dueOn, remindOn);

  @override
  String toString() => 'PlannedReminder($templateId, due $dueOn, $remindOn)';
}

/// Which reminders to schedule (ADR-031). The app replans on every start,
/// resume and template change, so the plan only has to reach the next
/// time the app is likely to open: a bounded window, never every future
/// occurrence (platforms cap pending notifications).
abstract final class ReminderPlanner {
  /// How far ahead reminders are scheduled, counted from today.
  static const horizonDays = 35;

  /// Most reminders scheduled at once, nearest first.
  static const maxReminders = 48;

  /// Reminders falling on [today] through [today] + [horizonDays], for
  /// occurrences not yet recorded or skipped (from each cursor on),
  /// ordered by reminder day, then due day, then template id; at most
  /// [maxReminders]. Reminders whose day has passed are left out: the
  /// app shows overdue items itself. Callers pass active templates only.
  static List<PlannedReminder> plan(
    Iterable<ReminderSource> sources, {
    required CalendarDate today,
    int horizonDays = ReminderPlanner.horizonDays,
    int maxReminders = ReminderPlanner.maxReminders,
  }) {
    final last = today.addDays(horizonDays);
    final out = <PlannedReminder>[];
    for (final s in sources) {
      final before = s.daysBefore;
      final cursor = s.nextDueOn;
      if (before == null || cursor == null) continue;
      // Only occurrences due from `today + before` to `last + before` are
      // reminded within the window; starting there also skips years of
      // missed occurrences of a long-unopened daily template.
      final firstDue = today.addDays(before);
      final lastDue = last.addDays(before);
      var due = s.schedule.nextOnOrAfter(
        cursor.isAfter(firstDue) ? cursor : firstDue,
      );
      while (due != null && !due.isAfter(lastDue)) {
        out.add(
          PlannedReminder(
            templateId: s.templateId,
            dueOn: due,
            remindOn: RecurringCalculator.remindOn(due, before)!,
          ),
        );
        due = s.schedule.nextAfter(due);
      }
    }
    out.sort((a, b) {
      final byDay = a.remindOn.compareTo(b.remindOn);
      if (byDay != 0) return byDay;
      final byDue = a.dueOn.compareTo(b.dueOn);
      return byDue != 0 ? byDue : a.templateId.compareTo(b.templateId);
    });
    return out.length <= maxReminders
        ? List.unmodifiable(out)
        : List.unmodifiable(out.take(maxReminders));
  }
}
