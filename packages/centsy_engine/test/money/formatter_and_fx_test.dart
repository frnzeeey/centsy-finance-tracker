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

    test('keeps one spelling of a rate', () {
      for (final (typed, kept) in [
        ('58.10', '58.1'),
        (' 058 ', '58'),
        ('.5', '0.5'),
        ('0.0125', '0.0125'),
        ('100.000', '100'),
      ]) {
        expect(
          ExchangeRate.parse(usd, php, typed).rateText,
          kept,
          reason: typed,
        );
      }
    });

    test('rejects wrong source currency', () {
      final r = ExchangeRate.parse(usd, php, '58');
      expect(
        () => r.convert(Money(1, php)),
        throwsA(isA<CurrencyMismatchException>()),
      );
    });

    test('inverts exactly, without a decimal approximation', () {
      final usdPhp = ExchangeRate.parse(usd, php, '58');
      final phpUsd = usdPhp.inverse;
      expect(phpUsd.base, php);
      expect(phpUsd.quote, usd);
      expect(phpUsd.isInverse, isTrue);
      expect(phpUsd.rateText, '58');
      expect(phpUsd.toString(), '1 PHP = 1 / 58 USD');
      // ₱5,800.00 ÷ 58 = $100.00; ₱1.00 ÷ 58 = $0.01724… → $0.02.
      expect(phpUsd.convert(Money(580000, php)), Money(10000, usd));
      expect(phpUsd.convert(Money(100, php)), Money(2, usd));
      expect(phpUsd.inverse, usdPhp);
      expect(phpUsd.inverse.isInverse, isFalse);
      // Across exponents: ¥15,050 at 1 USD = 150.5 JPY is $100.00.
      final jpyUsd = ExchangeRate.parse(usd, jpy, '150.5').inverse;
      expect(jpyUsd.convert(Money(15050, jpy)), Money(10000, usd));
    });

    test('equal by value, however written', () {
      expect(
        ExchangeRate.parse(usd, php, '58.10'),
        ExchangeRate.parse(usd, php, '58.1'),
      );
      expect(
        ExchangeRate.parse(usd, php, '58.10').hashCode,
        ExchangeRate.parse(usd, php, '58.1').hashCode,
      );
      expect(
        ExchangeRate.parse(usd, php, '58'),
        isNot(ExchangeRate.parse(usd, php, '58.01')),
      );
      expect(
        ExchangeRate.parse(usd, php, '2'),
        ExchangeRate.parse(php, usd, '0.5').inverse,
      );
      expect(
        ExchangeRate.parse(usd, php, '2'),
        isNot(ExchangeRate.parse(php, usd, '2')),
      );
    });

    group('implied by an exchange', () {
      test(r'$100.00 for ₱5,812.50 is 58.125', () {
        final r = ExchangeRate.implied(Money(10000, usd), Money(581250, php))!;
        expect(r.base, usd);
        expect(r.quote, php);
        expect(r.rateText, '58.125');
        expect(r.isInverse, isFalse);
      });

      test('rounded half away from zero to 6 decimals, zeros dropped', () {
        String implied(Money from, Money to, {int maxDecimals = 6}) =>
            ExchangeRate.implied(from, to, maxDecimals: maxDecimals)!.rateText;
        // ₱1,000.00 for $17.24: 0.017240 → "0.01724".
        expect(implied(Money(100000, php), Money(1724, usd)), '0.01724');
        // $3.00 for ₱100.00: 33.3333333… → 33.333333.
        expect(implied(Money(300, usd), Money(10000, php)), '33.333333');
        // 2 ÷ 3 = 0.6666666… → 0.666667, or 0.67 at 2 decimals.
        expect(implied(Money(300, usd), Money(200, php)), '0.666667');
        expect(
          implied(Money(300, usd), Money(200, php), maxDecimals: 2),
          '0.67',
        );
        // Exponents: ¥15,050 for $100.00 is 150.5.
        expect(implied(Money(10000, usd), Money(15050, jpy)), '150.5');
        expect(implied(Money(10000, usd), Money(1000000, php)), '100');
      });

      test('none for non-positive amounts, one currency, or too small', () {
        expect(ExchangeRate.implied(Money(0, usd), Money(100, php)), isNull);
        expect(ExchangeRate.implied(Money(100, usd), Money(-1, php)), isNull);
        expect(ExchangeRate.implied(Money(100, usd), Money(100, usd)), isNull);
        // ₱0.01 for $9,999,999.99 rounds to 0 at 6 decimals.
        expect(
          ExchangeRate.implied(Money(999999999, usd), Money(1, php)),
          isNull,
        );
      });
    });
  });
}
