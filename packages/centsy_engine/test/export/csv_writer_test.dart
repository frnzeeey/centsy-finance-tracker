import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

void main() {
  group('CsvWriter', () {
    test('plain fields and CRLF', () {
      expect(const CsvWriter().row(['a', 'b c', '']), 'a,b c,\r\n');
      expect(const CsvWriter().row([]), '\r\n');
    });

    test('quotes commas, quotes and line breaks', () {
      expect(CsvWriter.field('Food, drinks'), '"Food, drinks"');
      expect(CsvWriter.field('5" screen'), '"5"" screen"');
      expect(CsvWriter.field('line\nbreak'), '"line\nbreak"');
      expect(CsvWriter.field('cr\rhere'), '"cr\rhere"');
    });

    test('guards text that would run as a formula', () {
      for (final s in ['=1+1', '+63 917', '-x', '@SUM(A1)', '\tx', '\rx']) {
        expect(CsvWriter.field(s), startsWith(s.startsWith('\r') ? '"' : "'"));
      }
      expect(CsvWriter.field('=HYPERLINK("x")'), '"\'=HYPERLINK(""x"")"');
      expect(CsvWriter.field('safe = text'), 'safe = text');
    });

    test('numeric columns keep plain numbers and guard anything else', () {
      const w = CsvWriter(numericColumns: {1});
      expect(w.row(['-5', '-1234.50']), "'-5,-1234.50\r\n");
      expect(w.row(['x', '12']), 'x,12\r\n');
      expect(w.row(['x', '-=1']), "x,'-=1\r\n");
      expect(w.row(['x', '-1e5']), "x,'-1e5\r\n");
      expect(w.row(['x', '']), 'x,\r\n');
    });

    test('amounts use the currency decimals, no grouping, ASCII minus', () {
      expect(CsvWriter.amount(Money(-123450, Currencies.php)), '-1234.50');
      expect(CsvWriter.amount(Money(5, Currencies.php)), '0.05');
      expect(CsvWriter.amount(Money(-1500, Currencies.jpy)), '-1500');
      expect(CsvWriter.amount(Money(1234567, Currencies.kwd)), '1234.567');
      expect(CsvWriter.amount(Money(0, Currencies.usd)), '0.00');
      // Amounts pass the numeric column check.
      const w = CsvWriter(numericColumns: {0});
      expect(
        w.row([CsvWriter.amount(Money(-99, Currencies.php))]),
        '-0.99\r\n',
      );
    });

    test('byte order mark', () => expect(CsvWriter.bom.codeUnits, [0xFEFF]));
  });
}
