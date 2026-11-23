import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

const php = Currencies.php;
const usd = Currencies.usd;
Money p(int minor) => Money(minor, php);
CurrencyTotals t(int minor, [Currency c = php]) =>
    CurrencyTotals.of([Money(minor, c)]);
CalendarDate d(int y, int m, int day) => CalendarDate(y, m, day);
DatePeriod span(CalendarDate a, CalendarDate b) => DatePeriod(a, b);

CashFlow flow({
  Map<String, CurrencyTotals> income = const {},
  Map<String, CurrencyTotals> expenses = const {},
}) => CashFlow(
  income: income.values.fold(CurrencyTotals.zero, (a, b) => a + b),
  expenses: expenses.values.fold(CurrencyTotals.zero, (a, b) => a + b),
  incomeByCategory: income,
  expensesByCategory: expenses,
);

final empty = flow();
const calc = PeriodReportCalculator();

/// Reports over any period: year over year and custom periods (M4.5).
void main() {
  group('ReportPlan dates', () {
    test('a month under way compares like for like', () {
      final plan = ReportPlan.of(DatePeriod.month(2026, 11), d(2026, 11, 23));
      expect(plan.counted, span(d(2026, 11, 1), d(2026, 11, 23)));
      expect(plan.previous, span(d(2026, 10, 1), d(2026, 10, 23)));
      expect(plan.lastYear, span(d(2025, 11, 1), d(2025, 11, 23)));
      expect(plan.isUnderWay, isTrue);
      expect(plan.hasStarted, isTrue);
      expect(plan.grouping, ReportGrouping.day);
      expect(plan.buckets, hasLength(30));
      expect(plan.buckets.first, span(d(2026, 11, 1), d(2026, 11, 1)));
      expect(plan.lastYearBuckets.last, span(d(2025, 11, 30), d(2025, 11, 30)));
    });

    test('a month that is over steps back a whole month', () {
      final plan = ReportPlan.of(DatePeriod.month(2026, 3), d(2026, 11, 23));
      expect(plan.counted, plan.period);
      expect(plan.isUnderWay, isFalse);
      expect(plan.previous, DatePeriod.month(2026, 2));
      expect(plan.lastYear, DatePeriod.month(2025, 3));
    });

    test('a month end stays a month end; missing days clip', () {
      expect(
        ReportPlan.of(DatePeriod.month(2028, 2), d(2029, 1, 1)).lastYear,
        DatePeriod.month(2027, 2),
      );
      expect(
        ReportPlan.of(DatePeriod.month(2025, 2), d(2026, 1, 1)).lastYear,
        DatePeriod.month(2024, 2),
      );
      expect(ReportPlan.shiftMonths(d(2026, 3, 31), -1), d(2026, 2, 28));
      expect(ReportPlan.shiftMonths(d(2026, 4, 30), -1), d(2026, 3, 30));
      expect(
        ReportPlan.shiftMonths(d(2026, 4, 30), -1, keepMonthEnd: true),
        d(2026, 3, 31),
      );
      expect(ReportPlan.shiftMonths(d(2026, 1, 15), 13), d(2027, 2, 15));
    });

    test('a year: previous is last year; months in the chart', () {
      final plan = ReportPlan.of(DatePeriod.year(2026), d(2026, 11, 23));
      expect(plan.counted, span(d(2026, 1, 1), d(2026, 11, 23)));
      expect(plan.previous, span(d(2025, 1, 1), d(2025, 11, 23)));
      expect(plan.previousIsLastYear, isTrue);
      expect(plan.grouping, ReportGrouping.month);
      expect(plan.buckets, [
        for (var m = 1; m <= 12; m++) DatePeriod.month(2026, m),
      ]);
      expect(plan.lastYearBuckets, [
        for (var m = 1; m <= 12; m++) DatePeriod.month(2025, m),
      ]);
    });

    test('a quarter steps back three whole months', () {
      final q = span(d(2026, 7, 1), d(2026, 9, 30));
      final plan = ReportPlan.of(q, d(2026, 11, 23));
      expect(plan.previous, span(d(2026, 4, 1), d(2026, 6, 30)));
      expect(plan.previousIsLastYear, isFalse);
      expect(plan.grouping, ReportGrouping.month);
      expect(plan.buckets, hasLength(3));
    });

    test('a custom range steps back by its length in days', () {
      final range = span(d(2026, 11, 10), d(2026, 12, 9)); // 30 days
      final over = ReportPlan.of(range, d(2027, 1, 1));
      expect(ReportPlan.daysIn(range), 30);
      expect(ReportPlan.wholeMonthsIn(range), isNull);
      expect(over.previous, span(d(2026, 10, 11), d(2026, 11, 9)));
      expect(over.lastYear, span(d(2025, 11, 10), d(2025, 12, 9)));

      final underWay = ReportPlan.of(range, d(2026, 11, 23));
      expect(underWay.counted, span(d(2026, 11, 10), d(2026, 11, 23)));
      expect(underWay.previous, span(d(2026, 10, 11), d(2026, 10, 24)));
      expect(underWay.lastYear, span(d(2025, 11, 10), d(2025, 11, 23)));
    });

    test('before the period starts: nothing counted, whole comparisons', () {
      final plan = ReportPlan.of(DatePeriod.month(2026, 12), d(2026, 11, 23));
      expect(plan.counted, isNull);
      expect(plan.hasStarted, isFalse);
      expect(plan.isUnderWay, isFalse);
      expect(plan.previous, DatePeriod.month(2026, 11));
      expect(plan.lastYear, DatePeriod.month(2025, 12));
    });

    test('long ranges chart by year, clipped at both ends', () {
      final range = span(d(2022, 6, 15), d(2026, 3, 1));
      final plan = ReportPlan.of(range, d(2026, 11, 23));
      expect(plan.grouping, ReportGrouping.year);
      expect(plan.buckets.first, span(d(2022, 6, 15), d(2022, 12, 31)));
      expect(plan.buckets.last, span(d(2026, 1, 1), d(2026, 3, 1)));
      expect(plan.buckets, hasLength(5));
      // 32 days spanning two months: by month, clipped.
      final short = span(d(2026, 1, 20), d(2026, 2, 20));
      expect(ReportPlan.groupingFor(short), ReportGrouping.month);
      expect(ReportPlan.bucketsOf(short, ReportGrouping.month), [
        span(d(2026, 1, 20), d(2026, 1, 31)),
        span(d(2026, 2, 1), d(2026, 2, 20)),
      ]);
    });

    test('invariants hold for random periods and days', () {
      final rng = Random(45);
      for (var i = 0; i < 2000; i++) {
        final start = d(2020, 1, 1).addDays(rng.nextInt(3000));
        final end = start.addDays(
          rng.nextBool() ? rng.nextInt(40) : rng.nextInt(1500),
        );
        final period = span(start, end);
        final today = start.addDays(rng.nextInt(1700) - 100);
        final plan = ReportPlan.of(period, today);
        final reason = '$period on $today';

        // Buckets tile the period exactly, in order.
        expect(plan.buckets.first.start, start, reason: reason);
        expect(plan.buckets.last.end, end, reason: reason);
        for (var j = 1; j < plan.buckets.length; j++) {
          expect(
            plan.buckets[j].start,
            plan.buckets[j - 1].end.addDays(1),
            reason: reason,
          );
        }
        expect(plan.lastYearBuckets, hasLength(plan.buckets.length));

        // Counted is the period clipped to today.
        final counted = plan.counted;
        if (today.isBefore(start)) {
          expect(counted, isNull, reason: reason);
        } else {
          expect(counted!.start, start, reason: reason);
          expect(period.contains(counted.end), isTrue, reason: reason);
        }

        // Comparisons end before the period starts.
        expect(plan.previous.end.isBefore(start), isTrue, reason: reason);
        if (ReportPlan.daysIn(period) <= 365) {
          expect(plan.lastYear.end.isBefore(start), isTrue, reason: reason);
        }
        final covered = counted ?? period;
        if (ReportPlan.wholeMonthsIn(period) == null) {
          expect(
            ReportPlan.daysIn(plan.previous),
            ReportPlan.daysIn(covered),
            reason: reason,
          );
          expect(
            plan.previous.start.addDays(ReportPlan.daysIn(period)),
            start,
            reason: reason,
          );
        }
      }
    });
  });

  group('build', () {
    final today = d(2026, 11, 23);

    test('figures, comparisons, categories and chart', () {
      final plan = ReportPlan.of(DatePeriod.month(2026, 11), today);
      final r = calc.build(
        plan: plan,
        currency: php,
        today: today,
        current: flow(
          income: {'salary': t(50000)},
          expenses: {'food': t(6000), 'rent': t(4000)},
        ),
        soFar: flow(
          income: {'salary': t(50000)},
          expenses: {'food': t(4600), 'rent': t(4000)},
        ),
        previous: flow(expenses: {'food': t(3000)}),
        lastYear: flow(
          income: {'salary': t(40000)},
          expenses: {'food': t(5000), 'rent': t(3500)},
        ),
        buckets: [
          flow(expenses: {'food': t(100)}),
          for (var i = 1; i < 30; i++) empty,
        ],
        lastYearBuckets: [for (var i = 0; i < 30; i++) empty],
      );
      expect(r.period, DatePeriod.month(2026, 11));
      expect(r.current.income, p(50000));
      expect(r.current.expenses, p(10000));
      expect(r.current.net, p(40000));
      expect(r.soFar!.expenses, p(8600));
      expect(r.previous.expenses, p(3000));
      expect(r.previous.period, span(d(2026, 10, 1), d(2026, 10, 23)));
      expect(r.lastYear.income, p(40000));
      expect(r.savingsRateBasisPoints, 8000);
      expect(r.daysCounted, 23);
      expect(r.dailyAverageSpending, p(374)); // 8600 / 23 = 373.9
      expect(r.isEmpty, isFalse);

      expect([for (final c in r.spending) c.categoryId], ['food', 'rent']);
      final food = r.spending.first;
      expect(food.amount, p(6000));
      expect(food.amountSoFar, p(4600));
      expect(food.previous, p(3000));
      expect(food.lastYear, p(5000));
      expect(food.changeFromPrevious, p(1600));
      expect(food.changeFromLastYear, p(-400));
      expect(food.shareBasisPoints, 6000);
      expect(r.spending.last.previous, p(0));
      expect(r.income.single.lastYear, p(40000));

      expect(r.buckets, hasLength(30));
      expect(r.buckets.first.current.expenses, p(100));
      expect(r.buckets.first.current.period, plan.buckets.first);
      expect(r.buckets.first.lastYear.period, plan.lastYearBuckets.first);
    });

    test('before it starts: no figures so far, no daily average', () {
      final plan = ReportPlan.of(DatePeriod.month(2026, 12), today);
      final r = calc.build(
        plan: plan,
        currency: php,
        today: today,
        current: flow(expenses: {'rent': t(4000)}),
        soFar: null,
        previous: empty,
        lastYear: empty,
        buckets: [for (var i = 0; i < 31; i++) empty],
        lastYearBuckets: [for (var i = 0; i < 31; i++) empty],
      );
      expect(r.soFar, isNull);
      expect(r.daysCounted, 0);
      expect(r.dailyAverageSpending, isNull);
      expect(r.spending.single.amountSoFar, p(0));
      expect(r.savingsRateBasisPoints, isNull);
    });

    test('other currencies convert at the rate on the last day each '
        'figure covers; without a rate they stay apart', () {
      final rates = RateBook([
        DatedRate(ExchangeRate.parse(usd, php, '50'), d(2025, 1, 1)),
        DatedRate(ExchangeRate.parse(usd, php, '58'), d(2026, 11, 1)),
      ]);
      final plan = ReportPlan.of(DatePeriod.year(2026), today);
      final usdFlow = flow(expenses: {'food': t(100, usd)});
      final r = calc.build(
        plan: plan,
        currency: php,
        today: today,
        rates: rates,
        current: usdFlow,
        soFar: usdFlow,
        previous: usdFlow,
        lastYear: usdFlow,
        buckets: [for (var i = 0; i < 12; i++) usdFlow],
        lastYearBuckets: [for (var i = 0; i < 12; i++) usdFlow],
      );
      // The year so far ends today: 58.
      expect(r.current.expenses, p(5800));
      expect(r.soFar!.expenses, p(5800));
      // Last year to Nov 23, 2025: 50.
      expect(r.lastYear.expenses, p(5000));
      expect(r.otherExpenses.isZero, isTrue);
      expect(r.spending.single.lastYear, p(5000));
      // October 2026 ends before the 58 rate; November is under way.
      expect(r.buckets[9].current.expenses, p(5000));
      expect(r.buckets[10].current.expenses, p(5800));

      final noRates = calc.build(
        plan: plan,
        currency: php,
        today: today,
        current: usdFlow,
        soFar: usdFlow,
        previous: empty,
        lastYear: empty,
        buckets: [for (var i = 0; i < 12; i++) empty],
        lastYearBuckets: [for (var i = 0; i < 12; i++) empty],
      );
      expect(noRates.current.expenses, p(0));
      expect(noRates.otherExpenses, t(100, usd));
      expect(noRates.spending, isEmpty);
      expect(noRates.isEmpty, isFalse);
    });

    test('flows must match the plan', () {
      final plan = ReportPlan.of(DatePeriod.month(2026, 11), today);
      expect(
        () => calc.build(
          plan: plan,
          currency: php,
          today: today,
          current: empty,
          soFar: null,
          previous: empty,
          lastYear: empty,
          buckets: [for (var i = 0; i < 30; i++) empty],
          lastYearBuckets: [for (var i = 0; i < 30; i++) empty],
        ),
        throwsArgumentError,
      );
      expect(
        () => calc.build(
          plan: plan,
          currency: php,
          today: today,
          current: empty,
          soFar: empty,
          previous: empty,
          lastYear: empty,
          buckets: const [],
          lastYearBuckets: const [],
        ),
        throwsArgumentError,
      );
    });
  });

  test('value semantics', () {
    final a = PeriodFlow(
      period: DatePeriod.month(2026, 11),
      income: p(1),
      expenses: p(2),
    );
    final b = PeriodFlow(
      period: DatePeriod.month(2026, 11),
      income: p(1),
      expenses: p(2),
    );
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a.net, p(-1));
    expect(a.isEmpty, isFalse);
    expect(a.toString(), contains('2026-11-01'));
    expect(ReportBucket(a, b), ReportBucket(b, a));
    expect(ReportBucket(a, b).hashCode, ReportBucket(b, a).hashCode);
    CategoryChange c() => CategoryChange(
      categoryId: 'food',
      amount: p(5),
      amountSoFar: p(4),
      previous: p(3),
      lastYear: p(2),
      shareBasisPoints: 10000,
    );
    expect(c(), c());
    expect(c().hashCode, c().hashCode);
    expect(c().toString(), contains('food'));
  });

  test('converted totals keep parts without a rate', () {
    final rates = MapRates([ExchangeRate.parse(usd, php, '58')]);
    final mixed = t(1000) + t(100, usd) + t(50, Currencies.eur);
    final out = mixed.convertedInto(php, rates);
    expect(out.of(php), p(1000 + 5800));
    expect(out.of(Currencies.eur), Money(50, Currencies.eur));
    expect(out.of(usd).isZero, isTrue);
    final f = flow(expenses: {'food': mixed}).convertedInto(php, rates);
    expect(f.expenses, out);
    expect(f.expensesByCategory['food'], out);
  });
}
