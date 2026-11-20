import 'currency.dart';
import 'decimal_text.dart';
import 'money.dart';
import 'rounding.dart';

/// An exact exchange rate: 1 unit (major) of [base] = [rateText] units of
/// [quote].
///
/// Stored as decimal text and evaluated with `BigInt` rational arithmetic,
/// so conversions never touch floating point.
final class ExchangeRate {
  ExchangeRate._(this.base, this.quote, this.rateText, this._dec);

  /// Creates a rate from decimal text such as `"58.125"`.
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
    return ExchangeRate._(base, quote, rateText.trim(), dec);
  }

  static const int maxSignificantDigits = 18;

  final Currency base;
  final Currency quote;
  final String rateText;
  final DecimalText _dec;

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
    //            = baseMinor * unscaled * 10^eq / (10^eb * 10^scale)
    final ten = BigInt.from(10);
    final numerator =
        BigInt.from(amount.minorUnits) *
        _dec.unscaled *
        ten.pow(quote.exponent);
    final denominator = ten.pow(base.exponent) * ten.pow(_dec.scale);
    final result = roundDivide(numerator, denominator, mode: mode);
    // On native platforms `isValidInt` is exactly the signed 64-bit range.
    if (!result.isValidInt) throw const MoneyOverflowException('convert');
    return Money(result.toInt(), quote);
  }

  @override
  String toString() => '1 ${base.code} = $rateText ${quote.code}';
}
