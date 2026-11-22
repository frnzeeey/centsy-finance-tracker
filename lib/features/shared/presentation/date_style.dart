import 'package:intl/intl.dart';

/// How dates are written (Settings → Date format, M3.9a). Only the order
/// and shape change; month names stay in words where they are already.
enum DateStyle {
  /// "Nov 22, 2026" (the default).
  monthFirst(
    long: 'MMM d, y',
    short: 'MMM d',
    weekday: 'EEE, MMM d',
    monthDay: 'MMM d',
  ),

  /// "22 Nov 2026".
  dayFirst(
    long: 'd MMM y',
    short: 'd MMM',
    weekday: 'EEE d MMM',
    monthDay: 'd MMM',
  ),

  /// "2026-11-22" (ISO 8601). Always with the year: "11-22" alone reads
  /// as a range or a fraction.
  iso(
    long: 'y-MM-dd',
    short: 'y-MM-dd',
    weekday: 'EEE y-MM-dd',
    monthDay: 'MM-dd',
  );

  const DateStyle({
    required this.long,
    required this.short,
    required this.weekday,
    required this.monthDay,
  });

  /// A full date: "Nov 22, 2026".
  final String long;

  /// A date in the current year: "Nov 22".
  final String short;

  /// A date in the current year with its weekday: "Sun, Nov 22".
  final String weekday;

  /// A day of the year without a year ("Every year on Nov 22").
  final String monthDay;

  /// The style dates are written in. Set by the app from the saved
  /// preference (CentsyApp), which rebuilds the screens when it changes;
  /// like `Intl.defaultLocale`, it is process-wide so that formatting
  /// helpers need no context.
  static DateStyle current = DateStyle.monthFirst;

  /// The saved value of [name]; the default for anything unknown (a value
  /// written by a newer version, or damaged).
  static DateStyle parse(String? name) =>
      DateStyle.values.where((s) => s.name == name).firstOrNull ?? monthFirst;

  /// [date] in this style's [long] pattern (used for examples in Settings).
  String format(DateTime date) => DateFormat(long).format(date);
}
