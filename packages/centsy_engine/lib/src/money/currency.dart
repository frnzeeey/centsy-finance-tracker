/// An ISO 4217 currency with the number of minor-unit digits it uses.
///
/// Equality is by [code] only.
final class Currency {
  const Currency._(this.code, this.exponent, this.symbol, this.name);

  /// ISO 4217 alphabetic code, e.g. `PHP`.
  final String code;

  /// Number of minor-unit digits: PHP 2, JPY 0, KWD 3.
  final int exponent;

  /// Display symbol, e.g. `₱`.
  final String symbol;

  /// English display name.
  final String name;

  /// 10^[exponent] as an integer, e.g. 100 for PHP.
  int get minorPerMajor => _pow10(exponent);

  @override
  bool operator ==(Object other) => other is Currency && other.code == code;

  @override
  int get hashCode => code.hashCode;

  @override
  String toString() => code;
}

int _pow10(int n) {
  var r = 1;
  for (var i = 0; i < n; i++) {
    r *= 10;
  }
  return r;
}

/// Registry of supported currencies.
///
/// This is reference data shipped with the app. Extend it here; never infer
/// an exponent at runtime.
abstract final class Currencies {
  static const php = Currency._('PHP', 2, '₱', 'Philippine Peso');
  static const usd = Currency._('USD', 2, r'$', 'US Dollar');
  static const eur = Currency._('EUR', 2, '€', 'Euro');
  static const gbp = Currency._('GBP', 2, '£', 'British Pound');
  static const jpy = Currency._('JPY', 0, '¥', 'Japanese Yen');
  static const krw = Currency._('KRW', 0, '₩', 'South Korean Won');
  static const cny = Currency._('CNY', 2, 'CN¥', 'Chinese Yuan');
  static const hkd = Currency._('HKD', 2, r'HK$', 'Hong Kong Dollar');
  static const sgd = Currency._('SGD', 2, r'S$', 'Singapore Dollar');
  static const aud = Currency._('AUD', 2, r'A$', 'Australian Dollar');
  static const cad = Currency._('CAD', 2, r'CA$', 'Canadian Dollar');
  static const aed = Currency._('AED', 2, 'AED', 'UAE Dirham');
  static const sar = Currency._('SAR', 2, 'SAR', 'Saudi Riyal');
  static const qar = Currency._('QAR', 2, 'QAR', 'Qatari Riyal');
  static const kwd = Currency._('KWD', 3, 'KWD', 'Kuwaiti Dinar');
  static const bhd = Currency._('BHD', 3, 'BHD', 'Bahraini Dinar');
  static const myr = Currency._('MYR', 2, 'RM', 'Malaysian Ringgit');
  static const thb = Currency._('THB', 2, '฿', 'Thai Baht');
  static const idr = Currency._('IDR', 2, 'Rp', 'Indonesian Rupiah');
  static const vnd = Currency._('VND', 0, '₫', 'Vietnamese Dong');
  static const twd = Currency._('TWD', 2, r'NT$', 'New Taiwan Dollar');
  static const nzd = Currency._('NZD', 2, r'NZ$', 'New Zealand Dollar');
  static const chf = Currency._('CHF', 2, 'CHF', 'Swiss Franc');

  /// Default base currency for new profiles.
  static const defaultBase = php;

  static const List<Currency> all = [
    php, usd, eur, gbp, jpy, krw, cny, hkd, sgd, aud, cad, aed, sar, qar, //
    kwd, bhd, myr, thb, idr, vnd, twd, nzd, chf,
  ];

  static final Map<String, Currency> _byCode = {for (final c in all) c.code: c};

  /// Returns the currency for [code], or null if unsupported.
  static Currency? tryByCode(String code) => _byCode[code.toUpperCase()];

  /// Returns the currency for [code]. Throws [ArgumentError] if unsupported.
  static Currency byCode(String code) =>
      tryByCode(code) ??
      (throw ArgumentError.value(code, 'code', 'Unsupported currency'));
}
