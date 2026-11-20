import 'money.dart';

/// How the sign of an amount is shown.
enum SignDisplay {
  /// Minus for negatives only: `−₱5.00`, `₱5.00`.
  auto,

  /// Plus or minus always (zero unsigned): `+₱5.00`, `−₱5.00`.
  always,

  /// No sign: `₱5.00` for both. Use only when meaning is carried elsewhere.
  never,
}

/// Formats [Money] for display without floating point.
///
/// Locale-sensitive formatting (e.g. Filipino, European separators) is
/// configured through the separators; the default matches en-PH.
final class MoneyFormatter {
  const MoneyFormatter({
    this.decimalSeparator = '.',
    this.groupSeparator = ',',
    this.showSymbol = true,
    this.signDisplay = SignDisplay.auto,
    this.minusSign = '−',
  });

  final String decimalSeparator;
  final String groupSeparator;
  final bool showSymbol;
  final SignDisplay signDisplay;

  /// Typographic minus by default. Use `-` for plain-text contexts.
  final String minusSign;

  String format(Money money) {
    final exp = money.currency.exponent;
    final digits = BigInt.from(money.minorUnits).abs().toString();
    final padded = digits.padLeft(exp + 1, '0');
    final cut = padded.length - exp;
    final intPart = _group(padded.substring(0, cut));
    final number = exp == 0
        ? intPart
        : '$intPart$decimalSeparator${padded.substring(cut)}';

    var body = number;
    if (showSymbol) {
      final symbol = money.currency.symbol;
      body = _isAlphabetic(symbol) ? '$symbol $number' : '$symbol$number';
    }

    final sign = switch (signDisplay) {
      SignDisplay.never => '',
      SignDisplay.auto => money.isNegative ? minusSign : '',
      SignDisplay.always =>
        money.isNegative ? minusSign : (money.isPositive ? '+' : ''),
    };
    return '$sign$body';
  }

  String _group(String s) {
    if (groupSeparator.isEmpty || s.length <= 3) return s;
    final buf = StringBuffer();
    final lead = s.length % 3;
    if (lead > 0) buf.write(s.substring(0, lead));
    for (var i = lead; i < s.length; i += 3) {
      if (buf.isNotEmpty) buf.write(groupSeparator);
      buf.write(s.substring(i, i + 3));
    }
    return buf.toString();
  }

  static bool _isAlphabetic(String s) {
    for (final r in s.runes) {
      final isLetter = (r >= 0x41 && r <= 0x5A) || (r >= 0x61 && r <= 0x7A);
      if (!isLetter) return false;
    }
    return s.isNotEmpty;
  }
}
