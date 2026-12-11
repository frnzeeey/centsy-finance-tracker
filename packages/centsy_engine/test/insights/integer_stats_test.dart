import 'package:centsy_engine/insights.dart';
import 'package:test/test.dart';

void main() {
  group('IntegerStats.median', () {
    test('odd count takes the middle value, in any order', () {
      expect(IntegerStats.median([5, 1, 3]), 3);
      expect(IntegerStats.median([7]), 7);
    });

    test('even count takes the mean of the middle two, half away from 0', () {
      expect(IntegerStats.median([1, 2, 3, 4]), 3); // 2.5 → 3
      expect(IntegerStats.median([-4, -3, -2, -1]), -3); // −2.5 → −3
      expect(IntegerStats.median([2, 4]), 3);
    });

    test('does not overflow on large values', () {
      const big = 9000000000000000000;
      expect(IntegerStats.median([big, big]), big);
    });

    test('refuses an empty list', () {
      expect(() => IntegerStats.median(<int>[]), throwsArgumentError);
    });
  });

  test('median absolute deviation ignores a single extreme value', () {
    expect(IntegerStats.medianAbsoluteDeviation([10, 10, 10, 10, 1000]), 0);
    expect(IntegerStats.medianAbsoluteDeviation([1, 2, 3, 4, 100]), 1);
  });

  group('IntegerStats.changeBasisPoints', () {
    test('the eggs example: ₱180 → ₱205 is +13.89%', () {
      expect(IntegerStats.changeBasisPoints(20500, 18000), 1389);
    });

    test('falls are negative and round half away from zero', () {
      expect(IntegerStats.changeBasisPoints(5000, 10000), -5000);
      expect(IntegerStats.changeBasisPoints(1, 3), -6667);
    });

    test('refuses a base that is not positive', () {
      expect(() => IntegerStats.changeBasisPoints(1, 0), throwsArgumentError);
      expect(() => IntegerStats.changeBasisPoints(1, -1), throwsArgumentError);
    });
  });

  test('ratioBasisPoints and scale round exactly', () {
    expect(IntegerStats.ratioBasisPoints(1, 3), 3333);
    expect(IntegerStats.ratioBasisPoints(2, 3), 6667);
    expect(() => IntegerStats.ratioBasisPoints(1, 0), throwsArgumentError);
    expect(IntegerStats.scale(1000, 30, 7), 4286); // 4285.71…
    expect(IntegerStats.scale(9000000000000000000, 2, 3), 6000000000000000000);
    expect(() => IntegerStats.scale(1, 1, 0), throwsArgumentError);
  });

  group('payeeKey', () {
    test('lower case, letters and digits, single spaces', () {
      expect(payeeKey('7-Eleven'), '7 eleven');
      expect(payeeKey('  7 ELEVEN  '), '7 eleven');
      expect(payeeKey('7–eleven!!'), '7 eleven');
      expect(payeeKey('Café Niño'), 'café niño');
    });

    test('different places stay apart', () {
      expect(payeeKey('SM Makati'), isNot(payeeKey('SM Megamall')));
    });

    test('nothing useful gives an empty key', () {
      expect(payeeKey(null), '');
      expect(payeeKey(''), '');
      expect(payeeKey(' -- '), '');
    });
  });
}
