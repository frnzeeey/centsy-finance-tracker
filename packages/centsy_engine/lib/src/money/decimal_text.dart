/// Exact parsing of decimal text into an unscaled integer and a scale.
///
/// `"1,234.50"` -> unscaled 123450, scale 2. No floating point is involved.
final class DecimalText {
  const DecimalText(this.unscaled, this.scale);

  final BigInt unscaled;
  final int scale;

  /// Parses [input].
  ///
  /// Accepts an optional leading sign (`+`, `-`, or U+2212 `−`), digits,
  /// optional [groupSeparator]s between digits of the integer part, and one
  /// optional [decimalSeparator]. Surrounding whitespace is ignored.
  ///
  /// Returns null if the text is not a well-formed decimal.
  static DecimalText? tryParse(
    String input, {
    String decimalSeparator = '.',
    String groupSeparator = ',',
  }) {
    var s = input.trim();
    if (s.isEmpty) return null;

    var negative = false;
    final first = s[0];
    if (first == '-' || first == '−') {
      negative = true;
      s = s.substring(1);
    } else if (first == '+') {
      s = s.substring(1);
    }
    if (s.isEmpty) return null;

    final parts = s.split(decimalSeparator);
    if (parts.length > 2) return null;

    final intPart = parts[0];
    final fracPart = parts.length == 2 ? parts[1] : '';
    if (intPart.isEmpty && fracPart.isEmpty) return null;
    if (parts.length == 2 && fracPart.isEmpty) return null; // "12."

    final intDigits = _validateGrouped(intPart, groupSeparator);
    if (intDigits == null) return null;
    if (!_allDigits(fracPart)) return null;

    final digits = (intDigits.isEmpty ? '0' : intDigits) + fracPart;
    var value = BigInt.parse(digits);
    if (negative) value = -value;
    return DecimalText(value, fracPart.length);
  }

  /// Returns the digits of [s] with valid group separators removed, or null
  /// if grouping is malformed. Groups must be exactly 3 digits after the
  /// first group (1-3 digits), and ungrouped input is also accepted.
  static String? _validateGrouped(String s, String sep) {
    if (s.isEmpty) return '';
    if (sep.isEmpty || !s.contains(sep)) {
      return _allDigits(s) ? s : null;
    }
    final groups = s.split(sep);
    final head = groups.first;
    if (head.isEmpty || head.length > 3 || !_allDigits(head)) return null;
    for (final g in groups.skip(1)) {
      if (g.length != 3 || !_allDigits(g)) return null;
    }
    return groups.join();
  }

  static bool _allDigits(String s) {
    for (var i = 0; i < s.length; i++) {
      final c = s.codeUnitAt(i);
      if (c < 0x30 || c > 0x39) return false;
    }
    return true;
  }
}
