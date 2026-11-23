import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/analytics/presentation/period_report_view_model.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/date_style.dart';
import 'package:flutter_test/flutter_test.dart';

const php = Currencies.php;
Money p(int pesos) => Money(pesos * 100, php);
CurrencyTotals t(int pesos) => CurrencyTotals.of([p(pesos)]);
CalendarDate d(int y, int m, int day) => CalendarDate(y, m, day);

CashFlow flow({int food = 0, int salary = 0}) => CashFlow(
  income: t(salary),
  expenses: t(food),
  incomeByCategory: {if (salary != 0) 'salary': t(salary)},
  expensesByCategory: {if (food != 0) 'food': t(food)},
);

PeriodReportViewModel vmOf(
  DatePeriod period,
  CalendarDate today, {
  CashFlow? current,
  CashFlow? soFar,
  CashFlow? previous,
  CashFlow? lastYear,
  Map<String, CategoryRow> categories = const {},
}) {
  final plan = ReportPlan.of(period, today);
  final report = const PeriodReportCalculator().build(
    plan: plan,
    currency: php,
    today: today,
    current: current ?? flow(),
    soFar: plan.counted == null ? null : (soFar ?? current ?? flow()),
    previous: previous ?? flow(),
    lastYear: lastYear ?? flow(),
    buckets: [for (final _ in plan.buckets) flow()],
    lastYearBuckets: [for (final _ in plan.lastYearBuckets) flow()],
  );
  return periodReportViewModelOf(report: report, categories: categories);
}

PeriodCategoryLine line({
  int amount = 0,
  int soFar = 0,
  int lastYear = 0,
  int share = 10000,
}) => PeriodCategoryLine(
  change: CategoryChange(
    categoryId: 'food',
    amount: p(amount),
    amountSoFar: p(soFar),
    previous: p(0),
    lastYear: p(lastYear),
    shareBasisPoints: share,
  ),
  name: 'Food',
  icon: null,
);

/// The Year and Custom views' words and labels (M4.5b).
void main() {
  tearDown(() => DateStyle.current = DateStyle.monthFirst);

  group('periodLabel', () {
    test('years, months and days', () {
      expect(periodLabel(DatePeriod.year(2026)), '2026');
      expect(
        periodLabel(DatePeriod(d(2025, 1, 1), d(2026, 12, 31))),
        '2025 – 2026',
      );
      expect(periodLabel(DatePeriod.month(2026, 10)), 'October 2026');
      expect(
        periodLabel(DatePeriod(d(2026, 11, 23), d(2026, 11, 23))),
        'Nov 23, 2026',
      );
    });

    test('ranges within a year and across years', () {
      expect(
        periodLabel(DatePeriod(d(2026, 9, 1), d(2026, 11, 23))),
        'Sep 1 – Nov 23, 2026',
      );
      expect(
        periodLabel(DatePeriod(d(2026, 9, 1), d(2026, 11, 30))),
        'Sep 1 – Nov 30, 2026',
      );
      expect(
        periodLabel(DatePeriod(d(2025, 12, 1), d(2026, 1, 31))),
        'Dec 1, 2025 – Jan 31, 2026',
      );
    });

    test("follows the user's date style", () {
      final range = DatePeriod(d(2026, 9, 1), d(2026, 11, 23));
      DateStyle.current = DateStyle.dayFirst;
      expect(periodLabel(range), '1 Sep – 23 Nov 2026');
      DateStyle.current = DateStyle.iso;
      expect(periodLabel(range), '2026-09-01 – 2026-11-23');
    });
  });

  test('bucket labels and the first custom dates', () {
    final oct = DatePeriod.month(2026, 10);
    expect(bucketLabel(oct, ReportGrouping.month), 'Oct');
    expect(bucketLabel(oct, ReportGrouping.year), '2026');
    expect(
      bucketLabel(
        DatePeriod(d(2026, 10, 23), d(2026, 10, 23)),
        ReportGrouping.day,
      ),
      '23',
    );
    expect(
      defaultCustomPeriod(d(2026, 11, 23)),
      DatePeriod(d(2026, 9, 1), d(2026, 11, 30)),
    );
    expect(
      defaultCustomPeriod(d(2027, 1, 15)),
      DatePeriod(d(2026, 11, 1), d(2027, 1, 31)),
    );
  });

  group('a year under way', () {
    final vm = vmOf(
      DatePeriod.year(2026),
      d(2026, 11, 23),
      current: flow(food: 120000, salary: 300000),
      soFar: flow(food: 100000, salary: 250000),
      previous: flow(food: 125000, salary: 250000),
      lastYear: flow(food: 125000, salary: 250000),
      categories: {
        'food': const CategoryRow(
          id: 'food',
          createdAt: 0,
          updatedAt: 0,
          version: 1,
          profileId: 'p',
          name: 'Food',
          kind: CategoryKind.expense,
          icon: 'restaurant',
          isArchived: false,
          sortOrder: 0,
        ),
      },
    );

    test('compares the days so far with the same days last year, once', () {
      expect(vm.title, '2026');
      expect(vm.isUnderWay, isTrue);
      expect(vm.lastYearLabel, 'Jan 1 – Nov 23, 2025');
      expect(vm.previousLabel, isNull); // the year before is last year
      expect(vm.comparisons, [
        'Spending so far: ₱25,000.00 less than Jan 1 – Nov 23, 2025 (−20%)',
        'Income so far: the same as Jan 1 – Nov 23, 2025',
      ]);
    });

    test('savings over the whole year, the average over the days so far', () {
      expect(vm.savingsSentence, 'You kept 60% of what came in');
      // ₱100,000.00 over Jan 1 – Nov 23 (327 days).
      expect(vm.dailyAverageSentence, 'Average spending ₱305.81 a day so far');
    });

    test('categories with names, against this time last year', () {
      final food = vm.spending.single;
      expect(food.name, 'Food');
      expect(food.icon, 'restaurant');
      expect(vm.income.single.name, 'Other'); // not in the map
      expect(
        periodCategoryCaption(
          food,
          total: 'spending',
          hasStarted: vm.hasStarted,
          isUnderWay: vm.isUnderWay,
        ),
        '100% of spending · ₱25,000.00 less than this time last year',
      );
    });

    test('one bar pair per month', () {
      final bars = vm.bars(ComparisonMeasure.spent);
      expect(vm.chartTitle, 'By month');
      expect(bars, hasLength(12));
      expect(bars.first.label, 'Jan');
      expect(bars.first.spokenLabel, 'January 2026');
      expect(bars.last.period, DatePeriod.month(2026, 12));
      expect(vm.bars(ComparisonMeasure.income).first.current, p(0));
    });
  });

  test('a finished custom period: last year, then the days before', () {
    final vm = vmOf(
      DatePeriod(d(2026, 3, 1), d(2026, 3, 10)),
      d(2026, 11, 23),
      current: flow(food: 1000),
      previous: flow(food: 800),
    );
    expect(vm.isUnderWay, isFalse);
    expect(vm.chartTitle, 'By day');
    expect(vm.bars(ComparisonMeasure.spent), hasLength(10));
    expect(vm.comparisons, [
      'Nothing recorded in Mar 1 – Mar 10, 2025 to compare with',
      'Spending: ₱200.00 more than Feb 19 – Feb 28, 2026 (+25%)',
    ]);
    expect(vm.dailyAverageSentence, 'Average spending ₱100.00 a day');
    expect(vm.savingsSentence, isNull); // no income
  });

  test('a period that has not started compares nothing', () {
    final vm = vmOf(
      DatePeriod.year(2027),
      d(2026, 11, 23),
      current: flow(food: 500),
    );
    expect(vm.hasStarted, isFalse);
    expect(vm.comparisons, isEmpty);
    expect(vm.dailyAverageSentence, isNull);
    expect(
      periodCategoryCaption(
        vm.spending.single,
        total: 'spending',
        hasStarted: false,
        isUnderWay: false,
      ),
      '100% of spending',
    );
  });

  test('nothing in either period says nothing', () {
    final vm = vmOf(DatePeriod.year(2024), d(2026, 11, 23));
    expect(vm.isEmpty, isTrue);
    expect(vm.comparisons, isEmpty);
    expect(vm.otherCurrencyNotes, isEmpty);
  });

  test('more spent than came in', () {
    final vm = vmOf(
      DatePeriod.month(2026, 3),
      d(2026, 11, 23),
      current: flow(food: 1500, salary: 1000),
    );
    expect(vm.savingsSentence, 'You spent ₱500.00 more than came in');
  });

  group('category captions', () {
    String caption(PeriodCategoryLine l, {bool underWay = false}) =>
        periodCategoryCaption(
          l,
          total: 'spending',
          hasStarted: true,
          isUnderWay: underWay,
        );

    test('more, less, the same and none', () {
      expect(
        caption(line(amount: 600, soFar: 600, lastYear: 500, share: 3700)),
        '37% of spending · ₱100.00 more than last year',
      );
      expect(
        caption(line(amount: 600, soFar: 600, lastYear: 600)),
        '100% of spending · same as last year',
      );
      expect(
        caption(line(amount: 600, soFar: 400), underWay: true),
        '100% of spending · none this time last year',
      );
      // Only dated ahead of today, and nothing last year: no comparison.
      expect(caption(line(amount: 600)), '100% of spending');
    });

    test('refunds above spending', () {
      expect(
        caption(line(amount: -50, soFar: -50, lastYear: 100, share: 0)),
        'Refunds were more than spending · ₱150.00 less than last year',
      );
    });
  });
}
