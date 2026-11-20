import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

void main() {
  group('CalendarDate', () {
    test('valid dates, leap years, ISO round trip', () {
      for (final s in [
        '2026-11-21',
        '2024-02-29',
        '2000-02-29',
        '0001-01-01',
        '9999-12-31',
      ]) {
        expect(CalendarDate.parse(s).toIso(), s);
      }
      expect(CalendarDate.isLeapYear(1900), isFalse);
      expect(CalendarDate.isLeapYear(2000), isTrue);
      expect(CalendarDate.daysInMonth(2026, 2), 28);
      expect(CalendarDate.daysInMonth(2026, 4), 30);
    });

    test('rejects impossible or malformed dates', () {
      for (final s in [
        '2026-02-29',
        '1900-02-29',
        '2026-13-01',
        '2026-00-10',
        '2026-04-31',
        '2026-1-01',
        '26-01-01',
        '2026/01/01',
        '2026-01-01T00:00',
        '',
        '0000-01-01',
      ]) {
        expect(() => CalendarDate.parse(s), throwsFormatException, reason: s);
      }
      expect(() => CalendarDate(2026, 2, 30), throwsArgumentError);
    });

    test('ordering and equality', () {
      final a = CalendarDate(2026, 1, 31);
      final b = CalendarDate(2026, 2, 1);
      expect(a.isBefore(b), isTrue);
      expect(b.isAfter(a), isTrue);
      expect(a, CalendarDate.parse('2026-01-31'));
      expect({a, CalendarDate(2026, 1, 31)}, hasLength(1));
      expect([b, a]..sort(), [a, b]);
    });

    test('today uses the local calendar date', () {
      expect(
        CalendarDate.today(DateTime(2026, 11, 21, 23, 59)),
        CalendarDate(2026, 11, 21),
      );
    });
  });

  group('ClockTime', () {
    test('parse/format', () {
      expect(ClockTime.parse('08:05').toHm(), '08:05');
      expect(ClockTime.parse('23:59'), ClockTime(23, 59));
      for (final s in ['24:00', '8:05', '12:60', '12:00:00', '']) {
        expect(() => ClockTime.parse(s), throwsFormatException, reason: s);
      }
    });
  });

  group('UuidV7Generator', () {
    final pattern = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );

    test('format, version 7, RFC variant, embedded timestamp', () {
      final clock = FixedClock(1763700000123);
      final gen = UuidV7Generator(clock: clock);
      final id = gen.newId();
      expect(id, matches(pattern));
      expect(id.length, 36);
      expect(UuidV7Generator.timestampOf(id), 1763700000123);
    });

    test('unique across many ids in the same millisecond', () {
      final gen = UuidV7Generator(clock: FixedClock(1763700000000));
      final ids = {for (var i = 0; i < 20000; i++) gen.newId()};
      expect(ids, hasLength(20000));
    });

    test('sorts by time across milliseconds', () {
      final clock = FixedClock(1763700000000);
      final gen = UuidV7Generator(clock: clock, random: Random(1));
      final ids = <String>[];
      for (var i = 0; i < 100; i++) {
        ids.add(gen.newId());
        clock.advance(const Duration(milliseconds: 1));
      }
      expect(List.of(ids)..sort(), ids);
    });

    test('rejects clocks outside the 48-bit range', () {
      expect(
        () => UuidV7Generator(clock: FixedClock(-1)).newId(),
        throwsStateError,
      );
    });
  });
}
