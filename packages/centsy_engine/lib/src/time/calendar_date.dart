/// A calendar date with no time zone: the financial date of a transaction.
///
/// Stored as `YYYY-MM-DD`. Months and budgets bucket by this value, so a
/// user travelling across time zones never sees transactions move between
/// months (FINANCIAL_ENGINE §4).
final class CalendarDate implements Comparable<CalendarDate> {
  /// Throws [ArgumentError] for impossible dates (e.g. Feb 30).
  CalendarDate(this.year, this.month, this.day) {
    if (year < 1 || year > 9999) {
      throw ArgumentError.value(year, 'year', 'Must be 1..9999');
    }
    if (month < 1 || month > 12) {
      throw ArgumentError.value(month, 'month', 'Must be 1..12');
    }
    if (day < 1 || day > daysInMonth(year, month)) {
      throw ArgumentError.value(day, 'day', 'Invalid for $year-$month');
    }
  }

  /// The local calendar date of [dateTime] (default: now, device local time).
  factory CalendarDate.today([DateTime? dateTime]) {
    final d = (dateTime ?? DateTime.now()).toLocal();
    return CalendarDate(d.year, d.month, d.day);
  }

  /// Parses strict `YYYY-MM-DD`. Throws [FormatException].
  factory CalendarDate.parse(String text) {
    final m = _pattern.firstMatch(text);
    if (m == null) throw FormatException('Expected YYYY-MM-DD', text);
    try {
      return CalendarDate(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    } on ArgumentError {
      throw FormatException('Not a real calendar date', text);
    }
  }

  static final _pattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  final int year;
  final int month;
  final int day;

  static bool isLeapYear(int y) => (y % 4 == 0 && y % 100 != 0) || y % 400 == 0;

  static int daysInMonth(int year, int month) => switch (month) {
    2 => isLeapYear(year) ? 29 : 28,
    4 || 6 || 9 || 11 => 30,
    _ => 31,
  };

  /// `YYYY-MM-DD`, the storage format.
  String toIso() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';

  /// The date [epochDay] days after 1970-01-01 (negative: before).
  /// Pure integer arithmetic (Hinnant's civil-from-days), so no time zone
  /// or daylight-saving change can shift a day.
  factory CalendarDate.fromEpochDay(int epochDay) {
    final z = epochDay + 719468;
    final era = (z >= 0 ? z : z - 146096) ~/ 146097;
    final doe = z - era * 146097;
    final yoe = (doe - doe ~/ 1460 + doe ~/ 36524 - doe ~/ 146096) ~/ 365;
    final doy = doe - (365 * yoe + yoe ~/ 4 - yoe ~/ 100);
    final mp = (5 * doy + 2) ~/ 153;
    final day = doy - (153 * mp + 2) ~/ 5 + 1;
    final month = mp < 10 ? mp + 3 : mp - 9;
    final year = yoe + era * 400 + (month <= 2 ? 1 : 0);
    return CalendarDate(year, month, day);
  }

  /// Days since 1970-01-01 (negative before it).
  int get epochDay {
    final y = month <= 2 ? year - 1 : year;
    final era = (y >= 0 ? y : y - 399) ~/ 400;
    final yoe = y - era * 400;
    final doy = (153 * ((month + 9) % 12) + 2) ~/ 5 + day - 1;
    final doe = yoe * 365 + yoe ~/ 4 - yoe ~/ 100 + doy;
    return era * 146097 + doe - 719468;
  }

  /// ISO weekday: 1 = Monday … 7 = Sunday.
  int get weekday => (epochDay + 3) % 7 + 1;

  CalendarDate addDays(int days) =>
      days == 0 ? this : CalendarDate.fromEpochDay(epochDay + days);

  /// Whole days from this date to [other] (negative if [other] is earlier).
  int daysUntil(CalendarDate other) => other.epochDay - epochDay;

  bool isAfter(CalendarDate other) => compareTo(other) > 0;
  bool isBefore(CalendarDate other) => compareTo(other) < 0;

  @override
  int compareTo(CalendarDate other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      other is CalendarDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => toIso();
}

/// A local wall-clock time with minute precision, stored as `HH:MM`.
final class ClockTime {
  ClockTime(this.hour, this.minute) {
    if (hour < 0 || hour > 23) {
      throw ArgumentError.value(hour, 'hour', 'Must be 0..23');
    }
    if (minute < 0 || minute > 59) {
      throw ArgumentError.value(minute, 'minute', 'Must be 0..59');
    }
  }

  /// Parses strict `HH:MM`. Throws [FormatException].
  factory ClockTime.parse(String text) {
    final m = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(text);
    if (m == null) throw FormatException('Expected HH:MM', text);
    try {
      return ClockTime(int.parse(m[1]!), int.parse(m[2]!));
    } on ArgumentError {
      throw FormatException('Not a valid time', text);
    }
  }

  final int hour;
  final int minute;

  String toHm() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  @override
  bool operator ==(Object other) =>
      other is ClockTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() => toHm();
}
