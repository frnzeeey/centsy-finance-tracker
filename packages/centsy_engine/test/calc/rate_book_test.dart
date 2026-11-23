import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

const php = Currencies.php;
const usd = Currencies.usd;
const eur = Currencies.eur;

DatedRate dated(Currency base, Currency quote, String rate, int day) =>
    DatedRate(
      ExchangeRate.parse(base, quote, rate),
      CalendarDate(2026, 11, day),
    );

/// Looking rates up by date (M4.4).
void main() {
  final nov10 = CalendarDate(2026, 11, 10);

  test('the most recent rate on or before the day; none before the first', () {
    final book = RateBook([
      dated(usd, php, '57', 1),
      dated(usd, php, '58', 10),
      dated(usd, php, '59', 20),
    ]);
    expect(book.find(usd, php, CalendarDate(2026, 10, 31)), isNull);
    expect(book.find(usd, php, CalendarDate(2026, 11, 1))!.rate.rateText, '57');
    expect(book.find(usd, php, CalendarDate(2026, 11, 9))!.rate.rateText, '57');
    // A rate applies from its own day.
    expect(book.find(usd, php, nov10)!.rate.rateText, '58');
    expect(book.find(usd, php, nov10)!.asOf, nov10);
    expect(book.find(usd, php, CalendarDate(2027, 1, 1))!.rate.rateText, '59');
  });

  test('a rate stored the other way round is inverted', () {
    final book = RateBook([dated(usd, php, '58', 1)]);
    final found = book.find(php, usd, nov10)!;
    expect(found.rate.isInverse, isTrue);
    expect(found.rate.base, php);
    expect(found.asOf, CalendarDate(2026, 11, 1));
    expect(found.rate.convert(Money(580000, php)), Money(10000, usd));
  });

  test('both directions: the more recent wins, the direct one on a tie', () {
    final book = RateBook([
      dated(usd, php, '58', 1),
      dated(php, usd, '0.0125', 5), // 1 USD = 80 PHP
      dated(usd, php, '60', 9),
    ]);
    Money phpPerUsd(CalendarDate on) =>
        book.find(usd, php, on)!.rate.convert(Money(100, usd));
    expect(phpPerUsd(CalendarDate(2026, 11, 4)), Money(5800, php));
    expect(phpPerUsd(CalendarDate(2026, 11, 5)), Money(8000, php));
    expect(phpPerUsd(CalendarDate(2026, 11, 9)), Money(6000, php));

    final tie = RateBook([
      dated(usd, php, '58', 1),
      dated(php, usd, '0.0125', 1),
    ]);
    expect(tie.find(usd, php, nov10)!.rate.isInverse, isFalse);
    expect(tie.find(php, usd, nov10)!.rate.isInverse, isFalse);
  });

  test('unrelated pairs, the same currency and no rates find nothing', () {
    final book = RateBook([dated(usd, php, '58', 1)]);
    expect(book.find(eur, php, nov10), isNull);
    expect(book.find(usd, eur, nov10), isNull);
    expect(book.find(php, php, nov10), isNull);
    expect(book.isEmpty, isFalse);
    expect(RateBook.empty.isEmpty, isTrue);
    expect(RateBook.empty.find(usd, php, nov10), isNull);
  });

  test('two rates for a pair on one day are refused', () {
    expect(
      () => RateBook([dated(usd, php, '58', 1), dated(usd, php, '59', 1)]),
      throwsArgumentError,
    );
    // The reverse pair on the same day is a different rate.
    expect(
      RateBook([dated(usd, php, '58', 1), dated(php, usd, '0.017', 1)]).isEmpty,
      isFalse,
    );
  });

  test('converts totals with the rates of the day', () {
    final book = RateBook([
      dated(usd, php, '58', 1),
      dated(usd, php, '60', 20),
      dated(php, eur, '0.016', 1), // 1 EUR = 62.5 PHP
    ]);
    final totals = CurrencyTotals.of([
      Money(100000, php),
      Money(1000, usd),
      Money(1000, eur),
    ]);
    final c = totals.convert(php, book.on(nov10));
    // ₱1,000 + $10 × 58 + €10 × 62.5.
    expect(c.total, Money(100000 + 58000 + 62500, php));
    expect(
      totals.convert(php, book.on(CalendarDate(2026, 11, 20))).total,
      Money(100000 + 60000 + 62500, php),
    );
    final early = totals.convert(php, book.on(CalendarDate(2026, 10, 1)));
    expect(early.total, isNull);
    expect(early.known, Money(100000, php));
    expect(early.unconverted, [Money(1000, eur), Money(1000, usd)]);
  });

  test('dated rates compare by value and date', () {
    expect(dated(usd, php, '58.0', 1), dated(usd, php, '58', 1));
    expect(
      dated(usd, php, '58.0', 1).hashCode,
      dated(usd, php, '58', 1).hashCode,
    );
    expect(dated(usd, php, '58', 1), isNot(dated(usd, php, '58', 2)));
    expect(dated(usd, php, '58', 1).toString(), contains('2026-11-01'));
  });
}
