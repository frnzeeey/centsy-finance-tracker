import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

CalendarDate d(String iso) => CalendarDate.parse(iso);
List<String> isos(Iterable<CalendarDate> dates) => [
  for (final x in dates) x.toIso(),
];

void main() {
  group('CalendarDate arithmetic', () {
    test('epoch days and weekdays match DateTime for 1900..2100', () {
      var day = DateTime.utc(1900);
      final end = DateTime.utc(2101);
      var expected = day.difference(DateTime.utc(1970)).inDays;
      while (day.isBefore(end)) {
        final c = CalendarDate(day.year, day.month, day.day);
        expect(c.epochDay, expected, reason: c.toIso());
        expect(CalendarDate.fromEpochDay(expected), c);
        expect(c.weekday, day.weekday, reason: c.toIso());
        day = day.add(const Duration(days: 1));
        expected++;
      }
    });

    test('extremes, addDays and daysUntil', () {
      expect(d('1970-01-01').epochDay, 0);
      expect(d('9999-12-31').epochDay, 2932896);
      expect(
        CalendarDate.fromEpochDay(d('0001-01-01').epochDay),
        d('0001-01-01'),
      );
      expect(d('2026-02-28').addDays(1), d('2026-03-01'));
      expect(d('2028-02-28').addDays(1), d('2028-02-29'));
      expect(d('2026-01-01').addDays(-1), d('2025-12-31'));
      expect(d('2026-11-22').addDays(0), d('2026-11-22'));
      expect(d('2026-11-22').daysUntil(d('2027-11-22')), 365);
      expect(d('2027-11-22').daysUntil(d('2026-11-22')), -365);
    });
  });

  group('uuidV5', () {
    const dns = '6ba7b810-9dad-11d1-80b4-00c04fd430c8';

    test('matches RFC 9562 / reference implementations', () {
      expect(
        uuidV5(dns, 'www.example.com'),
        '2ed6657d-e927-568b-95e1-2665a8aea6a2',
      );
      expect(uuidV5(dns, 'python.org'), '886313e1-3b8a-5372-9b90-0c9aee199e5d');
    });

    test('rejects a namespace that is not a UUID', () {
      for (final bad in [
        '',
        'not-a-uuid',
        '6ba7b8109dad11d180b400c04fd430c8',
      ]) {
        expect(() => uuidV5(bad, 'x'), throwsArgumentError, reason: bad);
      }
    });
  });

  group('RecurrenceRule text', () {
    test('canonical round trip', () {
      for (final text in [
        'FREQ=DAILY;INTERVAL=3',
        'FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,FR',
        'FREQ=MONTHLY;INTERVAL=1;BYMONTHDAY=31',
        'FREQ=MONTHLY;INTERVAL=1',
        'FREQ=YEARLY;INTERVAL=1',
      ]) {
        expect(RecurrenceRule.parse(text).toRrule(), text);
      }
      // Order and defaults normalise.
      expect(
        RecurrenceRule.parse('BYDAY=FR,MO;FREQ=WEEKLY').toRrule(),
        'FREQ=WEEKLY;INTERVAL=1;BYDAY=MO,FR',
      );
      expect(
        RecurrenceRule.monthly(day: 15),
        RecurrenceRule.parse('FREQ=MONTHLY;BYMONTHDAY=15'),
      );
    });

    test('rejects text outside the subset', () {
      for (final bad in [
        '',
        'FREQ=HOURLY',
        'FREQ=MONTHLY;FREQ=MONTHLY',
        'FREQ=MONTHLY;COUNT=3',
        'FREQ=MONTHLY;INTERVAL=0',
        'FREQ=MONTHLY;INTERVAL=100',
        'FREQ=MONTHLY;INTERVAL=01',
        'FREQ=MONTHLY;BYMONTHDAY=32',
        'FREQ=WEEKLY;BYMONTHDAY=3',
        'FREQ=MONTHLY;BYDAY=MO',
        'FREQ=WEEKLY;BYDAY=XX',
        'FREQ=WEEKLY;BYDAY=',
        'FREQ',
      ]) {
        expect(
          () => RecurrenceRule.parse(bad),
          throwsFormatException,
          reason: bad,
        );
      }
      expect(() => RecurrenceRule.weekly(weekdays: {}), throwsArgumentError);
      expect(() => RecurrenceRule.weekly(weekdays: {8}), throwsArgumentError);
    });
  });

  group('occurrences', () {
    test('monthly on the 31st clamps to month end without drifting', () {
      final rule = RecurrenceRule.monthly(day: 31);
      expect(isos(rule.occurrences(d('2026-01-31')).take(5)), [
        '2026-01-31',
        '2026-02-28',
        '2026-03-31',
        '2026-04-30',
        '2026-05-31',
      ]);
      // Without BYMONTHDAY the start's day is used, also clamped.
      expect(
        isos(RecurrenceRule.monthly().occurrences(d('2027-12-31')).take(3)),
        ['2027-12-31', '2028-01-31', '2028-02-29'],
      );
    });

    test('monthly: day before the start begins next month; interval', () {
      expect(
        isos(
          RecurrenceRule.monthly(day: 15).occurrences(d('2026-01-20')).take(2),
        ),
        ['2026-02-15', '2026-03-15'],
      );
      expect(
        isos(
          RecurrenceRule.monthly(
            interval: 3,
          ).occurrences(d('2026-11-30')).take(3),
        ),
        ['2026-11-30', '2027-02-28', '2027-05-30'],
      );
    });

    test('weekly: chosen weekdays every other week, from the start', () {
      // 2026-11-18 is a Wednesday: its own week's Monday is skipped.
      final rule = RecurrenceRule.weekly(interval: 2, weekdays: {1, 5});
      expect(isos(rule.occurrences(d('2026-11-18')).take(4)), [
        '2026-11-20',
        '2026-11-30',
        '2026-12-04',
        '2026-12-14',
      ]);
      expect(
        isos(RecurrenceRule.weekly().occurrences(d('2026-11-18')).take(2)),
        ['2026-11-18', '2026-11-25'],
      );
    });

    test('daily and yearly (Feb 29 falls on Feb 28)', () {
      expect(
        isos(
          RecurrenceRule(
            frequency: RecurrenceFrequency.daily,
            interval: 3,
          ).occurrences(d('2026-02-27')).take(3),
        ),
        ['2026-02-27', '2026-03-02', '2026-03-05'],
      );
      expect(
        isos(
          RecurrenceRule(
            frequency: RecurrenceFrequency.yearly,
          ).occurrences(d('2024-02-29')).take(5),
        ),
        ['2024-02-29', '2025-02-28', '2026-02-28', '2027-02-28', '2028-02-29'],
      );
    });

    test('dates only: daylight-saving changes never skip or repeat a day', () {
      final rule = RecurrenceRule(frequency: RecurrenceFrequency.daily);
      final days = rule.occurrences(d('2026-03-01')).take(300).toList();
      for (var i = 1; i < days.length; i++) {
        expect(days[i - 1].daysUntil(days[i]), 1);
      }
    });

    test('end at year 9999', () {
      for (final freq in RecurrenceFrequency.values) {
        final rule = RecurrenceRule(frequency: freq);
        final last = rule.occurrences(d('9999-12-01')).toList();
        expect(last, isNotEmpty);
        expect(last.last.year, 9999);
        expect(
          rule.firstOnOrAfter(d('9999-12-01'), d('9999-12-31')),
          anyOf(isNull, d('9999-12-31')),
        );
      }
      expect(
        RecurrenceRule(
          frequency: RecurrenceFrequency.daily,
          interval: 7,
        ).firstOnOrAfter(d('9999-12-27'), d('9999-12-30')),
        isNull,
      );
    });

    test('firstOnOrAfter equals the first occurrence on or after (random)', () {
      final random = Random(42);
      for (var i = 0; i < 400; i++) {
        final freq = RecurrenceFrequency.values[random.nextInt(4)];
        final rule = RecurrenceRule(
          frequency: freq,
          interval: 1 + random.nextInt(4),
          monthDay: freq == RecurrenceFrequency.monthly && random.nextBool()
              ? 1 + random.nextInt(31)
              : null,
          weekdays: freq == RecurrenceFrequency.weekly && random.nextBool()
              ? {for (var k = 0; k < 3; k++) 1 + random.nextInt(7)}
              : null,
        );
        final start = CalendarDate.fromEpochDay(19000 + random.nextInt(2000));
        final date = start.addDays(random.nextInt(900) - 100);
        final all = rule.occurrences(start).take(1000).toList();
        for (var k = 1; k < all.length; k++) {
          expect(all[k].isAfter(all[k - 1]), isTrue, reason: '$rule $start');
        }
        expect(all.first.isBefore(start), isFalse);
        expect(
          rule.firstOnOrAfter(start, date),
          all.firstWhere((x) => !x.isBefore(date)),
          reason: '$rule from $start on/after $date',
        );
      }
    });
  });

  group('RecurringSchedule', () {
    final rent = RecurringSchedule(
      rule: RecurrenceRule.monthly(day: 1),
      startsOn: d('2026-01-01'),
      endsOn: d('2026-12-31'),
    );

    test('ends on endsOn; upcoming; end before start rejected', () {
      expect(rent.nextOnOrAfter(d('2026-11-22')), d('2026-12-01'));
      expect(rent.nextAfter(d('2026-12-01')), isNull);
      expect(isos(rent.upcoming(d('2026-10-02'))), [
        '2026-11-01',
        '2026-12-01',
      ]);
      expect(
        () => RecurringSchedule(
          rule: RecurrenceRule.monthly(),
          startsOn: d('2026-02-01'),
          endsOn: d('2026-01-31'),
        ),
        throwsArgumentError,
      );
      expect(
        RecurringSchedule(
          rule: RecurrenceRule.monthly(),
          startsOn: d('9999-12-31'),
        ).nextAfter(d('9999-12-31')),
        isNull,
      );
    });
  });

  group('RecurringCalculator', () {
    final monthly = RecurringSchedule(
      rule: RecurrenceRule.monthly(day: 31),
      startsOn: d('2026-01-31'),
    );

    test('catches up every missed occurrence, then moves the cursor', () {
      final due = RecurringCalculator.due(
        monthly,
        nextDueOn: d('2026-08-31'),
        today: d('2026-11-22'),
      );
      expect(isos(due.dates), ['2026-08-31', '2026-09-30', '2026-10-31']);
      expect(due.nextDueOn, d('2026-11-30'));
      // A second run from the moved cursor finds nothing new.
      final again = RecurringCalculator.due(
        monthly,
        nextDueOn: due.nextDueOn,
        today: d('2026-11-22'),
      );
      expect(again.dates, isEmpty);
      expect(again.nextDueOn, d('2026-11-30'));
    });

    test('due on the day itself; finished and ended schedules', () {
      expect(
        isos(
          RecurringCalculator.due(
            monthly,
            nextDueOn: d('2026-11-30'),
            today: d('2026-11-30'),
          ).dates,
        ),
        ['2026-11-30'],
      );
      final none = RecurringCalculator.due(
        monthly,
        nextDueOn: null,
        today: d('2026-11-30'),
      );
      expect(none.dates, isEmpty);
      expect(none.nextDueOn, isNull);
      final ending = RecurringCalculator.due(
        RecurringSchedule(
          rule: RecurrenceRule.monthly(day: 31),
          startsOn: d('2026-01-31'),
          endsOn: d('2026-10-31'),
        ),
        nextDueOn: d('2026-09-30'),
        today: d('2026-11-22'),
      );
      expect(isos(ending.dates), ['2026-09-30', '2026-10-31']);
      expect(ending.nextDueOn, isNull);
    });

    test('catch-up is capped per run; the rest come next run', () {
      final daily = RecurringSchedule(
        rule: RecurrenceRule(frequency: RecurrenceFrequency.daily),
        startsOn: d('2026-01-01'),
      );
      final first = RecurringCalculator.due(
        daily,
        nextDueOn: d('2026-01-01'),
        today: d('2026-11-22'),
      );
      expect(first.dates, hasLength(RecurringCalculator.maxCatchUp));
      expect(first.nextDueOn, d('2026-04-11'));
      final second = RecurringCalculator.due(
        daily,
        nextDueOn: first.nextDueOn,
        today: d('2026-11-22'),
      );
      expect(second.dates.first, d('2026-04-11'));
      expect({...first.dates, ...second.dates}, hasLength(200));
    });

    test('first due never fills in the past', () {
      expect(
        RecurringCalculator.firstDue(monthly, today: d('2026-11-22')),
        d('2026-11-30'),
      );
      expect(
        RecurringCalculator.firstDue(monthly, today: d('2025-06-01')),
        d('2026-01-31'),
      );
      expect(
        RecurringCalculator.firstDue(
          RecurringSchedule(
            rule: RecurrenceRule.monthly(),
            startsOn: d('2026-01-01'),
            endsOn: d('2026-06-30'),
          ),
          today: d('2026-11-22'),
        ),
        isNull,
      );
    });

    test('reminder day', () {
      expect(RecurringCalculator.remindOn(d('2026-12-01'), null), isNull);
      expect(RecurringCalculator.remindOn(d('2026-12-01'), 0), d('2026-12-01'));
      expect(RecurringCalculator.remindOn(d('2026-12-01'), 3), d('2026-11-28'));
      expect(
        () => RecurringCalculator.remindOn(d('2026-12-01'), -1),
        throwsArgumentError,
      );
    });

    test('occurrence ids are deterministic per template and date', () {
      const t1 = '0193a1b2-c3d4-7e5f-8a6b-7c8d9e0f1a2b';
      const t2 = '0193a1b2-c3d4-7e5f-8a6b-7c8d9e0f1a2c';
      final id = RecurringCalculator.occurrenceId(t1, d('2026-12-01'));
      expect(RecurringCalculator.occurrenceId(t1, d('2026-12-01')), id);
      expect(RecurringCalculator.occurrenceId(t1, d('2027-01-01')), isNot(id));
      expect(RecurringCalculator.occurrenceId(t2, d('2026-12-01')), isNot(id));
      expect(
        id,
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-5[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          ),
        ),
      );
      expect(
        RecurringCalculator.occurrenceKey(t1, d('2026-12-01')),
        '$t1:2026-12-01',
      );
    });
  });
}
