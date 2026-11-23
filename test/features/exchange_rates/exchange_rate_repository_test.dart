import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/exchange_rates/data/exchange_rate_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

Matcher refused(ExchangeRateViolation v) => throwsA(
  isA<ExchangeRateException>().having((e) => e.violation, 'violation', v),
);

CalendarDate nov(int d) => CalendarDate(2026, 11, d);

const php = Currencies.php;
const usd = Currencies.usd;
const eur = Currencies.eur;

ExchangeRate rate(Currency base, Currency quote, String text) =>
    ExchangeRate.parse(base, quote, text);

/// Stored exchange rates (M4.4a, ADR-040; FINANCIAL_ENGINE §6): saving,
/// replacing on the same day, deleting, and looking them up by date.
void main() {
  late LedgerHarness h;
  late ExchangeRateRepository rates;
  late String p;
  final today = nov(21);

  setUp(() async {
    h = await LedgerHarness.create();
    rates = h.rates;
    p = h.profile;
  });
  tearDown(() => h.close());

  Future<String> save(
    Currency base,
    Currency quote,
    String text,
    CalendarDate asOf,
  ) => rates.save(p, rate(base, quote, text), asOf: asOf, today: today);

  test('saved rates are listed by pair, newest first', () async {
    await save(usd, php, '57.5', nov(1));
    await save(usd, php, '58.1', nov(20));
    await save(eur, php, '62', nov(10));
    final all = await rates.all(p);
    expect(
      [for (final r in all) '${r.rate} ${r.asOf}'],
      [
        '1 EUR = 62 PHP 2026-11-10',
        '1 USD = 58.1 PHP 2026-11-20',
        '1 USD = 57.5 PHP 2026-11-01',
      ],
    );
    expect(all.first.dated, DatedRate(rate(eur, php, '62'), nov(10)));
  });

  test('stored in one spelling', () async {
    await save(usd, php, '058.10', nov(1));
    final row = await h.db.select(h.db.exchangeRateTable).getSingle();
    expect(row.rate, '58.1');
    expect(row.source, 'manual');
    expect(row.profileId, p);
  });

  test('a rate for today is fine; one for tomorrow is refused', () async {
    await save(usd, php, '58', today);
    await expectLater(
      save(usd, php, '58', nov(22)),
      refused(ExchangeRateViolation.futureDate),
    );
    expect(await rates.all(p), hasLength(1));
  });

  test(
    'a second rate on the same day replaces the first, either way round',
    () async {
      final id = await save(usd, php, '58', nov(20));
      h.clock.advance(const Duration(minutes: 1));
      expect(await save(usd, php, '58.5', nov(20)), id);
      var rows = await h.db.select(h.db.exchangeRateTable).get();
      expect(rows.single.rate, '58.5');
      expect(rows.single.version, 2);
      expect(rows.single.updatedAt, greaterThan(rows.single.createdAt));

      // The same rate again changes nothing.
      expect(await save(usd, php, '58.50', nov(20)), id);
      rows = await h.db.select(h.db.exchangeRateTable).get();
      expect(rows.single.version, 2);

      // Typed the other way round: the latest one is the one meant.
      final reverse = await save(php, usd, '0.017', nov(20));
      expect(reverse, isNot(id));
      final live = await rates.all(p);
      expect(live.single.id, reverse);
      expect(live.single.rate, rate(php, usd, '0.017'));
      // The replaced one is kept, deleted, for sync.
      rows = await h.db.select(h.db.exchangeRateTable).get();
      expect(rows, hasLength(2));
      expect(rows.firstWhere((r) => r.id == id).deletedAt, isNotNull);

      // Other days and pairs are left alone.
      await save(usd, php, '57', nov(19));
      await save(eur, php, '62', nov(20));
      expect(await rates.all(p), hasLength(3));
    },
  );

  test('an inverted rate is stored the way it was written', () async {
    await rates.save(
      p,
      rate(usd, php, '58').inverse,
      asOf: nov(1),
      today: today,
    );
    final stored = (await rates.all(p)).single;
    expect(stored.rate.base, usd);
    expect(stored.rate.quote, php);
    expect(stored.rate.isInverse, isFalse);
  });

  test(
    'delete: gone from the list and the book; a missing one is refused',
    () async {
      final old = await save(usd, php, '57', nov(1));
      final latest = await save(usd, php, '58', nov(20));
      await rates.delete(p, latest);
      expect([for (final r in await rates.all(p)) r.id], [old]);
      // Totals fall back to the rate before it.
      final book = await rates.book(p);
      expect(book.find(usd, php, today)!.rate, rate(usd, php, '57'));
      await expectLater(
        rates.delete(p, latest),
        refused(ExchangeRateViolation.notFound),
      );
      await expectLater(
        rates.delete('00000000-0000-7000-8000-000000000999', old),
        refused(ExchangeRateViolation.notFound),
      );
      // A deleted rate's day can take a new one.
      await save(usd, php, '59', nov(20));
      expect(await rates.all(p), hasLength(2));
    },
  );

  test('profiles keep their own rates', () async {
    final other = await h.profiles.createProfile();
    await save(usd, php, '58', nov(1));
    await rates.save(other, rate(usd, php, '60'), asOf: nov(1), today: today);
    expect((await rates.all(p)).single.rate, rate(usd, php, '58'));
    expect((await rates.all(other)).single.rate, rate(usd, php, '60'));
  });

  test('the book converts by date and in both directions', () async {
    await save(usd, php, '58', nov(1));
    await save(usd, php, '60', nov(20));
    final book = await rates.book(p);
    expect(book.find(usd, php, nov(19))!.rate, rate(usd, php, '58'));
    expect(book.find(usd, php, today)!.rate, rate(usd, php, '60'));
    expect(
      book.find(php, usd, today)!.rate.convert(Money(600000, php)),
      Money(10000, usd),
    );
    expect(book.find(usd, php, CalendarDate(2026, 10, 31)), isNull);
    expect((await rates.book(h.profile)).isEmpty, isFalse);
  });

  test('the list follows changes', () async {
    final seen = <int>[];
    final sub = rates.watch(p).listen((l) => seen.add(l.length));
    addTearDown(sub.cancel);
    await pumpEventQueue();
    final id = await save(usd, php, '58', nov(1));
    await pumpEventQueue();
    await rates.delete(p, id);
    await pumpEventQueue();
    expect(seen, [0, 1, 0]);
  });

  test('any rate the engine accepts satisfies the table (random)', () async {
    final random = Random(20261123);
    for (var i = 0; i < 200; i++) {
      final digits = [
        for (var d = 0; d < 1 + random.nextInt(18); d++) random.nextInt(10),
      ].join();
      final scale = random.nextInt(digits.length + 1);
      final text = scale == 0
          ? digits
          : '${digits.substring(0, digits.length - scale)}.'
                '${digits.substring(digits.length - scale)}';
      final ExchangeRate parsed;
      try {
        parsed = rate(usd, php, text);
      } on ArgumentError {
        continue; // zero
      }
      final asOf = CalendarDate(2026, 1, 1).addDays(i);
      await rates.save(p, parsed, asOf: asOf, today: CalendarDate(2027, 1, 1));
      final stored = (await rates.all(p)).firstWhere((r) => r.asOf == asOf);
      expect(stored.rate, parsed, reason: text);
      expect(stored.rate.rateText, parsed.rateText, reason: text);
    }
  });
}
