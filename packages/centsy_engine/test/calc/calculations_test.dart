import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

import '../ledger/fixtures.dart';

List<PostedEntry> posted(JournalEntry e) => [
  for (final p in e.postings)
    PostedEntry(
      accountId: p.accountId,
      categoryId: p.categoryId,
      amount: p.amount,
      occurredOn: e.occurredOn,
    ),
];

final infos = [
  for (final a in accounts)
    AccountInfo(
      id: a.id,
      kind: a.kind,
      currency: a.currency,
      isSpendable: a.kind.spendableByDefault,
    ),
];

final categoryInfos = [
  for (final c in categories) CategoryInfo(id: c.id, kind: c.kind),
];

const calc = FinancialCalculator();
final nov = DatePeriod.month(2026, 11);

void main() {
  group('a realistic month (hand-computed expectations)', () {
    late List<PostedEntry> entries;

    setUp(() {
      final drafts = <TransactionDraft>[
        OpeningBalanceDraft(
          accountId: 'bpi',
          balance: php(1000000),
          occurredOn: CalendarDate(2026, 11, 1),
        ),
        OpeningBalanceDraft(
          accountId: 'cash',
          balance: php(200000),
          occurredOn: CalendarDate(2026, 11, 1),
        ),
        OpeningBalanceDraft(
          accountId: 'card',
          balance: php(400000),
          occurredOn: CalendarDate(2026, 11, 1),
        ),
        IncomeDraft(
          accountId: 'bpi',
          lines: [CategoryLine('salary', php(3000000))],
          occurredOn: day,
        ),
        ExpenseDraft(
          accountId: 'gcash',
          lines: [CategoryLine('food', php(50000))],
          occurredOn: day,
        ),
        ExpenseDraft(
          accountId: 'card',
          lines: [CategoryLine('shopping', php(200000))],
          occurredOn: day,
        ),
        TransferDraft(
          fromAccountId: 'bpi',
          toAccountId: 'card',
          amount: php(200000),
          occurredOn: day,
        ),
        RefundDraft(
          accountId: 'card',
          lines: [CategoryLine('shopping', php(30000))],
          occurredOn: day,
        ),
        TransferDraft(
          fromAccountId: 'bpi',
          toAccountId: 'gcash',
          amount: php(100000),
          occurredOn: day,
        ),
        TransferDraft(
          fromAccountId: 'bpi',
          toAccountId: 'juan',
          amount: php(500000),
          occurredOn: day,
        ),
        TransferDraft(
          fromAccountId: 'loan',
          toAccountId: 'bpi',
          amount: php(2000000),
          occurredOn: day,
        ),
        DebtRepaymentDraft(
          fromAccountId: 'bpi',
          debtAccountId: 'loan',
          principal: php(200000),
          interest: php(50000),
          interestCategoryId: 'interest',
          occurredOn: day,
        ),
        // Future-dated: not in today's balances, not in November.
        ExpenseDraft(
          accountId: 'cash',
          lines: [CategoryLine('food', php(10000))],
          occurredOn: CalendarDate(2026, 12, 25),
        ),
      ];
      entries = [for (final d in drafts) ...posted(build(d))];
    });

    test('balance sheet as of today', () {
      final agg = LedgerAggregator(entries);
      final sheet = calc.balanceSheet(infos, agg.accountBalances(asOf: day));

      expect(sheet.displayBalances['bpi'], php(4950000));
      expect(sheet.displayBalances['cash'], php(200000));
      expect(sheet.displayBalances['gcash'], php(50000));
      expect(sheet.displayBalances['card'], php(370000), reason: 'owed');
      expect(sheet.displayBalances['loan'], php(1800000), reason: 'owed');
      expect(sheet.displayBalances['juan'], php(500000));
      expect(sheet.displayBalances['card2'], php(0), reason: 'no entries');

      expect(sheet.assets, CurrencyTotals.of([php(5700000)]));
      expect(sheet.liabilities, CurrencyTotals.of([php(2170000)]));
      expect(sheet.netWorth, CurrencyTotals.of([php(3530000)]));
      expect(
        sheet.availableToSpend,
        CurrencyTotals.of([php(5200000)]),
        reason: 'cash+gcash+bpi; not the receivable',
      );
    });

    test(
      'cash flow for November: transfers, repayments, openings excluded',
      () {
        final flow = calc.cashFlow(
          categoryInfos,
          LedgerAggregator(entries).categorySums(nov),
        );
        expect(flow.income, CurrencyTotals.of([php(3000000)]));
        expect(
          flow.expenses,
          CurrencyTotals.of([php(270000)]),
          reason: '500 + 2,000 − 300 refund + 500 interest',
        );
        expect(flow.net, CurrencyTotals.of([php(2730000)]));
        expect(
          flow.expensesByCategory['shopping'],
          CurrencyTotals.of([php(170000)]),
        );
        expect(
          flow.incomeByCategory['salary'],
          CurrencyTotals.of([php(3000000)]),
        );
        expect(flow.expensesByCategory.containsKey('opening'), isFalse);
      },
    );

    test('double-entry identity: net worth = opening equity + net income', () {
      final sheet = calc.balanceSheet(
        infos,
        LedgerAggregator(entries).accountBalances(asOf: day),
      );
      final flow = calc.cashFlow(
        categoryInfos,
        LedgerAggregator(
          entries,
        ).categorySums(DatePeriod(CalendarDate(2026, 1, 1), day)),
      );
      final openingEquity = CurrencyTotals.of([php(1000000 + 200000 - 400000)]);
      expect(sheet.netWorth, openingEquity + flow.net);
    });

    test('future-dated entries appear in projected balances and December', () {
      final agg = LedgerAggregator(entries);
      expect(agg.accountBalances()['cash'], php(190000));
      final dec = calc.cashFlow(
        categoryInfos,
        agg.categorySums(DatePeriod.month(2026, 12)),
      );
      expect(dec.expenses, CurrencyTotals.of([php(10000)]));
      expect(dec.income.isZero, isTrue);
    });
  });

  group('balance sheet flags', () {
    test('includeInNetWorth=false and isSpendable are honoured', () {
      final accts = [
        const AccountInfo(
          id: 'a',
          kind: AccountKind.bank,
          currency: Currencies.php,
          isSpendable: true,
        ),
        const AccountInfo(
          id: 'b',
          kind: AccountKind.savings,
          currency: Currencies.php,
          includeInNetWorth: false,
        ),
        const AccountInfo(
          id: 'c',
          kind: AccountKind.creditCard,
          currency: Currencies.php,
          includeInNetWorth: false,
        ),
      ];
      final sheet = calc.balanceSheet(accts, {
        'a': php(100),
        'b': php(1000),
        'c': php(-50),
      });
      expect(sheet.assets, CurrencyTotals.of([php(100)]));
      expect(sheet.liabilities.isZero, isTrue);
      expect(sheet.availableToSpend, CurrencyTotals.of([php(100)]));
      expect(sheet.displayBalances['c'], php(50));
    });

    test('overdraft and overpaid card count with their real sign', () {
      final accts = [
        const AccountInfo(
          id: 'a',
          kind: AccountKind.bank,
          currency: Currencies.php,
          isSpendable: true,
        ),
        const AccountInfo(
          id: 'c',
          kind: AccountKind.creditCard,
          currency: Currencies.php,
        ),
      ];
      final sheet = calc.balanceSheet(accts, {'a': php(-500), 'c': php(200)});
      expect(sheet.assets, CurrencyTotals.of([php(-500)]));
      expect(sheet.liabilities, CurrencyTotals.of([php(-200)]));
      expect(sheet.netWorth, CurrencyTotals.of([php(-300)]));
    });

    test('balance in the wrong currency is a programming error', () {
      expect(
        () => calc.balanceSheet(
          [
            const AccountInfo(
              id: 'a',
              kind: AccountKind.cash,
              currency: Currencies.php,
            ),
          ],
          {'a': usd(1)},
        ),
        throwsStateError,
      );
    });
  });

  group('cash flow', () {
    test('refunds exceeding spending make expenses negative, not hidden', () {
      final flow = calc.cashFlow(categoryInfos, {
        'food': CurrencyTotals.of([php(-500)]),
      });
      expect(flow.expenses, CurrencyTotals.of([php(-500)]));
      expect(flow.net, CurrencyTotals.of([php(500)]));
    });

    test('child categories roll up to their parent on request', () {
      const cats = [
        CategoryInfo(id: 'food', kind: CategoryKind.expense),
        CategoryInfo(
          id: 'dining',
          kind: CategoryKind.expense,
          parentId: 'food',
        ),
        CategoryInfo(
          id: 'grocery',
          kind: CategoryKind.expense,
          parentId: 'food',
        ),
      ];
      final sums = {
        'food': CurrencyTotals.of([php(100)]),
        'dining': CurrencyTotals.of([php(200)]),
        'grocery': CurrencyTotals.of([php(300)]),
      };
      expect(calc.cashFlow(cats, sums).expensesByCategory, hasLength(3));
      final rolled = calc.cashFlow(cats, sums, rollUpToParent: true);
      expect(rolled.expensesByCategory, {
        'food': CurrencyTotals.of([php(600)]),
      });
      expect(rolled.expenses, CurrencyTotals.of([php(600)]));
    });

    test('postings to an unknown category fail loudly', () {
      expect(
        () => calc.cashFlow(const [], {
          'x': CurrencyTotals.of([php(1)]),
        }),
        throwsStateError,
      );
    });

    test('multi-currency category stays per currency', () {
      final flow = calc.cashFlow(categoryInfos, {
        'food': CurrencyTotals.of([php(100), usd(5)]),
      });
      expect(flow.expenses.of(Currencies.php), php(100));
      expect(flow.expenses.of(Currencies.usd), usd(5));
    });
  });

  group('CurrencyTotals and conversion', () {
    test('arithmetic drops zero parts', () {
      final a = CurrencyTotals.of([php(100), usd(5)]);
      final b = CurrencyTotals.of([php(100)]);
      expect(a - b, CurrencyTotals.of([usd(5)]));
      expect((a - a).isZero, isTrue);
      expect(CurrencyTotals.of([php(0)]).isZero, isTrue);
      expect(a.of(Currencies.jpy), Money.zero(Currencies.jpy));
      expect(a, CurrencyTotals.of([usd(5), php(100)]));
      expect(a.hashCode, CurrencyTotals.of([usd(5), php(100)]).hashCode);
      expect(CurrencyTotals.zero.toString(), '0');
    });

    test('mismatched part key is rejected', () {
      expect(
        () => CurrencyTotals({Currencies.php: usd(1)}),
        throwsArgumentError,
      );
    });

    test('missing rate: no total, never 1:1', () {
      final t = CurrencyTotals.of([php(100000), usd(1000)]);
      final c = t.convert(Currencies.php, const NoRates());
      expect(c.total, isNull);
      expect(c.isComplete, isFalse);
      expect(c.missingRates, {Currencies.usd});
      expect(c.parts[Currencies.usd], usd(1000));
      // What could be counted, shown next to what could not.
      expect(c.known, php(100000));
      expect(c.unconverted, [usd(1000)]);
    });

    test('some rates: the known part converted, the rest listed', () {
      final rates = MapRates([
        ExchangeRate.parse(Currencies.usd, Currencies.php, '58'),
      ]);
      final t = CurrencyTotals.of([
        php(100000),
        usd(1000),
        Money(500, Currencies.jpy),
        Money(-200, Currencies.eur),
      ]);
      final c = t.convert(Currencies.php, rates);
      expect(c.total, isNull);
      expect(c.known, php(100000 + 58000));
      // By currency code.
      expect(c.unconverted, [
        Money(-200, Currencies.eur),
        Money(500, Currencies.jpy),
      ]);
    });

    test('with rates: each part converted and rounded, then summed', () {
      final rates = MapRates([
        ExchangeRate.parse(Currencies.usd, Currencies.php, '58.125'),
      ]);
      final t = CurrencyTotals.of([php(100000), usd(1001)]);
      // $10.01 × 58.125 = ₱581.83125 → ₱581.83
      final c = t.convert(Currencies.php, rates);
      expect(c.total, php(100000 + 58183));
      expect(c.missingRates, isEmpty);
      expect(c.known, c.total);
      expect(c.unconverted, isEmpty);
      expect(CurrencyTotals.zero.convert(Currencies.php, rates).total, php(0));
    });
  });

  group('DatePeriod', () {
    test('months, years, leap February, containment', () {
      expect(DatePeriod.month(2024, 2).end, CalendarDate(2024, 2, 29));
      expect(DatePeriod.month(2026, 2).end, CalendarDate(2026, 2, 28));
      expect(
        DatePeriod.year(2026).contains(CalendarDate(2026, 12, 31)),
        isTrue,
      );
      expect(nov.contains(CalendarDate(2026, 12, 1)), isFalse);
      expect(nov.contains(CalendarDate(2026, 10, 31)), isFalse);
      expect(nov, DatePeriod.month(2026, 11));
      expect(nov.hashCode, DatePeriod.month(2026, 11).hashCode);
      expect(nov.toString(), '2026-11-01..2026-11-30');
      expect(
        () => DatePeriod(CalendarDate(2026, 2, 1), CalendarDate(2026, 1, 1)),
        throwsArgumentError,
      );
    });
  });
}
