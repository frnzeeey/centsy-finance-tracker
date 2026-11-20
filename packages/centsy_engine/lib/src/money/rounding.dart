/// Rounding modes for exact rational -> integer conversion.
enum RoundingMode {
  /// 0.5 rounds away from zero (2.5 -> 3, -2.5 -> -3). Default for currency
  /// conversion because it matches what users expect from receipts.
  halfAwayFromZero,

  /// Banker's rounding (2.5 -> 2, 3.5 -> 4).
  halfEven,

  /// Toward zero (truncate).
  down,
}

/// Divides [numerator] by [denominator] exactly and rounds the quotient to an
/// integer using [mode].
BigInt roundDivide(
  BigInt numerator,
  BigInt denominator, {
  RoundingMode mode = RoundingMode.halfAwayFromZero,
}) {
  if (denominator == BigInt.zero) {
    throw ArgumentError.value(denominator, 'denominator', 'Must not be zero');
  }
  // Normalize sign onto the numerator.
  if (denominator.isNegative) {
    numerator = -numerator;
    denominator = -denominator;
  }
  final negative = numerator.isNegative;
  final absNum = numerator.abs();
  final q = absNum ~/ denominator;
  final r = absNum.remainder(denominator);

  var roundUp = false;
  if (r != BigInt.zero) {
    final twice = r * BigInt.two;
    switch (mode) {
      case RoundingMode.down:
        roundUp = false;
      case RoundingMode.halfAwayFromZero:
        roundUp = twice >= denominator;
      case RoundingMode.halfEven:
        roundUp = twice > denominator || (twice == denominator && q.isOdd);
    }
  }
  final magnitude = roundUp ? q + BigInt.one : q;
  return negative ? -magnitude : magnitude;
}
