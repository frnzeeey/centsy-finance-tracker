import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

const php = Currencies.php;
const usd = Currencies.usd;
const jpy = Currencies.jpy;
const kwd = Currencies.kwd;

Money p(int minor) => Money(minor, php);

void main() {
  group('Currency registry', () {
    test('exponents', () {
      expect(php.exponent, 2);
      expect(jpy.exponent, 0);
      expect(kwd.exponent, 3);
      expect(php.minorPerMajor, 100);
      expect(kwd.minorPerMajor, 1000);
    });

    test('lookup is case-insensitive and rejects unknown codes', () {
      expect(Currencies.byCode('php'), php);
      expect(Currencies.tryByCode('XXX'), isNull);
      expect(() => Currencies.byCode('XXX'), throwsArgumentError);
    });

    test('codes are unique and default base is PHP', () {
      final codes = Currencies.all.map((c) => c.code).toSet();
      expect(codes.length, Currencies.all.length);
      expect(Currencies.defaultBase, php);
    });
  });

  group('Money.parse', () {
    final cases = <(String, Currency, int)>[
      ('150.75', php, 15075),
      ('150', php, 15000),
      ('150.7', php, 15070),
      ('0.01', php, 1),
      ('.5', php, 50),
      ('1,234.56', php, 123456),
      ('1,234,567.89', php, 123456789),
      ('-150.75', php, -15075),
      ('−150.75', php, -15075),
      ('+5', php, 500),
      ('  42.00  ', php, 4200),
      ('1.500', php, 150), // trailing zero beyond exponent is exact
      ('0', php, 0),
      ('-0', php, 0),
      ('1500', jpy, 1500),
      ('1,500', jpy, 1500),
      ('1.234', kwd, 1234),
      ('92233720368547758.07', php, 9223372036854775807),
    ];
    for (final (input, cur, expected) in cases) {
      test('"$input" ${cur.code} -> $expected', () {
        expect(Money.parse(input, cur), Money(expected, cur));
      });
    }

    final invalid = [
      '',
      ' ',
      '-',
      '+',
      'abc',
      '1.2.3',
      '12.',
      '1,23',
      '12,34.5',
      ',123',
      '1,2345',
      '₱100',
      '1e5',
      '0x10',
      '--1',
      '1 000',
      'NaN',
      'Infinity',
    ];
    for (final input in invalid) {
      test('rejects "$input"', () {
        expect(
          () => Money.parse(input, php),
          throwsA(
            isA<MoneyFormatException>().having(
              (e) => e.error,
              'error',
              MoneyFormatError.invalid,
            ),
          ),
        );
        expect(Money.tryParse(input, php), isNull);
      });
    }

    test('rejects excess precision instead of rounding', () {
      for (final (input, cur) in [
        ('1.005', php),
        ('1.5', jpy),
        ('0.0001', kwd),
      ]) {
        expect(
          () => Money.parse(input, cur),
          throwsA(
            isA<MoneyFormatException>().having(
              (e) => e.error,
              'error',
              MoneyFormatError.excessPrecision,
            ),
          ),
          reason: input,
        );
      }
    });

    test('rejects out-of-range values', () {
      expect(
        () => Money.parse('92233720368547758.08', php),
        throwsA(
          isA<MoneyFormatException>().having(
            (e) => e.error,
            'error',
            MoneyFormatError.outOfRange,
          ),
        ),
      );
    });

    test('custom separators (European style)', () {
      expect(
        Money.parse(
          '1.234,56',
          Currencies.eur,
          decimalSeparator: ',',
          groupSeparator: '.',
        ),
        Money(123456, Currencies.eur),
      );
    });
  });

  group('arithmetic', () {
    test('add, subtract, negate, abs, times', () {
      expect(p(15075) + p(25), p(15100));
      expect(p(100) - p(250), p(-150));
      expect(-p(100), p(-100));
      expect(p(-100).abs, p(100));
      expect(p(4500).times(3), p(13500));
      expect(p(4500).times(-2), p(-9000));
    });

    test('comparisons', () {
      expect(p(1) < p(2), isTrue);
      expect(p(2) >= p(2), isTrue);
      expect(p(-1).isNegative, isTrue);
      expect(p(0).isZero, isTrue);
      expect([p(3), p(-1), p(2)]..sort(), [p(-1), p(2), p(3)]);
    });

    test('sum', () {
      expect(Money.sum([p(1), p(2), p(3)], php), p(6));
      expect(Money.sum(const [], php), p(0));
    });

    test('currency mismatch throws', () {
      final u = Money(100, usd);
      expect(() => p(100) + u, throwsA(isA<CurrencyMismatchException>()));
      expect(() => p(100) - u, throwsA(isA<CurrencyMismatchException>()));
      expect(
        () => p(100).compareTo(u),
        throwsA(isA<CurrencyMismatchException>()),
      );
      expect(
        () => Money.sum([p(1), u], php),
        throwsA(isA<CurrencyMismatchException>()),
      );
    });

    test('overflow throws instead of wrapping', () {
      const max = 9223372036854775807;
      const min = -9223372036854775807 - 1;
      expect(() => p(max) + p(1), throwsA(isA<MoneyOverflowException>()));
      expect(() => p(min) - p(1), throwsA(isA<MoneyOverflowException>()));
      expect(() => -p(min), throwsA(isA<MoneyOverflowException>()));
      expect(() => p(max).times(2), throwsA(isA<MoneyOverflowException>()));
      expect(p(max) + p(-1), p(max - 1));
      expect(p(min) + p(max), p(-1));
    });

    test('equality includes currency', () {
      expect(Money(100, php) == Money(100, usd), isFalse);
      expect(Money(100, php), Money(100, php));
      expect(Money(100, php).hashCode, Money(100, php).hashCode);
    });
  });

  group('allocate / split', () {
    test('₱100 three ways -> 33.34, 33.33, 33.33', () {
      expect(p(10000).split(3), [p(3334), p(3333), p(3333)]);
    });

    test('negative amounts mirror positive allocation', () {
      expect(p(-10000).split(3), [p(-3334), p(-3333), p(-3333)]);
    });

    test('ratios', () {
      expect(p(1000).allocate([70, 30]), [p(700), p(300)]);
      expect(p(5).allocate([1, 1, 1]), [p(2), p(2), p(1)]);
      expect(p(1).allocate([1, 1, 1]), [p(1), p(0), p(0)]);
    });

    test('largest remainder wins over index order', () {
      // 10 * [1,3] / 4 = 2.5, 7.5 -> tie on .5; earlier index wins -> [3,7]
      expect(p(10).allocate([1, 3]), [p(3), p(7)]);
      // 100 * [1,2] / 3 = 33.33, 66.67 -> remainder goes to second
      expect(p(100).allocate([1, 2]), [p(33), p(67)]);
    });

    test('zero ratio never receives units', () {
      expect(p(10).allocate([0, 1, 1]), [p(0), p(5), p(5)]);
      expect(p(11).allocate([1, 0, 1]), [p(6), p(0), p(5)]);
    });

    test('invalid ratios', () {
      expect(() => p(10).allocate([]), throwsArgumentError);
      expect(() => p(10).allocate([0, 0]), throwsArgumentError);
      expect(() => p(10).allocate([-1, 2]), throwsArgumentError);
      expect(() => p(10).split(0), throwsArgumentError);
    });

    test('works near the int64 limit', () {
      const max = 9223372036854775807;
      final parts = p(max).split(2);
      expect(Money.sum(parts, php), p(max));
    });
  });

  group('toDecimalString', () {
    final cases = <(Money, String)>[
      (p(15075), '150.75'),
      (p(-15075), '-150.75'),
      (p(5), '0.05'),
      (p(-5), '-0.05'),
      (p(0), '0.00'),
      (Money(1500, jpy), '1500'),
      (Money(1234, kwd), '1.234'),
      (p(-9223372036854775807 - 1), '-92233720368547758.08'),
    ];
    for (final (m, s) in cases) {
      test(s, () => expect(m.toDecimalString(), s));
    }
  });
}
