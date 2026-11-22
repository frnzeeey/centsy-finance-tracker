import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

CalendarDate d(String iso) => CalendarDate.parse(iso);
final today = d('2026-11-21');

ReminderSource source(
  String id, {
  RecurrenceRule? rule,
  CalendarDate? starts,
  CalendarDate? ends,
  required CalendarDate? next,
  required int? before,
}) => ReminderSource(
  templateId: id,
  schedule: RecurringSchedule(
    rule: rule ?? RecurrenceRule.monthly(day: 25),
    startsOn: starts ?? d('2026-01-25'),
    endsOn: ends,
  ),
  nextDueOn: next,
  daysBefore: before,
);

List<String> describe(List<PlannedReminder> rs) => [
  for (final r in rs) '${r.templateId} ${r.dueOn} ${r.remindOn}',
];

void main() {
  test('monthly bill: each due date in the window, days ahead', () {
    final plan = ReminderPlanner.plan([
      source('net', next: d('2026-11-25'), before: 2),
    ], today: today);
    // Window: Nov 21 .. Dec 26. Dec 25 reminds Dec 23; Jan 25 is outside.
    expect(describe(plan), [
      'net 2026-11-25 2026-11-23',
      'net 2026-12-25 2026-12-23',
    ]);
  });

  test('on the day itself, and a reminder falling today', () {
    expect(
      describe(
        ReminderPlanner.plan([
          source('a', next: d('2026-11-25'), before: 0),
          source(
            'b',
            rule: RecurrenceRule.monthly(day: 24),
            next: d('2026-11-24'),
            before: 3,
          ),
        ], today: today),
      ),
      [
        'b 2026-11-24 2026-11-21',
        'a 2026-11-25 2026-11-25',
        'b 2026-12-24 2026-12-21',
        'a 2026-12-25 2026-12-25',
      ],
    );
  });

  test('no reminder, ended, or a reminder day already passed', () {
    final plan = ReminderPlanner.plan([
      source('off', next: d('2026-11-25'), before: null),
      source('ended', next: null, before: 1),
      // Due Nov 22, reminded 3 days ahead (Nov 19): passed. Dec 22 stays.
      source(
        'late',
        rule: RecurrenceRule.monthly(day: 22),
        next: d('2026-11-22'),
        before: 3,
      ),
    ], today: today);
    expect(describe(plan), ['late 2026-12-22 2026-12-19']);
  });

  test(
    'an overdue cursor: only future reminders, without walking the past',
    () {
      // A daily template last opened years ago, due since 2020.
      final daily = source(
        'daily',
        rule: RecurrenceRule(frequency: RecurrenceFrequency.daily),
        starts: d('2020-01-01'),
        next: d('2020-01-01'),
        before: 0,
      );
      final plan = ReminderPlanner.plan([daily], today: today);
      expect(plan.first.dueOn, today);
      expect(plan.length, ReminderPlanner.horizonDays + 1);
      expect(plan.last.remindOn, today.addDays(ReminderPlanner.horizonDays));
    },
  );

  test('stops at the end date', () {
    final plan = ReminderPlanner.plan([
      source(
        'w',
        rule: RecurrenceRule.weekly(weekdays: {1}),
        starts: d('2026-11-02'),
        ends: d('2026-12-07'),
        next: d('2026-11-23'),
        before: 1,
      ),
    ], today: today);
    expect(
      [for (final r in plan) r.dueOn.toIso()],
      ['2026-11-23', '2026-11-30', '2026-12-07'],
    );
  });

  test('ordered by reminder day, due day, id; capped nearest first', () {
    final sources = [
      for (final id in ['c', 'a', 'b'])
        source(
          id,
          rule: RecurrenceRule(frequency: RecurrenceFrequency.daily),
          starts: d('2026-01-01'),
          next: today,
          before: 0,
        ),
    ];
    final plan = ReminderPlanner.plan(sources, today: today, maxReminders: 5);
    expect(describe(plan), [
      'a 2026-11-21 2026-11-21',
      'b 2026-11-21 2026-11-21',
      'c 2026-11-21 2026-11-21',
      'a 2026-11-22 2026-11-22',
      'b 2026-11-22 2026-11-22',
    ]);
    expect(
      ReminderPlanner.plan(sources, today: today).length,
      ReminderPlanner.maxReminders,
    );
    // Same reminder day, different due days: the earlier due comes first.
    expect(
      describe(
        ReminderPlanner.plan(
          [
            source(
              'x',
              next: d('2026-11-30'),
              before: 5,
              starts: d('2026-01-30'),
              rule: RecurrenceRule.monthly(day: 30),
            ),
            source('y', next: d('2026-11-25'), before: 0),
          ],
          today: today,
          horizonDays: 4,
        ),
      ),
      ['y 2026-11-25 2026-11-25', 'x 2026-11-30 2026-11-25'],
    );
  });

  test('a custom window', () {
    expect(
      ReminderPlanner.plan(
        [source('a', next: d('2026-11-25'), before: 0)],
        today: today,
        horizonDays: 3,
      ),
      isEmpty,
    );
  });

  group('notification ids', () {
    test('stable, positive, 31-bit, and equal plans compare equal', () {
      final r = PlannedReminder(
        templateId: 'tpl',
        dueOn: d('2026-11-25'),
        remindOn: d('2026-11-24'),
      );
      // FNV-1a of "tpl:2026-11-25", masked to 31 bits.
      expect(r.notificationId, r.notificationId);
      expect(r.notificationId, inInclusiveRange(0, 0x7fffffff));
      final same = PlannedReminder(
        templateId: 'tpl',
        dueOn: d('2026-11-25'),
        remindOn: d('2026-11-24'),
      );
      expect(same, r);
      expect(same.hashCode, r.hashCode);
      expect(r.toString(), contains('tpl'));
      expect(
        r ==
            PlannedReminder(
              templateId: 'tpl',
              dueOn: d('2026-11-25'),
              remindOn: d('2026-11-23'),
            ),
        isFalse,
      );
    });

    test('known value (FNV-1a reference)', () {
      // FNV-1a 32-bit of "a:2026-01-01" computed independently below.
      var h = 0x811c9dc5;
      for (final c in 'a:2026-01-01'.codeUnits) {
        h ^= c;
        h = (h * 16777619) % 4294967296;
      }
      expect(
        PlannedReminder(
          templateId: 'a',
          dueOn: d('2026-01-01'),
          remindOn: d('2026-01-01'),
        ).notificationId,
        h & 0x7fffffff,
      );
    });

    test('distinct across many occurrences', () {
      final rnd = Random(7);
      final ids = <int>{};
      var count = 0;
      for (var t = 0; t < 50; t++) {
        final template = List.generate(
          16,
          (_) => rnd.nextInt(16).toRadixString(16),
        ).join();
        for (var i = 0; i < 100; i++) {
          final due = d('2026-01-01').addDays(i);
          ids.add(
            PlannedReminder(
              templateId: template,
              dueOn: due,
              remindOn: due,
            ).notificationId,
          );
          count++;
        }
      }
      expect(ids.length, count);
    });
  });
}
