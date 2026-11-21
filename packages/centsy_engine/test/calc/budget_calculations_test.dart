import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

const php = Currencies.php;
Money p(int minor) => Money(minor, php);

const categories = [
  CategoryInfo(id: 'food', kind: CategoryKind.expense),
  CategoryInfo(id: 'dining', kind: CategoryKind.expense, parentId: 'food'),
  CategoryInfo(id: 'groceries', kind: CategoryKind.expense, parentId: 'food'),
  CategoryInfo(id: 'transport', kind: CategoryKind.expense),
  CategoryInfo(id: 'fun', kind: CategoryKind.expense),
  CategoryInfo(id: 'salary', kind: CategoryKind.income),
  CategoryInfo(id: 'opening', kind: CategoryKind.equity),
];

BudgetLineInfo line(String category, int limit) =>
    BudgetLineInfo(id: 'l-$category', categoryId: category, limit: p(limit));

PostedEntry spend(
  String category,
  int minor,
  CalendarDate on, [
  Currency c = php,
]) =>
    PostedEntry(categoryId: category, amount: Money(minor, c), occurredOn: on);

const calc = BudgetCalculator();

BudgetProgress progressOf(
  List<BudgetLineInfo> lines,
  List<PostedEntry> entries,
  DatePeriod period,
) => calc.progress(
  currency: php,
  lines: lines,
  categories: categories,
  categorySums: LedgerAggregator(entries).categorySums(period),
);

void main() {
  group('worsened lines', worsenedTests);
  final nov = DatePeriod.month(2026, 11);
  final d = CalendarDate(2026, 11, 15);

  test('a parent line counts its subcategories; refunds reduce it', () {
    final result = progressOf(
      [line('food', 1000000)],
      [
        spend('food', 100000, d),
        spend('dining', 250000, d),
        spend('groceries', 400000, d),
        spend('dining', -50000, d), // refund
      ],
      nov,
    );
    final food = result.lines.single;
    expect(food.spent, p(700000));
    expect(food.remaining, p(300000));
    expect(food.usedBasisPoints, 7000);
    expect(food.status, BudgetStatus.onTrack);
  });

  test('a subcategory line counts only that subcategory', () {
    final result = progressOf(
      [line('dining', 300000), line('groceries', 500000)],
      [
        spend('food', 999999, d),
        spend('dining', 100000, d),
        spend('groceries', 200000, d),
      ],
      nov,
    );
    expect(result.lines.map((l) => l.spent), [p(100000), p(200000)]);
    expect(result.totalSpent, p(300000));
    expect(result.totalLimit, p(800000));
    expect(result.totalRemaining, p(500000));
  });

  test('statuses: on track, near the limit from 80 %, over above it', () {
    BudgetStatus statusAt(int spent) => progressOf(
      [line('fun', 10000)],
      [if (spent != 0) spend('fun', spent, d)],
      nov,
    ).lines.single.status;
    expect(statusAt(0), BudgetStatus.onTrack);
    expect(statusAt(7999), BudgetStatus.onTrack);
    expect(statusAt(8000), BudgetStatus.nearLimit);
    expect(statusAt(10000), BudgetStatus.nearLimit, reason: 'at, not over');
    expect(statusAt(10001), BudgetStatus.over);
    final over = progressOf(
      [line('fun', 10000), line('transport', 10000)],
      [spend('fun', 13250, d)],
      nov,
    );
    expect(over.lines.first.usedBasisPoints, 13250);
    expect(over.lines.first.remaining, p(-3250));
    expect(over.overLines.map((l) => l.line.categoryId), ['fun']);
  });

  test('refunds exceeding spending: negative spent, 0 % used', () {
    final result = progressOf(
      [line('fun', 10000)],
      [spend('fun', -2000, d)],
      nov,
    ).lines.single;
    expect(result.spent, p(-2000));
    expect(result.usedBasisPoints, 0);
    expect(result.status, BudgetStatus.onTrack);
    expect(result.remaining, p(12000));
  });

  test('month boundaries, including a leap February', () {
    final entries = [
      spend('fun', 100, CalendarDate(2028, 1, 31)),
      spend('fun', 200, CalendarDate(2028, 2, 1)),
      spend('fun', 400, CalendarDate(2028, 2, 29)),
      spend('fun', 800, CalendarDate(2028, 3, 1)),
    ];
    Money spentIn(int month) => progressOf(
      [line('fun', 10000)],
      entries,
      DatePeriod.month(2028, month),
    ).lines.single.spent;
    expect(spentIn(1), p(100));
    expect(spentIn(2), p(600));
    expect(spentIn(3), p(800));
  });

  test('other currencies are reported, never counted against the limit', () {
    final result = progressOf(
      [line('fun', 10000)],
      [spend('fun', 5000, d), spend('fun', 700, d, Currencies.usd)],
      nov,
    ).lines.single;
    expect(result.spent, p(5000));
    expect(
      result.otherCurrencies,
      CurrencyTotals.of([Money(700, Currencies.usd)]),
    );
  });

  test('income, equity and unbudgeted categories are ignored', () {
    final result = progressOf(
      [line('fun', 10000)],
      [
        spend('salary', -500000, d),
        spend('opening', 500000, d),
        spend('transport', 9000, d),
      ],
      nov,
    );
    expect(result.lines.single.spent, p(0));
    expect(result.totalSpent, p(0));
  });

  test('a budget with no lines has zero totals', () {
    final result = progressOf([], [spend('fun', 100, d)], nov);
    expect(result.lines, isEmpty);
    expect(result.totalLimit, p(0));
    expect(result.totalSpent, p(0));
  });

  test('overlapping lines are refused (they would count twice)', () {
    expect(
      () => progressOf([line('food', 1), line('dining', 1)], [], nov),
      throwsA(isA<BudgetOverlapException>()),
    );
    expect(
      () => progressOf([line('dining', 1), line('food', 1)], [], nov),
      throwsA(
        isA<BudgetOverlapException>().having(
          (e) => e.categoryId,
          'categoryId',
          'dining',
        ),
      ),
    );
    expect(
      () => progressOf([line('fun', 1), line('fun', 2)], [], nov),
      throwsA(isA<BudgetOverlapException>()),
    );
    expect(const BudgetOverlapException('x').toString(), contains('x'));
  });

  test('limits must be positive and in the budget currency', () {
    for (final bad in [
      BudgetLineInfo(id: 'a', categoryId: 'fun', limit: p(0)),
      BudgetLineInfo(id: 'a', categoryId: 'fun', limit: p(-1)),
      BudgetLineInfo(
        id: 'a',
        categoryId: 'fun',
        limit: Money(100, Currencies.usd),
      ),
    ]) {
      expect(
        () => progressOf([bad], [], nov),
        throwsArgumentError,
        reason: '${bad.limit}',
      );
    }
  });

  test('postings to an unknown category fail loudly', () {
    expect(
      () => progressOf([line('fun', 1)], [spend('ghost', 1, d)], nov),
      throwsStateError,
    );
  });

  test('basis points round down and do not overflow on huge amounts', () {
    expect(BudgetCalculator.basisPoints(p(1), p(3)), 3333);
    expect(BudgetCalculator.basisPoints(p(2), p(3)), 6666);
    const big = 900000000000000000; // 9e17 minor units
    expect(BudgetCalculator.basisPoints(p(big), p(big)), 10000);
    expect(BudgetCalculator.basisPoints(p(big), p(big ~/ 2)), 20000);
  });

  test('a custom warning share', () {
    const strict = BudgetCalculator(nearLimitBasisPoints: 5000);
    final r = strict.progress(
      currency: php,
      lines: [line('fun', 100)],
      categories: categories,
      categorySums: {
        'fun': CurrencyTotals.of([p(50)]),
      },
    );
    expect(r.lines.single.status, BudgetStatus.nearLimit);
  });

  test('period types have stable codes', () {
    expect(BudgetPeriodType.values.map((t) => t.code), [
      'monthly',
      'weekly',
      'custom',
    ]);
  });
}

void worsenedTests() {
  final d = CalendarDate(2026, 11, 15);
  final nov = DatePeriod.month(2026, 11);
  BudgetProgress at(Map<String, int> spentByCategory) => progressOf(
    [line('food', 10000), line('fun', 10000), line('transport', 10000)],
    [for (final e in spentByCategory.entries) spend(e.key, e.value, d)],
    nov,
  );
  List<(String, BudgetStatus)> worse(BudgetProgress? a, BudgetProgress? b) => [
    for (final l in worsenedBudgetLines(a, b)) (l.line.categoryId, l.status),
  ];

  test('crossing into near the limit or over is reported once', () {
    final before = at({'food': 7000, 'fun': 9000, 'transport': 100});
    final after = at({'food': 8000, 'fun': 10500, 'transport': 200});
    expect(worse(before, after), [
      ('food', BudgetStatus.nearLimit),
      ('fun', BudgetStatus.over),
    ]);
    expect(worse(after, after), isEmpty, reason: 'no change, no alert');
    expect(worse(after, before), isEmpty, reason: 'improvements are quiet');
  });

  test('on track to over in one step is reported as over', () {
    expect(worse(at({}), at({'food': 20000})), [('food', BudgetStatus.over)]);
  });

  test('no budget before (or a new line) counts as on track', () {
    expect(worse(null, at({'food': 9000})), [('food', BudgetStatus.nearLimit)]);
    expect(worse(null, at({})), isEmpty);
    expect(worse(at({'food': 9000}), null), isEmpty);
  });
}
