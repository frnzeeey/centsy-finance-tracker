import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_engine/insights.dart';
import 'package:test/test.dart';

const php = Currencies.php;
const usd = Currencies.usd;
Money p(int minor) => Money(minor, php);

/// Today in every test: December 12, 2026. November is the last complete
/// month.
final today = CalendarDate(2026, 12, 12);
CalendarDate dec(int day) => CalendarDate(2026, 12, day);
CalendarDate nov(int day) => CalendarDate(2026, 11, day);

CurrencyTotals t(int minor) =>
    minor == 0 ? CurrencyTotals.zero : CurrencyTotals.of([p(minor)]);

CashFlow flow({int income = 0, Map<String, int> spend = const {}}) => CashFlow(
  income: t(income),
  expenses: t(spend.values.fold(0, (a, b) => a + b)),
  incomeByCategory: {if (income != 0) 'salary': t(income)},
  expensesByCategory: {for (final e in spend.entries) e.key: t(e.value)},
);

/// [flows] as consecutive months, the last one November 2026.
List<InsightMonth> months(List<CashFlow> flows) {
  final out = <InsightMonth>[];
  for (var i = 0; i < flows.length; i++) {
    final back = flows.length - 1 - i;
    final total = 2026 * 12 + 10 - back; // November = month index 10
    out.add(
      InsightMonth(DatePeriod.month(total ~/ 12, total % 12 + 1), flows[i]),
    );
  }
  return out;
}

const calc = InsightCalculator();

InsightInputs inputs({
  List<InsightMonth> months = const [],
  BudgetPeriodProgress? currentBudget,
  List<BudgetPeriodProgress> pastBudgets = const [],
  List<ExpenseRecord> expenses = const [],
  List<RecurringHistory> recurring = const [],
  CalendarDate? on,
}) => InsightInputs(
  currency: php,
  today: on ?? today,
  months: months,
  currentBudget: currentBudget,
  pastBudgets: pastBudgets,
  expenses: expenses,
  recurring: recurring,
);

BudgetLineProgress budgetLine(
  String category,
  int spent,
  int limit, {
  BudgetStatus? status,
}) => BudgetLineProgress(
  line: BudgetLineInfo(
    id: 'l-$category',
    categoryId: category,
    limit: p(limit),
  ),
  spent: p(spent),
  usedBasisPoints: BudgetCalculator.basisPoints(p(spent), p(limit)),
  status: status ?? BudgetCalculator.statusOf(p(spent), p(limit)),
  otherCurrencies: CurrencyTotals.zero,
);

BudgetPeriodProgress budget(
  DatePeriod period,
  List<BudgetLineProgress> lines,
) => BudgetPeriodProgress(
  period,
  BudgetProgress(
    currency: php,
    lines: lines,
    totalLimit: Money.sum(lines.map((l) => l.limit), php),
    totalSpent: Money.sum(lines.map((l) => l.spent), php),
  ),
);

var _ids = 0;
ExpenseRecord expense(
  int minor,
  CalendarDate on, {
  String? id,
  String account = 'cash',
  String? category = 'food',
  String? payee,
  Currency currency = php,
}) => ExpenseRecord(
  transactionId: id ?? 'tx-${(_ids++).toString().padLeft(4, '0')}',
  occurredOn: on,
  accountId: account,
  categoryId: category,
  payee: payee,
  amount: Money(minor, currency),
);

void main() {
  group('category changes', () {
    test('a clear rise is noticed against the median month', () {
      final result = calc.categoryChanges(
        inputs(
          months: months([
            flow(spend: {'groceries': 500000}),
            flow(spend: {'groceries': 520000}),
            flow(spend: {'groceries': 480000}),
            flow(spend: {'groceries': 700000}),
          ]),
        ),
      );
      expect(result, hasLength(1));
      final i = result.single;
      expect(i.key, 'category_rising:groceries:2026-11');
      expect(i.rising, isTrue);
      expect(i.amount, p(700000));
      expect(i.typical, p(500000));
      expect(i.difference, p(200000));
      expect(i.changeBasisPoints, 4000);
      expect(i.severity, InsightSeverity.notice);
      expect(i.basis, const InsightBasis(months: 3, samples: 4));
      expect(i.categoryIds, ['groceries']);
      expect(i.transactionIds, isEmpty);
      expect(i.generatedFor, today);
    });

    test('twice the typical month or more needs attention', () {
      final result = calc.categoryChanges(
        inputs(
          months: months([
            for (var i = 0; i < 3; i++) flow(spend: {'dining': 300000}),
            flow(spend: {'dining': 600000}),
          ]),
        ),
      );
      expect(result.single.severity, InsightSeverity.attention);
      expect(result.single.changeBasisPoints, 10000);
    });

    test('a clear fall is information, including falling to nothing', () {
      final result = calc.categoryChanges(
        inputs(
          months: months([
            for (var i = 0; i < 3; i++)
              flow(spend: {'transport': 400000, 'fun': 200000}),
            flow(spend: {'transport': 200000}),
          ]),
        ),
      );
      expect(result.map((i) => i.key), [
        'category_falling:fun:2026-11',
        'category_falling:transport:2026-11',
      ]);
      expect(result.first.amount, p(0));
      expect(result.first.changeBasisPoints, -10000);
      expect(result.every((i) => i.severity == InsightSeverity.info), isTrue);
    });

    test('small changes are not mentioned, by share or by amount', () {
      final result = calc.categoryChanges(
        inputs(
          months: months([
            for (var i = 0; i < 3; i++)
              flow(spend: {'groceries': 500000, 'snacks': 5000}),
            // +20% groceries; +80% snacks but only ₱40.
            flow(spend: {'groceries': 600000, 'snacks': 9000}),
          ]),
        ),
      );
      expect(result, isEmpty);
    });

    test('a category the typical month does not have is not compared', () {
      final result = calc.categoryChanges(
        inputs(
          months: months([
            flow(spend: {'food': 100000}),
            flow(spend: {'food': 100000}),
            flow(spend: {'food': 100000, 'gifts': 900000}),
            flow(spend: {'food': 100000, 'gifts': 900000}),
          ]),
        ),
      );
      expect(result, isEmpty);
    });

    test('says nothing with fewer than three earlier months', () {
      final three = months([
        flow(spend: {'food': 100000}),
        flow(spend: {'food': 100000}),
        flow(spend: {'food': 900000}),
      ]);
      expect(calc.categoryChanges(inputs(months: three)), isEmpty);
    });

    test('empty months before the user started do not count as history', () {
      final result = calc.categoryChanges(
        inputs(
          months: months([
            flow(),
            flow(),
            flow(),
            flow(spend: {'food': 100000}),
            flow(spend: {'food': 100000}),
            flow(spend: {'food': 900000}),
          ]),
        ),
      );
      expect(result, isEmpty);
    });

    test('an empty month after the start still counts', () {
      final result = calc.categoryChanges(
        inputs(
          months: months([
            flow(spend: {'food': 100000}),
            flow(),
            flow(spend: {'food': 100000}),
            flow(spend: {'food': 100000}),
            flow(spend: {'food': 900000}),
          ]),
        ),
      );
      expect(result.single.basis.months, 4);
      expect(result.single.typical, p(100000));
    });

    test('the typical month comes from the last six months at most', () {
      final result = calc.categoryChanges(
        inputs(
          months: months([
            for (var i = 0; i < 4; i++) flow(spend: {'food': 9000000}),
            for (var i = 0; i < 6; i++) flow(spend: {'food': 100000}),
            flow(spend: {'food': 300000}),
          ]),
        ),
      );
      expect(result.single.typical, p(100000));
      expect(result.single.basis.months, 6);
    });

    test('refuses months that are not consecutive, complete or whole', () {
      final m = months([flow(), flow(), flow(), flow()]);
      expect(
        () => calc.categoryChanges(inputs(months: [m[0], m[2], m[3]])),
        throwsArgumentError,
      );
      expect(
        () => calc.categoryChanges(
          inputs(
            months: [...m, InsightMonth(DatePeriod.month(2026, 12), flow())],
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => InsightMonth(DatePeriod(nov(2), nov(30)), flow()),
        throwsArgumentError,
      );
      expect(
        () => InsightMonth(DatePeriod(nov(1), nov(29)), flow()),
        throwsArgumentError,
      );
    });

    test('no months, no insights', () {
      expect(calc.insights(inputs()), isEmpty);
    });
  });

  group('income', () {
    test('income that varies a lot is irregular, and nothing else is said', () {
      final result = calc.income(
        inputs(
          months: months([
            flow(income: 100000),
            flow(income: 300000),
            flow(income: 50000),
            flow(income: 250000),
          ]),
        ),
      );
      final i = result.single as IrregularIncomeInsight;
      expect(i.key, 'income_irregular');
      expect(i.typical, p(175000));
      expect(i.lowest, p(50000));
      expect(i.highest, p(300000));
      expect(i.variationBasisPoints, 5714);
      expect(i.severity, InsightSeverity.info);
    });

    test('a steady income that falls clearly is a drop', () {
      final result = calc.income(
        inputs(
          months: months([
            for (var i = 0; i < 3; i++) flow(income: 3000000),
            flow(income: 2000000),
          ]),
        ),
      );
      final i = result.single as IncomeDropInsight;
      expect(i.key, 'income_drop:2026-11');
      expect(i.amount, p(2000000));
      expect(i.typical, p(3000000));
      expect(i.changeBasisPoints, -3333);
    });

    test('small drops, rises and no income say nothing', () {
      for (final last in [2700000, 3500000]) {
        expect(
          calc.income(
            inputs(
              months: months([
                for (var i = 0; i < 3; i++) flow(income: 3000000),
                flow(income: last),
              ]),
            ),
          ),
          isEmpty,
        );
      }
      expect(
        calc.income(
          inputs(
            months: months([
              for (var i = 0; i < 4; i++) flow(spend: {'food': 1000}),
            ]),
          ),
        ),
        isEmpty,
      );
      // A drop of 50% that is only ₱50.
      expect(
        calc.income(
          inputs(
            months: months([
              for (var i = 0; i < 3; i++) flow(income: 10000),
              flow(income: 5000),
            ]),
          ),
        ),
        isEmpty,
      );
    });
  });

  group('savings', () {
    test('keeping clearly less than usual is noticed', () {
      final result = calc.savings(
        inputs(
          months: months([
            for (var i = 0; i < 3; i++)
              flow(income: 3000000, spend: {'food': 2000000}),
            flow(income: 3000000, spend: {'food': 2600000}),
          ]),
        ),
      );
      final i = result.single;
      expect(i.key, 'savings_drop:2026-11');
      expect(i.kept, p(400000));
      expect(i.typical, p(1000000));
      expect(i.difference, p(-600000));
      expect(i.severity, InsightSeverity.notice);
    });

    test('spending more than came in needs attention', () {
      final result = calc.savings(
        inputs(
          months: months([
            for (var i = 0; i < 3; i++)
              flow(income: 3000000, spend: {'food': 2000000}),
            flow(income: 3000000, spend: {'food': 3500000}),
          ]),
        ),
      );
      expect(result.single.kept, p(-500000));
      expect(result.single.severity, InsightSeverity.attention);
    });

    test('a small drop, or no usual savings, says nothing', () {
      expect(
        calc.savings(
          inputs(
            months: months([
              for (var i = 0; i < 3; i++)
                flow(income: 3000000, spend: {'food': 2000000}),
              flow(income: 3000000, spend: {'food': 2100000}),
            ]),
          ),
        ),
        isEmpty,
      );
      expect(
        calc.savings(
          inputs(
            months: months([
              for (var i = 0; i < 4; i++)
                flow(income: 1000000, spend: {'food': 2000000}),
            ]),
          ),
        ),
        isEmpty,
      );
    });
  });

  group('budget pace', () {
    final december = DatePeriod.month(2026, 12);

    test('a line on pace to pass its limit is noticed', () {
      final result = calc.budgetPace(
        inputs(
          currentBudget: budget(december, [
            budgetLine('food', 500000, 1000000),
            budgetLine('fun', 300000, 1000000),
            budgetLine('bills', 1200000, 1000000),
            budgetLine('gifts', 0, 1000000),
          ]),
        ),
      );
      final i = result.single;
      expect(i.key, 'budget_pace:food:2026-12-01');
      expect(i.spent, p(500000));
      expect(i.limit, p(1000000));
      expect(i.projected, p(1291667)); // 500,000 × 31 ÷ 12
      expect(i.daysCounted, 12);
      expect(i.basis, const InsightBasis(months: 0, samples: 12));
    });

    test('too early, on the last day, or outside the period: nothing', () {
      final lines = [budgetLine('food', 900000, 1000000)];
      for (final on in [dec(6), dec(31), CalendarDate(2027, 1, 2)]) {
        expect(
          calc.budgetPace(
            inputs(on: on, currentBudget: budget(december, lines)),
          ),
          isEmpty,
          reason: '$on',
        );
      }
      expect(
        calc.budgetPace(
          inputs(on: dec(7), currentBudget: budget(december, lines)),
        ),
        hasLength(1),
      );
    });
  });

  group('repeated overruns', () {
    final sep = DatePeriod.month(2026, 9);
    final oct = DatePeriod.month(2026, 10);
    final novP = DatePeriod.month(2026, 11);

    test('over in two of the last three months is noticed; all three needs '
        'attention; once is not mentioned', () {
      final result = calc.repeatedOverruns(
        inputs(
          pastBudgets: [
            budget(DatePeriod.month(2026, 8), [
              budgetLine('fun', 2000000, 1000000),
            ]),
            budget(sep, [
              budgetLine('food', 1100000, 1000000),
              budgetLine('transport', 600000, 500000),
              budgetLine('fun', 100, 1000000),
            ]),
            budget(oct, [
              budgetLine('food', 900000, 1000000),
              budgetLine('transport', 600000, 500000),
              budgetLine('fun', 2000000, 1000000),
            ]),
            budget(novP, [
              budgetLine('food', 1200000, 1000000),
              budgetLine('transport', 700000, 500000),
            ]),
          ],
        ),
      );
      expect(result.map((i) => i.key), [
        'budget_overruns:food:2026-11-01',
        'budget_overruns:transport:2026-11-01',
      ]);
      expect(result.first.overPeriods, [sep, novP]);
      expect(result.first.periodsLookedAt, 3);
      expect(result.first.severity, InsightSeverity.notice);
      expect(result.last.severity, InsightSeverity.attention);
    });

    test('fewer than three periods says nothing', () {
      expect(
        calc.repeatedOverruns(
          inputs(
            pastBudgets: [
              budget(oct, [budgetLine('food', 2000000, 1000000)]),
              budget(novP, [budgetLine('food', 2000000, 1000000)]),
            ],
          ),
        ),
        isEmpty,
      );
    });
  });

  group('recurring increases', () {
    test('the latest amount above the one before is noticed', () {
      final result = calc.recurringIncreases(
        inputs(
          recurring: [
            RecurringHistory('streaming', [
              RecurringOccurrence(CalendarDate(2026, 10, 5), p(54900)),
              RecurringOccurrence(nov(5), p(61900)),
              RecurringOccurrence(CalendarDate(2026, 9, 5), p(54900)),
              RecurringOccurrence(dec(30), p(99900)), // ahead of today
            ]),
            RecurringHistory('rent', [
              RecurringOccurrence(CalendarDate(2026, 10, 1), p(1500000)),
              RecurringOccurrence(nov(1), p(1500000)),
            ]),
            RecurringHistory('gym', [
              RecurringOccurrence(CalendarDate(2026, 10, 1), p(150000)),
              RecurringOccurrence(nov(1), p(120000)),
            ]),
            RecurringHistory('new', [RecurringOccurrence(nov(1), p(1000))]),
            RecurringHistory('abroad', [
              RecurringOccurrence(CalendarDate(2026, 10, 1), Money(999, usd)),
              RecurringOccurrence(nov(1), p(100000)),
            ]),
          ],
        ),
      );
      final i = result.single;
      expect(i.key, 'recurring_increase:streaming:2026-11-05');
      expect(i.previous, p(54900));
      expect(i.previousOn, CalendarDate(2026, 10, 5));
      expect(i.latest, p(61900));
      expect(i.difference, p(7000));
      expect(i.changeBasisPoints, 1275);
      expect(i.basis.samples, 3);
    });
  });

  group('unusual expenses', () {
    List<ExpenseRecord> usualFood() => [
      for (var d = 1; d <= 10; d++)
        expense(18000 + d * 400, CalendarDate(2026, 10, d)),
    ];

    test('a recent expense far above the category is noticed', () {
      final big = expense(150000, dec(10), id: 'tx-big');
      final result = calc.unusualExpenses(
        inputs(expenses: [...usualFood(), big]),
      );
      final i = result.single;
      expect(i.key, 'unusual_expense:tx-big');
      expect(i.amount, p(150000));
      expect(i.typical, p(20200)); // median of 18,400 … 22,000
      expect(i.categoryId, 'food');
      expect(i.occurredOn, dec(10));
      expect(i.transactionIds, ['tx-big']);
      expect(i.basis.samples, 10);
    });

    test('ordinary, older, split, other-currency or thin history: nothing', () {
      final result = calc.unusualExpenses(
        inputs(
          expenses: [
            ...usualFood(),
            expense(30000, dec(10)), // under twice the median
            expense(150000, nov(1)), // older than 30 days
            expense(150000, dec(10), category: null), // a split
            expense(150000, dec(10), currency: usd),
            expense(150000, dec(13)), // ahead of today
            for (var d = 1; d <= 5; d++)
              expense(10000, CalendarDate(2026, 10, d), category: 'books'),
            expense(90000, dec(10), category: 'books'), // 5 samples only
          ],
        ),
      );
      expect(result, isEmpty);
    });

    test('a wide but ordinary spread is not unusual', () {
      final result = calc.unusualExpenses(
        inputs(
          expenses: [
            for (var d = 1; d <= 10; d++)
              expense(d.isEven ? 10000 : 60000, CalendarDate(2026, 10, d)),
            expense(80000, dec(10)),
          ],
        ),
      );
      expect(result, isEmpty);
    });
  });

  group('possible duplicates', () {
    test('same account, amount and payee a day apart', () {
      final result = calc.possibleDuplicates(
        inputs(
          expenses: [
            expense(25000, dec(11), id: 'b', payee: 'JOLLIBEE'),
            expense(25000, dec(10), id: 'a', payee: 'Jollibee'),
          ],
        ),
      );
      final i = result.single;
      expect(i.key, 'possible_duplicate:a:b');
      expect(i.firstOn, dec(10));
      expect(i.secondOn, dec(11));
      expect(i.amount, p(25000));
      expect(i.accountId, 'cash');
      expect(i.transactionIds, ['a', 'b']);
      expect(i.severity, InsightSeverity.attention);
    });

    test('without payees, the same category counts; without either, no', () {
      final result = calc.possibleDuplicates(
        inputs(
          expenses: [
            expense(25000, dec(10), id: 'c1'),
            expense(25000, dec(10), id: 'c2'),
            expense(9000, dec(10), id: 's1', category: null),
            expense(9000, dec(10), id: 's2', category: null),
          ],
        ),
      );
      expect(result.single.key, 'possible_duplicate:c1:c2');
    });

    test('apart in days, accounts, amounts or time: no', () {
      final result = calc.possibleDuplicates(
        inputs(
          expenses: [
            expense(25000, dec(1), payee: 'Grab'),
            expense(25000, dec(4), payee: 'Grab'),
            expense(30000, dec(10), payee: 'Shell'),
            expense(30000, dec(10), payee: 'Shell', account: 'card'),
            expense(40000, dec(10), payee: 'Mercury'),
            expense(40001, dec(10), payee: 'Mercury'),
            expense(50000, CalendarDate(2026, 10, 1), payee: 'Old'),
            expense(50000, CalendarDate(2026, 10, 1), payee: 'Old'),
          ],
        ),
      );
      expect(result, isEmpty);
    });
  });

  group('all rules together', () {
    InsightInputs everything({bool reversed = false}) {
      List<T> order<T>(List<T> l) => reversed ? l.reversed.toList() : l;
      return inputs(
        months: months([
          for (var i = 0; i < 3; i++)
            flow(income: 3000000, spend: {'groceries': 500000}),
          flow(income: 3000000, spend: {'groceries': 1200000}),
        ]),
        currentBudget: budget(DatePeriod.month(2026, 12), [
          budgetLine('groceries', 500000, 1000000),
        ]),
        expenses: order([
          expense(25000, dec(10), id: 'd1', payee: 'Jollibee'),
          expense(25000, dec(10), id: 'd2', payee: 'Jollibee'),
          expense(9000, dec(9), id: 'z'),
        ]),
      );
    }

    test('most pressing first, in a stable order', () {
      final result = calc.insights(everything());
      expect(result.map((i) => i.key), [
        'possible_duplicate:d1:d2',
        'category_rising:groceries:2026-11',
        'budget_pace:groceries:2026-12-01',
        'savings_drop:2026-11',
      ]);
      expect(result.map((i) => i.severity), [
        InsightSeverity.attention,
        InsightSeverity.attention,
        InsightSeverity.notice,
        InsightSeverity.notice,
      ]);
      expect(() => result.add(result.first), throwsUnsupportedError);
    });

    test('the same inputs in any order give the same insights', () {
      final a = calc.insights(everything()).map((i) => i.key).toList();
      final b = calc
          .insights(everything(reversed: true))
          .map((i) => i.key)
          .toList();
      expect(b, a);
    });

    test('thresholds can be tightened', () {
      const strict = InsightCalculator(
        thresholds: InsightThresholds(categoryChangeBasisPoints: 20000),
      );
      expect(
        strict.insights(everything()).map((i) => i.kind),
        isNot(contains('category_rising')),
      );
      expect(
        const InsightThresholds().minimumChange(Currencies.jpy),
        Money(100, Currencies.jpy),
      );
    });

    test('kinds, keys and descriptions read plainly', () {
      final result = calc.insights(everything());
      expect(
        result.first.toString(),
        'PossibleDuplicateInsight(possible_duplicate:d1:d2, attention)',
      );
      expect(
        const InsightBasis(months: 3, samples: 4).toString(),
        'InsightBasis(3 months, 4 samples)',
      );
      expect(
        const InsightBasis(months: 3, samples: 4).hashCode,
        const InsightBasis(months: 3, samples: 4).hashCode,
      );
    });
  });
}
