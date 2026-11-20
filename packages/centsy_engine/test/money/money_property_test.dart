import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

/// Seeded property tests. A failure prints the seed so it can be replayed.
void main() {
  const iterations = 2000;
  const seeds = [1, 42, 20261121];

  int randomMinor(Random rng) {
    // Mix small, medium and very large magnitudes.
    switch (rng.nextInt(3)) {
      case 0:
        return rng.nextInt(10000) - 5000;
      case 1:
        return rng.nextInt(1 << 31) - (1 << 30);
      default:
        final hi = rng.nextInt(1 << 30);
        final lo = rng.nextInt(1 << 30);
        final v = (hi << 30) | lo; // up to 2^60
        return rng.nextBool() ? v : -v;
    }
  }

  for (final seed in seeds) {
    group('seed $seed', () {
      test('allocate sums exactly, zero ratios get nothing, signs preserved '
          '(random amounts and ratios)', () {
        final rng = Random(seed);
        for (var i = 0; i < iterations; i++) {
          final m = Money(randomMinor(rng), Currencies.php);
          final n = rng.nextInt(12) + 1;
          final ratios = List<int>.generate(n, (_) => rng.nextInt(1000));
          if (ratios.every((r) => r == 0)) ratios[0] = 1;
          final parts = m.allocate(ratios);
          expect(parts.length, n);
          expect(
            Money.sum(parts, Currencies.php),
            m,
            reason: 'seed=$seed i=$i m=$m ratios=$ratios',
          );
          for (var k = 0; k < n; k++) {
            if (ratios[k] == 0) expect(parts[k].isZero, isTrue);
            if (!m.isZero && !parts[k].isZero) {
              expect(parts[k].isNegative, m.isNegative);
            }
          }
        }
      });

      test('equal split parts differ by at most one minor unit', () {
        final rng = Random(seed);
        for (var i = 0; i < iterations; i++) {
          final m = Money(randomMinor(rng), Currencies.php);
          final parts = m.split(rng.nextInt(30) + 1);
          final values = parts.map((x) => x.minorUnits).toList();
          final spread = values.reduce(max) - values.reduce(min);
          expect(spread <= 1, isTrue, reason: 'seed=$seed m=$m');
        }
      });

      test('format -> parse round-trips for every currency', () {
        final rng = Random(seed);
        const plain = MoneyFormatter(showSymbol: false);
        for (var i = 0; i < iterations; i++) {
          final cur = Currencies.all[rng.nextInt(Currencies.all.length)];
          final m = Money(randomMinor(rng), cur);
          expect(Money.parse(plain.format(m), cur), m, reason: 'seed=$seed');
          expect(
            Money.parse(m.toDecimalString(), cur),
            m,
            reason: 'seed=$seed',
          );
        }
      });

      test('a + b - b == a and addition commutes', () {
        final rng = Random(seed);
        for (var i = 0; i < iterations; i++) {
          final a = Money(randomMinor(rng), Currencies.php);
          final b = Money(randomMinor(rng), Currencies.php);
          expect(a + b - b, a);
          expect(a + b, b + a);
        }
      });

      test('conversion matches exact BigInt reference rounding', () {
        final rng = Random(seed);
        for (var i = 0; i < iterations; i++) {
          final rateMinor = rng.nextInt(10000000) + 1; // up to 6 decimals
          final digits = rateMinor.toString().padLeft(7, '0');
          final cut = digits.length - 6;
          final scaled = '${digits.substring(0, cut)}.${digits.substring(cut)}';
          final rate = ExchangeRate.parse(
            Currencies.usd,
            Currencies.php,
            scaled,
          );
          final amount = Money(
            rng.nextInt(1 << 31) - (1 << 30),
            Currencies.usd,
          );
          final got = rate.convert(amount);
          // Reference: minor * rateMinor / 10^6, half away from zero.
          final num = BigInt.from(amount.minorUnits) * BigInt.from(rateMinor);
          final den = BigInt.from(1000000);
          final q = num.abs() ~/ den;
          final r = num.abs().remainder(den);
          final mag = r * BigInt.two >= den ? q + BigInt.one : q;
          final expected = num.isNegative ? -mag : mag;
          expect(
            BigInt.from(got.minorUnits),
            expected,
            reason: 'seed=$seed rate=$scaled amount=$amount',
          );
        }
      });
    });
  }
}
