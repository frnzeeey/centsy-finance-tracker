import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

const php = Currencies.php;
const usd = Currencies.usd;
const jpy = Currencies.jpy;

void main() {
  group('MoneyFormatter', () {
    const f = MoneyFormatter();

    final cases = <(Money, String)>[
      (Money(123456, php), '₱1,234.56'),
      (Money(-123456, php), '−₱1,234.56'),
      (Money(5, php), '₱0.05'),
      (Money(0, php), '₱0.00'),
      (Money(100000000, php), '₱1,000,000.00'),
      (Money(99999, php), '₱999.99'),
      (Money(1500000, jpy), '¥1,500,000'),
      (Money(1234, Currencies.kwd), 'KWD 1.234'),
      (Money(1234, Currencies.aed), 'AED 12.34'),
    ];
    for (final (m, s) in cases) {
      test('$m -> $s', () => expect(f.format(m), s));
    }

    test('sign display modes', () {
      const always = MoneyFormatter(signDisplay: SignDisplay.always);
      expect(always.format(Money(500, php)), '+₱5.00');
      expect(always.format(Money(-500, php)), '−₱5.00');
      expect(always.format(Money(0, php)), '₱0.00');
      const never = MoneyFormatter(signDisplay: SignDisplay.never);
      expect(never.format(Money(-500, php)), '₱5.00');
    });

    test('no symbol, ascii minus, custom separators', () {
      const plain = MoneyFormatter(showSymbol: false, minusSign: '-');
      expect(plain.format(Money(-123456, php)), '-1,234.56');
      const eu = MoneyFormatter(decimalSeparator: ',', groupSeparator: '.');
      expect(eu.format(Money(123456, Currencies.eur)), '€1.234,56');
    });

    test('formatted output parses back to the same amount', () {
      const plain = MoneyFormatter(showSymbol: false);
      for (final minor in [0, 1, -1, 99, 100, 123456, -98765432, 1 << 40]) {
        final m = Money(minor, php);
        expect(Money.parse(plain.format(m), php), m, reason: '$minor');
      }
    });
  });

  group('roundDivide', () {
    BigInt b(int v) => BigInt.from(v);
    test('half away from zero', () {
      expect(roundDivide(b(5), b(2)), b(3));
      expect(roundDivide(b(-5), b(2)), b(-3));
      expect(roundDivide(b(4), b(3)), b(1));
      expect(roundDivide(b(5), b(-2)), b(-3));
    });
    test('half even', () {
      const m = RoundingMode.halfEven;
      expect(roundDivide(b(5), b(2), mode: m), b(2));
      expect(roundDivide(b(7), b(2), mode: m), b(4));
      expect(roundDivide(b(-5), b(2), mode: m), b(-2));
    });
    test('down', () {
      expect(roundDivide(b(9), b(2), mode: RoundingMode.down), b(4));
      expect(roundDivide(b(-9), b(2), mode: RoundingMode.down), b(-4));
    });
    test('zero denominator', () {
      expect(() => roundDivide(b(1), b(0)), throwsArgumentError);
    });
  });

  group('ExchangeRate', () {
    test(r'$100 at 58.125 -> ₱5,812.50', () {
      final r = ExchangeRate.parse(usd, php, '58.125');
      expect(r.convert(Money(10000, usd)), Money(581250, php));
    });

    test('rounds half away from zero to quote minor units', () {
      final r = ExchangeRate.parse(usd, php, '58.125');
      // $0.01 * 58.125 = ₱0.58125 -> 58.125 centavos -> 58
      expect(r.convert(Money(1, usd)), Money(58, php));
      // $0.02 * 58.125 = 116.25 centavos -> 116
      expect(r.convert(Money(2, usd)), Money(116, php));
      // $0.10 * 58.125 = 581.25 -> 581 ; -$0.10 -> -581
      expect(r.convert(Money(-10, usd)), Money(-581, php));
      final half = ExchangeRate.parse(usd, php, '0.5');
      expect(half.convert(Money(1, usd)), Money(1, php)); // 0.5 -> 1
      expect(half.convert(Money(-1, usd)), Money(-1, php));
    });

    test('handles exponent differences (JPY 0, KWD 3)', () {
      final usdJpy = ExchangeRate.parse(usd, jpy, '150.5');
      expect(usdJpy.convert(Money(1000, usd)), Money(1505, jpy)); // $10
      final jpyPhp = ExchangeRate.parse(jpy, php, '0.38');
      expect(jpyPhp.convert(Money(1000, jpy)), Money(38000, php)); // ¥1000
      final kwdPhp = ExchangeRate.parse(Currencies.kwd, php, '190.25');
      expect(kwdPhp.convert(Money(1500, Currencies.kwd)), Money(28538, php));
    });

    test('rejects invalid rates', () {
      expect(() => ExchangeRate.parse(usd, usd, '1'), throwsArgumentError);
      for (final bad in ['0', '-1', 'abc', '', '1,000.5']) {
        expect(
          () => ExchangeRate.parse(usd, php, bad),
          throwsArgumentError,
          reason: bad,
        );
      }
      expect(
        () => ExchangeRate.parse(usd, php, '1.0000000000000000001'),
        throwsArgumentError,
      );
    });

    test('rejects wrong source currency', () {
      final r = ExchangeRate.parse(usd, php, '58');
      expect(
        () => r.convert(Money(1, php)),
        throwsA(isA<CurrencyMismatchException>()),
      );
    });
  });
}
