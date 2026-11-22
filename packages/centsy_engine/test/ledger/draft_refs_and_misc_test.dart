import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  // The service loads exactly these references before building, so a
  // missing id here would surface as a spurious "missing reference".
  group('drafts declare every reference they need', () {
    final cases =
        <(TransactionDraft, Set<String>, Set<String>, Set<SystemCategoryKey>)>[
          (
            ExpenseDraft(
              accountId: 'cash',
              lines: [
                CategoryLine('food', php(1)),
                CategoryLine('shopping', php(1)),
              ],
              occurredOn: day,
            ),
            {'cash'},
            {'food', 'shopping'},
            {},
          ),
          (
            IncomeDraft(
              accountId: 'bpi',
              lines: [CategoryLine('salary', php(1))],
              occurredOn: day,
            ),
            {'bpi'},
            {'salary'},
            {},
          ),
          (
            RefundDraft(
              accountId: 'card',
              lines: [CategoryLine('shopping', php(1))],
              occurredOn: day,
            ),
            {'card'},
            {'shopping'},
            {},
          ),
          (
            TransferDraft(
              fromAccountId: 'bpi',
              toAccountId: 'card',
              amount: php(1),
              occurredOn: day,
            ),
            {'bpi', 'card'},
            {},
            {},
          ),
          (
            OpeningBalanceDraft(
              accountId: 'bpi',
              balance: php(1),
              occurredOn: day,
            ),
            {'bpi'},
            {},
            {SystemCategoryKey.openingBalance},
          ),
          (
            AdjustmentDraft(accountId: 'cash', delta: php(1), occurredOn: day),
            {'cash'},
            {},
            {SystemCategoryKey.adjustment},
          ),
          (
            DebtRepaymentDraft(
              fromAccountId: 'bpi',
              debtAccountId: 'loan',
              principal: php(1),
              interest: php(1),
              interestCategoryId: 'interest',
              occurredOn: day,
            ),
            {'bpi', 'loan'},
            {'interest'},
            {},
          ),
          (
            DebtRepaymentDraft(
              fromAccountId: 'bpi',
              debtAccountId: 'loan',
              principal: php(1),
              occurredOn: day,
            ),
            {'bpi', 'loan'},
            {},
            {},
          ),
          (
            DebtCollectionDraft(
              debtAccountId: 'juan',
              toAccountId: 'cash',
              principal: php(1),
              interest: php(1),
              interestCategoryId: 'rewards',
              occurredOn: day,
            ),
            {'juan', 'cash'},
            {'rewards'},
            {},
          ),
          (
            FxTransferDraft(
              fromAccountId: 'usd',
              fromAmount: usd(1),
              toAccountId: 'bpi',
              toAmount: php(1),
              occurredOn: day,
            ),
            {'usd', 'bpi'},
            {},
            {SystemCategoryKey.fxClearing},
          ),
        ];

    for (final (draft, accountIds, categoryIds, system) in cases) {
      test('${draft.runtimeType}', () {
        expect(draft.accountIds, accountIds);
        expect(draft.categoryIds, categoryIds);
        expect(draft.systemCategories, system);

        // Building with *only* the declared references must succeed.
        final minimal = MapLedgerRefs(
          accounts: accounts.where((a) => accountIds.contains(a.id)),
          categories: categories.where(
            (c) =>
                categoryIds.contains(c.id) ||
                (c.systemKey != null && system.contains(c.systemKey)),
          ),
        );
        final e = build(draft, using: minimal);
        expect(e.accountIds, accountIds);
      });
    }
  });

  group('value semantics and diagnostics', () {
    test('Posting equality and toString', () {
      expect(Posting.account('a', php(1)), Posting.account('a', php(1)));
      expect(
        Posting.account('a', php(1)).hashCode,
        Posting.account('a', php(1)).hashCode,
      );
      expect(
        Posting.account('a', php(1)) == Posting.category('a', php(1)),
        isFalse,
      );
      expect(Posting.account('a', php(1)).toString(), contains('acct a'));
      expect(Posting.category('c', php(1)).toString(), contains('cat c'));
    });

    test('LedgerValidationException never needs amounts to explain itself', () {
      expect(
        const LedgerValidationException(LedgerViolation.unbalanced).toString(),
        'LedgerValidationException(unbalanced)',
      );
      expect(
        const LedgerValidationException(
          LedgerViolation.missingReference,
          'account x',
        ).toString(),
        'LedgerValidationException(missingReference): account x',
      );
    });

    test('money exceptions and parsing helpers', () {
      expect(const MoneyOverflowException('add').toString(), contains('add'));
      expect(
        const CurrencyMismatchException(
          Currencies.php,
          Currencies.usd,
        ).toString(),
        contains('PHP and USD'),
      );
      expect(
        const MoneyFormatException('x', MoneyFormatError.invalid).toString(),
        contains('invalid'),
      );
      expect(Money.tryParse('1,234.50', Currencies.php), php(123450));
      expect(
        Money.tryParse(
          '1.234,50',
          Currencies.php,
          decimalSeparator: ',',
          groupSeparator: '.',
        ),
        php(123450),
      );
      expect(php(15075).toString(), '150.75 PHP');
      expect(Currencies.php.toString(), 'PHP');
      expect(Currencies.php.hashCode, Currencies.byCode('PHP').hashCode);
      expect(
        ExchangeRate.parse(Currencies.usd, Currencies.php, '58.1').toString(),
        '1 USD = 58.1 PHP',
      );
    });

    test('dates, times and clocks', () {
      expect(CalendarDate(2026, 1, 2).toString(), '2026-01-02');
      expect(
        CalendarDate(2026, 1, 2).hashCode,
        CalendarDate(2026, 1, 2).hashCode,
      );
      expect(() => CalendarDate(0, 1, 1), throwsArgumentError);
      expect(() => CalendarDate(2026, 13, 1), throwsArgumentError);
      expect(ClockTime(9, 5).toString(), '09:05');
      expect(ClockTime(9, 5).hashCode, ClockTime(9, 5).hashCode);
      expect(() => ClockTime(24, 0), throwsArgumentError);
      expect(() => ClockTime(0, 60), throwsArgumentError);
      final now = const SystemClock().nowMillis();
      expect(now, closeTo(DateTime.now().millisecondsSinceEpoch, 5000));
    });

    test('JournalEntry ids expose referenced records', () {
      final e = build(
        ExpenseDraft(
          accountId: 'cash',
          lines: [CategoryLine('food', php(1))],
          occurredOn: day,
        ),
      );
      expect(e.accountIds, {'cash'});
      expect(e.categoryIds, {'food'});
    });
  });
}
