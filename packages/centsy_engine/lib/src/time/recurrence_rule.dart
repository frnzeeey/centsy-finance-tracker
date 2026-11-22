import 'calendar_date.dart';

/// How often a recurring transaction repeats.
enum RecurrenceFrequency {
  daily('DAILY'),
  weekly('WEEKLY'),
  monthly('MONTHLY'),
  yearly('YEARLY');

  const RecurrenceFrequency(this.code);

  /// The RRULE `FREQ` value.
  final String code;
}

/// A repeat pattern: a small subset of RFC 5545 RRULE (`FREQ`, `INTERVAL`,
/// `BYMONTHDAY`, `BYDAY`), stored as text (DATABASE_SCHEMA,
/// recurring_templates.rule). Dates only, so time zones and daylight-saving
/// changes can never move an occurrence (TESTING_STRATEGY: recurring).
///
/// Occurrences are anchored at a start date:
/// - daily: every [interval] days from the start;
/// - weekly: on [weekdays] (default: the start's weekday) of every
///   [interval]th week, counting from the start's week (weeks start Monday);
/// - monthly: on [monthDay] (default: the start's day) of every
///   [interval]th month. A day the month doesn't have becomes its last day
///   (the 31st falls on Feb 28, then Mar 31 again: no drift);
/// - yearly: on the start's month and day every [interval] years (Feb 29
///   falls on Feb 28 in other years).
///
/// Never earlier than the start.
final class RecurrenceRule {
  /// Throws [ArgumentError] for an invalid combination.
  RecurrenceRule({
    required this.frequency,
    this.interval = 1,
    this.monthDay,
    Set<int>? weekdays,
  }) : weekdays = weekdays == null
           ? null
           : Set.unmodifiable(weekdays.toList()..sort()) {
    if (interval < 1 || interval > maxInterval) {
      throw ArgumentError.value(interval, 'interval', 'Must be 1..99');
    }
    if (monthDay != null &&
        (frequency != RecurrenceFrequency.monthly ||
            monthDay! < 1 ||
            monthDay! > 31)) {
      throw ArgumentError.value(monthDay, 'monthDay', 'Monthly only, 1..31');
    }
    final days = this.weekdays;
    if (days != null &&
        (frequency != RecurrenceFrequency.weekly ||
            days.isEmpty ||
            days.any((d) => d < 1 || d > 7))) {
      throw ArgumentError.value(weekdays, 'weekdays', 'Weekly only, 1..7');
    }
  }

  RecurrenceRule.monthly({int interval = 1, int? day})
    : this(
        frequency: RecurrenceFrequency.monthly,
        interval: interval,
        monthDay: day,
      );

  RecurrenceRule.weekly({int interval = 1, Set<int>? weekdays})
    : this(
        frequency: RecurrenceFrequency.weekly,
        interval: interval,
        weekdays: weekdays,
      );

  /// Parses the stored text, e.g. `FREQ=MONTHLY;INTERVAL=1;BYMONTHDAY=31`.
  /// Throws [FormatException] for anything outside the subset.
  factory RecurrenceRule.parse(String text) {
    final parts = <String, String>{};
    for (final part in text.split(';')) {
      final kv = part.split('=');
      if (kv.length != 2 || parts.containsKey(kv[0])) {
        throw FormatException('Bad RRULE part', text);
      }
      parts[kv[0]] = kv[1];
    }
    try {
      final freqCode = parts.remove('FREQ');
      final freq = RecurrenceFrequency.values.firstWhere(
        (f) => f.code == freqCode,
        orElse: () => throw FormatException('Unknown FREQ', text),
      );
      final interval = parts.remove('INTERVAL');
      final monthDay = parts.remove('BYMONTHDAY');
      final byDay = parts.remove('BYDAY');
      if (parts.isNotEmpty) throw FormatException('Unsupported part', text);
      return RecurrenceRule(
        frequency: freq,
        interval: interval == null ? 1 : _int(interval, text),
        monthDay: monthDay == null ? null : _int(monthDay, text),
        weekdays: byDay == null
            ? null
            : {
                for (final d in byDay.split(','))
                  _days.contains(d)
                      ? _days.indexOf(d) + 1
                      : throw FormatException('Unknown BYDAY', text),
              },
      );
    } on ArgumentError catch (e) {
      throw FormatException('Invalid RRULE: ${e.message}', text);
    }
  }

  static const maxInterval = 99;
  static const _days = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];

  // 9999-12-31, the last date CalendarDate allows.
  static const _lastEpochDay = 2932896;

  static int _int(String s, String text) {
    if (!RegExp(r'^[1-9]\d{0,2}$').hasMatch(s)) {
      throw FormatException('Bad number', text);
    }
    return int.parse(s);
  }

  final RecurrenceFrequency frequency;
  final int interval;

  /// Monthly only: the day of the month (1..31, clamped to month end).
  final int? monthDay;

  /// Weekly only: ISO weekdays (1 = Monday … 7 = Sunday), sorted.
  final Set<int>? weekdays;

  /// Canonical stored text: `FREQ`, `INTERVAL`, then `BYMONTHDAY`/`BYDAY`.
  String toRrule() => [
    'FREQ=${frequency.code}',
    'INTERVAL=$interval',
    if (monthDay != null) 'BYMONTHDAY=$monthDay',
    if (weekdays != null)
      'BYDAY=${weekdays!.map((d) => _days[d - 1]).join(',')}',
  ].join(';');

  /// Every occurrence anchored at [start], in order (lazily; it ends only
  /// at year 9999).
  Iterable<CalendarDate> occurrences(CalendarDate start) sync* {
    switch (frequency) {
      case RecurrenceFrequency.daily:
        for (var e = start.epochDay; e <= _lastEpochDay; e += interval) {
          yield CalendarDate.fromEpochDay(e);
        }
      case RecurrenceFrequency.weekly:
        final days = weekdays ?? {start.weekday};
        final monday = start.addDays(1 - start.weekday);
        for (var week = 0; ; week += interval) {
          for (final wd in days) {
            final offset = week * 7 + wd - 1;
            if (monday.epochDay + offset > _lastEpochDay) return;
            final d = monday.addDays(offset);
            if (!d.isBefore(start)) yield d;
          }
        }
      case RecurrenceFrequency.monthly:
        final day = monthDay ?? start.day;
        for (var k = 0; ; k += interval) {
          final m0 = start.month - 1 + k;
          final year = start.year + m0 ~/ 12;
          if (year > 9999) return;
          final d = _clamped(year, m0 % 12 + 1, day);
          if (!d.isBefore(start)) yield d;
        }
      case RecurrenceFrequency.yearly:
        for (var year = start.year; year <= 9999; year += interval) {
          yield _clamped(year, start.month, start.day);
        }
    }
  }

  /// The first occurrence anchored at [start] on or after [date], or null
  /// if none is left before year 10000.
  CalendarDate? firstOnOrAfter(CalendarDate start, CalendarDate date) {
    if (!date.isAfter(start)) return occurrences(start).firstOrNull;
    if (frequency == RecurrenceFrequency.daily) {
      // Jump straight there: k = ceil(days / interval).
      final k = (start.daysUntil(date) + interval - 1) ~/ interval;
      final epoch = start.epochDay + k * interval;
      return epoch > _lastEpochDay ? null : CalendarDate.fromEpochDay(epoch);
    }
    for (final d in occurrences(start)) {
      if (!d.isBefore(date)) return d;
    }
    return null;
  }

  static CalendarDate _clamped(int year, int month, int day) {
    final last = CalendarDate.daysInMonth(year, month);
    return CalendarDate(year, month, day > last ? last : day);
  }

  @override
  bool operator ==(Object other) =>
      other is RecurrenceRule && other.toRrule() == toRrule();

  @override
  int get hashCode => toRrule().hashCode;

  @override
  String toString() => toRrule();
}
