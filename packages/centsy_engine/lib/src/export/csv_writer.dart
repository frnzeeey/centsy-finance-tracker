import '../money/money.dart';
import '../money/money_formatter.dart';

/// Writes CSV (RFC 4180) that spreadsheets open safely.
///
/// * Fields containing a comma, quote, CR or LF are quoted; quotes are
///   doubled.
/// * Rows end with CRLF.
/// * **CSV injection** (SECURITY_REQUIREMENTS §2): a text field starting with
///   `=`, `+`, `-`, `@`, a tab or a CR could run as a formula in Excel, so it
///   is prefixed with `'`. Columns listed in `numericColumns` are written as
///   plain numbers when they are one (`-1234.50`); anything else in them is
///   guarded like text.
final class CsvWriter {
  const CsvWriter({this.numericColumns = const {}});

  /// Zero-based indexes of columns that hold plain numbers.
  final Set<int> numericColumns;

  /// UTF-8 byte order mark, so Excel reads `₱` and other non-ASCII text
  /// correctly. Put once at the start of a file.
  static const bom = '﻿';

  static final _plainNumber = RegExp(r'^-?\d+(\.\d+)?$');
  static const _formulaStarts = {'=', '+', '-', '@', '\t', '\r'};

  /// One row, ending with CRLF.
  String row(List<String> fields) {
    final out = StringBuffer();
    for (var i = 0; i < fields.length; i++) {
      if (i > 0) out.write(',');
      out.write(field(fields[i], numeric: numericColumns.contains(i)));
    }
    out.write('\r\n');
    return out.toString();
  }

  /// One field, guarded and quoted as needed.
  static String field(String value, {bool numeric = false}) {
    var v = value;
    final isNumber = numeric && _plainNumber.hasMatch(v);
    if (!isNumber && v.isNotEmpty && _formulaStarts.contains(v[0])) {
      v = "'$v";
    }
    final needsQuotes =
        v.contains(',') ||
        v.contains('"') ||
        v.contains('\r') ||
        v.contains('\n');
    return needsQuotes ? '"${v.replaceAll('"', '""')}"' : v;
  }

  /// [money] as a plain number for a numeric column: `-1234.50`, no
  /// grouping, no symbol, ASCII minus, the currency's own decimals.
  static String amount(Money money) => const MoneyFormatter(
    groupSeparator: '',
    showSymbol: false,
    minusSign: '-',
  ).format(money);
}
