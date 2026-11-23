import 'currency.dart';
import 'decimal_text.dart';
import 'money.dart';
import 'rounding.dart';

/// An exact exchange rate: 1 unit (major) of [base] = [rateText] units of
/// [quote] (or, for an [isInverse] rate, 1 [base] = 1 ÷ [rateText] [quote]).
///
/// Held as a `BigInt` fraction and evaluated with rational arithmetic, so
/// conversions never touch floating point, and inverting a rate is exact.
final class ExchangeRate {
  ExchangeRate._(
    this.base,
    this.quote,
    this.rateText,
    this._numerator,
    this._denominator, {
    this.isInverse = false,
  });

  /// Creates a rate from decimal text such as `"58.125"`. [rateText] keeps
  /// one spelling of it: no leading or trailing zeros (`"058.10"` is
  /// `"58.1"`, `".5"` is `"0.5"`).
  ///
  /// Throws [ArgumentError] if the text is malformed, not positive, or has
  /// more than [maxSignificantDigits] significant digits.
  factory ExchangeRate.parse(Currency base, Currency quote, String rateText) {
    if (base == quote) {
      throw ArgumentError('Base and quote currency must differ');
    }
    final dec = DecimalText.tryParse(rateText, groupSeparator: '');
    if (dec == null || dec.unscaled <= BigInt.zero) {
      throw ArgumentError.value(
        rateText,
        'rateText',
        'Must be a positive decimal',
      );
    }
    final significant = dec.unscaled.toString().replaceFirst(RegExp('^0+'), '');
    if (significant.length > maxSignificantDigits) {
      throw ArgumentError.value(
        rateText,
        'rateText',
        'At most $maxSignificantDigits significant digits',
      );
    }
    return ExchangeRate._(
      base,
      quote,
      _decimalText(dec.unscaled, dec.scale),
      dec.unscaled,
      BigInt.from(10).pow(dec.scale),
    );
  }

  /// The rate a currency exchange used: 1 [from] currency = [to] ÷ [from],
  /// rounded half away from zero to at most [maxDecimals] decimals
  /// (trailing zeros dropped). Null when either amount is not positive, or
  /// the rounded rate is zero or too long to store.
  ///
  /// `implied(US$100.00, ₱5,812.50)` is `1 USD = 58.125 PHP`.
  static ExchangeRate? implied(Money from, Money to, {int maxDecimals = 6}) {
    if (!from.isPositive || !to.isPositive || from.currency == to.currency) {
      return null;
    }
    final ten = BigInt.from(10);
    // rate = (to / 10^eq) / (from / 10^eb), scaled by 10^maxDecimals.
    final unscaled = roundDivide(
      BigInt.from(to.minorUnits) *
          ten.pow(from.currency.exponent) *
          ten.pow(maxDecimals),
      BigInt.from(from.minorUnits) * ten.pow(to.currency.exponent),
    );
    if (unscaled == BigInt.zero) return null;
    try {
      return ExchangeRate.parse(
        from.currency,
        to.currency,
        _decimalText(unscaled, maxDecimals),
      );
    } on ArgumentError {
      return null;
    }
  }

  static const int maxSignificantDigits = 18;

  final Currency base;
  final Currency quote;

  /// The decimal text of the stored rate. For an [isInverse] rate, the text
  /// of the rate it inverts (1 [quote] = [rateText] [base]).
  final String rateText;

  /// Whether this rate was derived by inverting a stored one.
  final bool isInverse;

  final BigInt _numerator;
  final BigInt _denominator;

  /// The same rate the other way round: 1 [quote] = 1 ÷ rate [base]. Exact.
  ExchangeRate get inverse => ExchangeRate._(
    quote,
    base,
    rateText,
    _denominator,
    _numerator,
    isInverse: !isInverse,
  );

  /// Converts [amount] (in [base]) into [quote], rounding the exact result
  /// to the quote currency's minor units with [mode].
  Money convert(
    Money amount, {
    RoundingMode mode = RoundingMode.halfAwayFromZero,
  }) {
    if (amount.currency != base) {
      throw CurrencyMismatchException(base, amount.currency);
    }
    // quoteMinor = baseMinor / 10^eb * rate * 10^eq
    //            = baseMinor * numerator * 10^eq / (10^eb * denominator)
    final ten = BigInt.from(10);
    final numerator =
        BigInt.from(amount.minorUnits) * _numerator * ten.pow(quote.exponent);
    final denominator = ten.pow(base.exponent) * _denominator;
    final result = roundDivide(numerator, denominator, mode: mode);
    // On native platforms `isValidInt` is exactly the signed 64-bit range.
    if (!result.isValidInt) throw const MoneyOverflowException('convert');
    return Money(result.toInt(), quote);
  }

  /// The same rate (same currencies, equal value), however it was written.
  @override
  bool operator ==(Object other) =>
      other is ExchangeRate &&
      other.base == base &&
      other.quote == quote &&
      other._numerator * _denominator == _numerator * other._denominator;

  @override
  int get hashCode {
    final g = _numerator.gcd(_denominator);
    return Object.hash(base, quote, _numerator ~/ g, _denominator ~/ g);
  }

  @override
  String toString() => isInverse
      ? '1 ${base.code} = 1 / $rateText ${quote.code}'
      : '1 ${base.code} = $rateText ${quote.code}';
}

/// [unscaled] ÷ 10^[scale] as decimal text, trailing fractional zeros
/// dropped (`58125000, 6` → `58.125`).
String _decimalText(BigInt unscaled, int scale) {
  final negative = unscaled.isNegative;
  var digits = unscaled.abs().toString();
  if (scale > 0) {
    digits = digits.padLeft(scale + 1, '0');
    final whole = digits.substring(0, digits.length - scale);
    final fraction = digits
        .substring(digits.length - scale)
        .replaceFirst(RegExp(r'0+$'), '');
    digits = fraction.isEmpty ? whole : '$whole.$fraction';
  }
  return negative ? '-$digits' : digits;
}
