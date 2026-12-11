import '../money/rounding.dart';

/// Order statistics on whole minor units, exact (BigInt where sums could
/// overflow) and rounded half away from zero like every other figure in
/// the engine. No binary fractions anywhere.
abstract final class IntegerStats {
  /// The median of [values]; with an even count, the mean of the middle
  /// two rounded half away from zero. Throws on an empty list.
  static int median(Iterable<int> values) {
    final sorted = values.toList()..sort();
    if (sorted.isEmpty) {
      throw ArgumentError.value(values, 'values', 'Must not be empty');
    }
    final mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[mid];
    return roundDivide(
      BigInt.from(sorted[mid - 1]) + BigInt.from(sorted[mid]),
      BigInt.two,
    ).toInt();
  }

  /// Median absolute deviation from the median: a spread measure that a
  /// single extreme value cannot move much.
  static int medianAbsoluteDeviation(Iterable<int> values) {
    final list = values.toList();
    final m = median(list);
    return median([for (final v in list) (v - m).abs()]);
  }

  /// ([value] − [base]) ÷ [base] in basis points (1% = 100), signed,
  /// rounded half away from zero. [base] must be positive.
  static int changeBasisPoints(int value, int base) {
    if (base <= 0) {
      throw ArgumentError.value(base, 'base', 'Must be positive');
    }
    return roundDivide(
      (BigInt.from(value) - BigInt.from(base)) * BigInt.from(10000),
      BigInt.from(base),
    ).toInt();
  }

  /// [part] ÷ [whole] in basis points, rounded half away from zero.
  /// [whole] must be positive.
  static int ratioBasisPoints(int part, int whole) {
    if (whole <= 0) {
      throw ArgumentError.value(whole, 'whole', 'Must be positive');
    }
    return roundDivide(
      BigInt.from(part) * BigInt.from(10000),
      BigInt.from(whole),
    ).toInt();
  }

  /// [value] × [times] ÷ [over], rounded half away from zero, without
  /// overflow in the product. [over] must be positive.
  static int scale(int value, int times, int over) {
    if (over <= 0) {
      throw ArgumentError.value(over, 'over', 'Must be positive');
    }
    return roundDivide(
      BigInt.from(value) * BigInt.from(times),
      BigInt.from(over),
    ).toInt();
  }
}
