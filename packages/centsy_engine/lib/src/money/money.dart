import 'currency.dart';
import 'decimal_text.dart';

/// Thrown when an arithmetic result does not fit in a signed 64-bit integer.
final class MoneyOverflowException implements Exception {
  const MoneyOverflowException(this.operation);
  final String operation;
  @override
  String toString() =>
      'MoneyOverflowException: $operation exceeds 64-bit range';
}

/// Thrown when two amounts of different currencies are combined.
final class CurrencyMismatchException implements Exception {
  const CurrencyMismatchException(this.left, this.right);
  final Currency left;
  final Currency right;
  @override
  String toString() =>
      'CurrencyMismatchException: cannot combine ${left.code} and ${right.code}';
}

/// Why a money string was rejected.
enum MoneyFormatError {
  /// Not a well-formed number (empty, letters, bad grouping, ...).
  invalid,

  /// More decimal places than the currency allows. Centsy rejects rather
  /// than silently rounding user input.
  excessPrecision,

  /// Outside the 64-bit minor-unit range.
  outOfRange,
}

final class MoneyFormatException implements Exception {
  const MoneyFormatException(this.input, this.error);
  final String input;
  final MoneyFormatError error;
  @override
  String toString() => 'MoneyFormatException(${error.name}): "$input"';
}

final BigInt _int64Max = BigInt.parse('9223372036854775807');
final BigInt _int64Min = BigInt.parse('-9223372036854775808');

bool _fitsInt64(BigInt v) => v >= _int64Min && v <= _int64Max;

/// An exact monetary amount: integer minor units plus a currency.
///
/// ₱150.75 is `Money(15075, Currencies.php)`. Never constructed from or
/// converted to `double`. Arithmetic across currencies throws
/// [CurrencyMismatchException]; arithmetic overflow throws
/// [MoneyOverflowException] instead of wrapping.
final class Money implements Comparable<Money> {
  const Money(this.minorUnits, this.currency);

  /// Zero in [currency].
  const Money.zero(this.currency) : minorUnits = 0;

  /// Signed amount in minor units (centavos for PHP).
  final int minorUnits;
  final Currency currency;

  /// Parses user or file input like `"1,234.56"` or `"-150"`.
  ///
  /// Throws [MoneyFormatException]. Input with more decimals than
  /// [Currency.exponent] is rejected, not rounded.
  factory Money.parse(
    String input,
    Currency currency, {
    String decimalSeparator = '.',
    String groupSeparator = ',',
  }) {
    final dec = DecimalText.tryParse(
      input,
      decimalSeparator: decimalSeparator,
      groupSeparator: groupSeparator,
    );
    if (dec == null) {
      throw MoneyFormatException(input, MoneyFormatError.invalid);
    }
    if (dec.scale > currency.exponent) {
      // Allow trailing zeros beyond the exponent ("1.500" for PHP).
      final excess = dec.scale - currency.exponent;
      final divisor = BigInt.from(10).pow(excess);
      if (dec.unscaled.remainder(divisor) != BigInt.zero) {
        throw MoneyFormatException(input, MoneyFormatError.excessPrecision);
      }
      final minor = dec.unscaled ~/ divisor;
      if (!_fitsInt64(minor)) {
        throw MoneyFormatException(input, MoneyFormatError.outOfRange);
      }
      return Money(minor.toInt(), currency);
    }
    final minor =
        dec.unscaled * BigInt.from(10).pow(currency.exponent - dec.scale);
    if (!_fitsInt64(minor)) {
      throw MoneyFormatException(input, MoneyFormatError.outOfRange);
    }
    return Money(minor.toInt(), currency);
  }

  /// Like [Money.parse] but returns null on failure.
  static Money? tryParse(
    String input,
    Currency currency, {
    String decimalSeparator = '.',
    String groupSeparator = ',',
  }) {
    try {
      return Money.parse(
        input,
        currency,
        decimalSeparator: decimalSeparator,
        groupSeparator: groupSeparator,
      );
    } on MoneyFormatException {
      return null;
    }
  }

  /// Sums [amounts]. All must share [currency].
  static Money sum(Iterable<Money> amounts, Currency currency) {
    var total = Money.zero(currency);
    for (final m in amounts) {
      total += m;
    }
    return total;
  }

  bool get isZero => minorUnits == 0;
  bool get isNegative => minorUnits < 0;
  bool get isPositive => minorUnits > 0;

  Money get abs => isNegative ? -this : this;

  void _checkSame(Money other) {
    if (other.currency != currency) {
      throw CurrencyMismatchException(currency, other.currency);
    }
  }

  Money operator +(Money other) {
    _checkSame(other);
    final a = minorUnits;
    final b = other.minorUnits;
    final r = a + b;
    // Overflow iff both operands share a sign that the result lacks.
    if (((a ^ r) & (b ^ r)) < 0) throw const MoneyOverflowException('add');
    return Money(r, currency);
  }

  Money operator -(Money other) {
    _checkSame(other);
    final a = minorUnits;
    final b = other.minorUnits;
    final r = a - b;
    if (((a ^ b) & (a ^ r)) < 0) {
      throw const MoneyOverflowException('subtract');
    }
    return Money(r, currency);
  }

  Money operator -() {
    final r = BigInt.from(minorUnits);
    if (!_fitsInt64(-r)) throw const MoneyOverflowException('negate');
    return Money(-minorUnits, currency);
  }

  /// Multiplies by an integer quantity (e.g. 3 × ₱45.00).
  Money times(int factor) {
    final r = BigInt.from(minorUnits) * BigInt.from(factor);
    if (!_fitsInt64(r)) throw const MoneyOverflowException('multiply');
    return Money(r.toInt(), currency);
  }

  bool operator <(Money other) => compareTo(other) < 0;
  bool operator <=(Money other) => compareTo(other) <= 0;
  bool operator >(Money other) => compareTo(other) > 0;
  bool operator >=(Money other) => compareTo(other) >= 0;

  @override
  int compareTo(Money other) {
    _checkSame(other);
    return minorUnits.compareTo(other.minorUnits);
  }

  /// Splits this amount in proportion to [ratios] so the parts always sum
  /// exactly to this amount (largest-remainder method).
  ///
  /// Ratios must be non-negative with a positive sum. Leftover minor units go
  /// to the parts with the largest fractional remainders; ties go to the
  /// earlier index, so results are deterministic.
  ///
  /// `₱100.00.allocate([1, 1, 1])` -> `[33.34, 33.33, 33.33]`.
  List<Money> allocate(List<int> ratios) {
    if (ratios.isEmpty) {
      throw ArgumentError.value(ratios, 'ratios', 'Must not be empty');
    }
    var ratioSum = BigInt.zero;
    for (final r in ratios) {
      if (r < 0) {
        throw ArgumentError.value(ratios, 'ratios', 'Must be non-negative');
      }
      ratioSum += BigInt.from(r);
    }
    if (ratioSum == BigInt.zero) {
      throw ArgumentError.value(ratios, 'ratios', 'Sum must be positive');
    }

    final negative = isNegative;
    final total = BigInt.from(minorUnits).abs();
    final shares = <BigInt>[];
    final remainders = <BigInt>[];
    var allocated = BigInt.zero;
    for (final r in ratios) {
      final product = total * BigInt.from(r);
      final share = product ~/ ratioSum;
      shares.add(share);
      remainders.add(product.remainder(ratioSum));
      allocated += share;
    }

    var leftover = (total - allocated).toInt();
    final order = List<int>.generate(ratios.length, (i) => i)
      ..sort((i, j) {
        final c = remainders[j].compareTo(remainders[i]);
        return c != 0 ? c : i.compareTo(j);
      });
    for (final i in order) {
      if (leftover == 0) break;
      if (ratios[i] == 0) continue;
      shares[i] += BigInt.one;
      leftover--;
    }

    return [
      for (final s in shares)
        Money(negative ? -s.toInt() : s.toInt(), currency),
    ];
  }

  /// Splits into [parts] near-equal amounts that sum exactly to this amount.
  List<Money> split(int parts) {
    if (parts <= 0) throw ArgumentError.value(parts, 'parts', 'Must be > 0');
    return allocate(List<int>.filled(parts, 1));
  }

  /// Plain machine-readable decimal, e.g. `-1234.56`. No symbol or grouping.
  /// Used for CSV export and storage-independent interchange.
  String toDecimalString() {
    final negative = minorUnits < 0;
    final digits = BigInt.from(minorUnits).abs().toString();
    final exp = currency.exponent;
    String body;
    if (exp == 0) {
      body = digits;
    } else {
      final padded = digits.padLeft(exp + 1, '0');
      final cut = padded.length - exp;
      body = '${padded.substring(0, cut)}.${padded.substring(cut)}';
    }
    return negative ? '-$body' : body;
  }

  @override
  bool operator ==(Object other) =>
      other is Money &&
      other.minorUnits == minorUnits &&
      other.currency == currency;

  @override
  int get hashCode => Object.hash(minorUnits, currency);

  @override
  String toString() => '${toDecimalString()} ${currency.code}';
}
