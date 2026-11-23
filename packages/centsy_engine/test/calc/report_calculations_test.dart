import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

const php = Currencies.php;
const usd = Currencies.usd;
const eur = Currencies.eur;
Money p(int minor) => Money(minor, php);
CurrencyTotals t(int minor, [Currency c = php]) =>
    CurrencyTotals.of([Money(minor, c)]);

CashFlow flow({
  Map<String, CurrencyTotals> income = const {},
  Map<String, CurrencyTotals> expenses = const {},
}) => CashFlow(
  income: income.values.fold(CurrencyTotals.zero, (a, b) => a + b),
  expenses: expenses.values.fold(CurrencyTotals.zero, (a, b) => a + b),
  incomeByCategory: income,
  expensesByCategory: expenses,
);

const calc = ReportCalculator();

void main() {
  group('monthly', () {
    final today = CalendarDate(2026, 11, 21);

    test('totals, trend months and comparisons', () {
      final r = calc.monthly(
        year: 2026,
        month: 11,
        currency: php,
        today: today,
        flows: [
          flow(expenses: {'food': t(1000)}),
          flow(income: {'salary': t(50000)}, expenses: {'food': t(2000)}),
          flow(
            income: {'salary': t(40000), 'gifts': t(10000)},
            expenses: {'food': t(3000), 'rent': t(7000)},
          ),
        ],
      );
      expect(
        [for (final m in r.trend) (m.year, m.month)],
        [(2026, 9), (2026, 10), (2026, 11)],
      );
      expect(r.current.income, p(50000));
      expect(r.current.expenses, p(10000));
      expect(r.current.net, p(40000));
      expect(r.previous!.expenses, p(2000));
      expect(r.savingsRateBasisPoints, 8000);
      expect(r.daysCounted, 21);
      expect(r.dailyAverageSpending, p(476)); // 10000 / 21 = 476.19
      expect(r.isEmpty, isFalse);

      expect([for (final s in r.spending) s.categoryId], ['rent', 'food']);
      expect([for (final s in r.spending) s.shareBasisPoints], [7000, 3000]);
      expect(r.spending.last.previous, p(2000));
      expect(r.spending.last.change, p(1000));
      expect(r.spending.first.previous, p(0));
      expect([for (final s in r.income) s.categoryId], ['salary', 'gifts']);
    });

    test('a trend crosses the year boundary', () {
      final r = calc.monthly(
        year: 2027,
        month: 2,
        currency: php,
        today: today,
        flows: List.filled(4, flow()),
      );
      expect(
        [for (final m in r.trend) (m.year, m.month)],
        [(2026, 11), (2026, 12), (2027, 1), (2027, 2)],
      );
      expect(r.current.period, DatePeriod.month(2027, 2));
    });

    test('a single month has no previous one', () {
      final r = calc.monthly(
        year: 2026,
        month: 11,
        currency: php,
        today: today,
        flows: [
          flow(expenses: {'food': t(500)}),
        ],
      );
      expect(r.previous, isNull);
      expect(r.spending.single.previous, p(0));
      expect(r.savingsRateBasisPoints, isNull); // no income
    });

    test('past months average over all their days, future ones not at all', () {
      MonthlyReport month(int y, int m) => calc.monthly(
        year: y,
        month: m,
        currency: php,
        today: today,
        flows: [
          flow(expenses: {'food': t(3000)}),
        ],
      );
      final october = month(2026, 10);
      expect(october.daysCounted, 31);
      expect(october.dailyAverageSpending, p(97)); // 96.77
      final december = month(2026, 12);
      expect(december.daysCounted, 0);
      expect(december.dailyAverageSpending, isNull);
    });

    test('other currencies are reported, not added or dropped', () {
      final r = calc.monthly(
        year: 2026,
        month: 11,
        currency: php,
        today: today,
        flows: [
          flow(
            income: {'salary': t(1000) + t(500, usd)},
            expenses: {'food': t(200, usd)},
          ),
        ],
      );
      expect(r.current.income, p(1000));
      expect(r.current.expenses, p(0));
      expect(r.otherIncome, t(500, usd));
      expect(r.otherExpenses, t(200, usd));
      expect(r.spending, isEmpty); // nothing in PHP
      expect(r.isEmpty, isFalse);
    });

    test('with rates, other currencies count at the rate on each month\'s '
        'last day (today for this month); without one they stay apart', () {
      final rates = RateBook([
        DatedRate(
          ExchangeRate.parse(usd, php, '50'),
          CalendarDate(2026, 10, 1),
        ),
        DatedRate(
          ExchangeRate.parse(usd, php, '58'),
          CalendarDate(2026, 11, 10),
        ),
      ]);
      final r = calc.monthly(
        year: 2026,
        month: 11,
        currency: php,
        today: today,
        rates: rates,
        flows: [
          flow(expenses: {'food': t(100, usd)}), // Sep: no rate yet
          flow(expenses: {'food': t(100, usd)}), // Oct 31: 50
          flow(
            income: {'salary': t(1000) + t(500, usd)},
            expenses: {'food': t(200, usd), 'fees': t(300, eur)},
          ),
        ],
      );
      expect(r.current.income, p(1000 + 29000));
      expect(r.current.expenses, p(11600));
      expect(r.otherIncome.isZero, isTrue);
      expect(r.otherExpenses, t(300, eur)); // no EUR rate
      expect(r.previous!.expenses, p(5000));
      expect(r.trend.first.expenses, p(0));
      expect(r.spending.single.categoryId, 'food');
      expect(r.spending.single.amount, p(11600));
      expect(r.spending.single.previous, p(5000));
    });

    test('an empty month', () {
      final r = calc.monthly(
        year: 2026,
        month: 11,
        currency: php,
        today: today,
        flows: [flow(), flow()],
      );
      expect(r.isEmpty, isTrue);
      expect(r.spending, isEmpty);
      expect(r.dailyAverageSpending, p(0));
    });

    test('no flows is an error', () {
      expect(
        () => calc.monthly(
          year: 2026,
          month: 11,
          currency: php,
          today: today,
          flows: const [],
        ),
        throwsArgumentError,
      );
    });
  });

  group('shares', () {
    test('always add up to 100 % (largest remainder)', () {
      final s = ReportCalculator.shares(
        {'a': t(100), 'b': t(100), 'c': t(100)},
        const {},
        php,
      );
      expect([for (final x in s) x.shareBasisPoints], [3334, 3333, 3333]);
    });

    test('refunds larger than spending: listed last with no share', () {
      final s = ReportCalculator.shares(
        {'a': t(-300), 'b': t(900), 'c': t(0)},
        {'a': t(100)},
        php,
      );
      expect([for (final x in s) x.categoryId], ['b', 'a']);
      expect([for (final x in s) x.shareBasisPoints], [10000, 0]);
      expect(s.last.change, p(-400));
    });

    test('ties are ordered by category id', () {
      final s = ReportCalculator.shares({'z': t(5), 'a': t(5)}, const {}, php);
      expect([for (final x in s) x.categoryId], ['a', 'z']);
    });
  });

  group('rates', () {
    test('savings rate', () {
      expect(ReportCalculator.savingsRate(p(3), p(2)), 3333);
      expect(ReportCalculator.savingsRate(p(3), p(1)), 6667);
      expect(ReportCalculator.savingsRate(p(1000), p(1500)), -5000);
      expect(ReportCalculator.savingsRate(p(0), p(10)), isNull);
      expect(ReportCalculator.savingsRate(p(-5), p(0)), isNull);
    });

    test('change from the month before', () {
      expect(ReportCalculator.changeBasisPoints(p(150), p(100)), 5000);
      expect(ReportCalculator.changeBasisPoints(p(50), p(100)), -5000);
      expect(ReportCalculator.changeBasisPoints(p(2), p(3)), -3333);
      expect(ReportCalculator.changeBasisPoints(p(100), p(0)), isNull);
    });

    test('days counted', () {
      final today = CalendarDate(2028, 2, 10);
      expect(ReportCalculator.daysCounted(2028, 2, today), 10);
      expect(ReportCalculator.daysCounted(2028, 1, today), 31);
      expect(ReportCalculator.daysCounted(2027, 2, today), 28);
      expect(
        ReportCalculator.daysCounted(2026, 2, CalendarDate(2028, 3, 1)),
        28,
      );
      expect(ReportCalculator.daysCounted(2028, 3, today), 0);
    });
  });

  test('MonthFlow and CategoryShare value semantics', () {
    final a = MonthFlow(year: 2026, month: 1, income: p(1), expenses: p(2));
    final b = MonthFlow(year: 2026, month: 1, income: p(1), expenses: p(2));
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a.toString(), contains('2026-1'));
    final s = CategoryShare(
      categoryId: 'x',
      amount: p(1),
      previous: p(0),
      shareBasisPoints: 10000,
    );
    expect(
      s,
      CategoryShare(
        categoryId: 'x',
        amount: p(1),
        previous: p(0),
        shareBasisPoints: 10000,
      ),
    );
    expect(s.hashCode, isNot(0));
    expect(s.toString(), contains('10000 bp'));
  });

  // The acceptance criterion of M3.7: a report's month totals equal the
  // engine's cash flow over the raw postings, for any postings.
  test('report totals equal the engine over random postings', () {
    final random = Random(37);
    final categories = [
      for (var i = 0; i < 6; i++)
        CategoryInfo(id: 'in$i', kind: CategoryKind.income),
      for (var i = 0; i < 6; i++)
        CategoryInfo(id: 'ex$i', kind: CategoryKind.expense),
      for (var i = 0; i < 4; i++)
        CategoryInfo(
          id: 'ex${i}child',
          kind: CategoryKind.expense,
          parentId: 'ex$i',
        ),
      const CategoryInfo(id: 'opening', kind: CategoryKind.equity),
    ];
    const engine = FinancialCalculator();
    for (var run = 0; run < 50; run++) {
      final entries = [
        for (var i = 0; i < 200; i++)
          PostedEntry(
            categoryId: categories[random.nextInt(categories.length)].id,
            amount: Money(
              random.nextInt(2000000) - 400000,
              random.nextInt(10) == 0 ? usd : php,
            ),
            occurredOn: CalendarDate(2026, 1, 1).addDays(random.nextInt(365)),
          ),
      ];
      final aggregator = LedgerAggregator(entries);
      final month = 3 + random.nextInt(10);
      final flows = [
        for (var m = month - 5; m <= month; m++)
          engine.cashFlow(
            categories,
            aggregator.categorySums(
              m < 1
                  ? DatePeriod.month(2025, m + 12)
                  : DatePeriod.month(2026, m),
            ),
            rollUpToParent: true,
          ),
      ];
      final r = calc.monthly(
        year: 2026,
        month: month,
        currency: php,
        today: CalendarDate(2026, 12, 31),
        flows: flows,
      );
      final direct = engine.cashFlow(
        categories,
        aggregator.categorySums(DatePeriod.month(2026, month)),
      );
      expect(r.current.income, direct.income.of(php));
      expect(r.current.expenses, direct.expenses.of(php));
      expect(r.current.net, direct.net.of(php));
      expect(r.otherIncome.of(usd), direct.income.of(usd));
      expect(r.otherExpenses.of(usd), direct.expenses.of(usd));
      // Category amounts add up to the month's totals.
      expect(
        Money.sum(r.spending.map((s) => s.amount), php),
        direct.expenses.of(php),
      );
      expect(
        Money.sum(r.income.map((s) => s.amount), php),
        direct.income.of(php),
      );
      final positive = r.spending.where((s) => s.amount.isPositive);
      if (positive.isNotEmpty) {
        expect(positive.fold(0, (a, s) => a + s.shareBasisPoints), 10000);
      }
    }
  });
}
