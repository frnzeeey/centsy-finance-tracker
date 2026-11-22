import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  // One case per row of docs/FINANCIAL_ENGINE.md §3 (amounts in centavos).
  final rows = <(String, TransactionDraft, TransactionType, List<Posting>)>[
    (
      'Spend ₱500 on food from GCash',
      ExpenseDraft(
        accountId: 'gcash',
        lines: [CategoryLine('food', php(50000))],
        occurredOn: day,
      ),
      TransactionType.expense,
      [a('gcash', php(-50000)), c('food', php(50000))],
    ),
    (
      'Salary ₱30,000 into BPI',
      IncomeDraft(
        accountId: 'bpi',
        lines: [CategoryLine('salary', php(3000000))],
        occurredOn: day,
      ),
      TransactionType.income,
      [a('bpi', php(3000000)), c('salary', php(-3000000))],
    ),
    (
      'Move ₱1,000 BPI → GCash',
      TransferDraft(
        fromAccountId: 'bpi',
        toAccountId: 'gcash',
        amount: php(100000),
        occurredOn: day,
      ),
      TransactionType.transfer,
      [a('bpi', php(-100000)), a('gcash', php(100000))],
    ),
    (
      'Card purchase ₱2,000',
      ExpenseDraft(
        accountId: 'card',
        lines: [CategoryLine('shopping', php(200000))],
        occurredOn: day,
      ),
      TransactionType.expense,
      [a('card', php(-200000)), c('shopping', php(200000))],
    ),
    (
      'Pay card ₱2,000 from BPI',
      TransferDraft(
        fromAccountId: 'bpi',
        toAccountId: 'card',
        amount: php(200000),
        occurredOn: day,
      ),
      TransactionType.cardPayment,
      [a('bpi', php(-200000)), a('card', php(200000))],
    ),
    (
      'Refund ₱300 to card',
      RefundDraft(
        accountId: 'card',
        lines: [CategoryLine('shopping', php(30000))],
        refundOfId: 'tx-original',
        occurredOn: day,
      ),
      TransactionType.refund,
      [a('card', php(30000)), c('shopping', php(-30000))],
    ),
    (
      'Opening balance BPI ₱10,000',
      OpeningBalanceDraft(
        accountId: 'bpi',
        balance: php(1000000),
        occurredOn: day,
      ),
      TransactionType.openingBalance,
      [a('bpi', php(1000000)), c('opening', php(-1000000))],
    ),
    (
      'Opening card debt ₱4,000 (display: owed)',
      OpeningBalanceDraft(
        accountId: 'card',
        balance: php(400000),
        occurredOn: day,
      ),
      TransactionType.openingBalance,
      [a('card', php(-400000)), c('opening', php(400000))],
    ),
    (
      'Opening overdraft −₱500 on BPI',
      OpeningBalanceDraft(
        accountId: 'bpi',
        balance: php(-50000),
        occurredOn: day,
      ),
      TransactionType.openingBalance,
      [a('bpi', php(-50000)), c('opening', php(50000))],
    ),
    (
      'Balance correction +₱25',
      AdjustmentDraft(accountId: 'cash', delta: php(2500), occurredOn: day),
      TransactionType.adjustment,
      [a('cash', php(2500)), c('adjust', php(-2500))],
    ),
    (
      'Card owed corrected +₱100 (more owed)',
      AdjustmentDraft(accountId: 'card', delta: php(10000), occurredOn: day),
      TransactionType.adjustment,
      [a('card', php(-10000)), c('adjust', php(10000))],
    ),
    (
      'Grocery split ₱1,200',
      ExpenseDraft(
        accountId: 'cash',
        lines: [
          CategoryLine('groceries', php(100000)),
          CategoryLine('household', php(20000)),
        ],
        occurredOn: day,
      ),
      TransactionType.expense,
      [
        a('cash', php(-120000)),
        c('groceries', php(100000)),
        c('household', php(20000)),
      ],
    ),
    (
      'Lend ₱5,000 to Juan',
      TransferDraft(
        fromAccountId: 'cash',
        toAccountId: 'juan',
        amount: php(500000),
        occurredOn: day,
      ),
      TransactionType.debtLend,
      [a('cash', php(-500000)), a('juan', php(500000))],
    ),
    (
      'Juan repays ₱2,000',
      TransferDraft(
        fromAccountId: 'juan',
        toAccountId: 'cash',
        amount: php(200000),
        occurredOn: day,
      ),
      TransactionType.debtCollect,
      [a('juan', php(-200000)), a('cash', php(200000))],
    ),
    (
      'Borrow ₱20,000',
      TransferDraft(
        fromAccountId: 'loan',
        toAccountId: 'bpi',
        amount: php(2000000),
        occurredOn: day,
      ),
      TransactionType.debtBorrow,
      [a('loan', php(-2000000)), a('bpi', php(2000000))],
    ),
    (
      'Loan payment ₱2,500 (₱500 interest)',
      DebtRepaymentDraft(
        fromAccountId: 'bpi',
        debtAccountId: 'loan',
        principal: php(200000),
        interestCategoryId: 'interest',
        interest: php(50000),
        occurredOn: day,
      ),
      TransactionType.debtRepay,
      [
        a('bpi', php(-250000)),
        a('loan', php(200000)),
        c('interest', php(50000)),
      ],
    ),
    (
      'Loan payment without interest',
      DebtRepaymentDraft(
        fromAccountId: 'bpi',
        debtAccountId: 'loan',
        principal: php(200000),
        occurredOn: day,
      ),
      TransactionType.debtRepay,
      [a('bpi', php(-200000)), a('loan', php(200000))],
    ),
    (
      'Juan repays ₱2,000 with ₱100 interest',
      DebtCollectionDraft(
        debtAccountId: 'juan',
        toAccountId: 'cash',
        principal: php(200000),
        interestCategoryId: 'rewards',
        interest: php(10000),
        occurredOn: day,
      ),
      TransactionType.debtCollect,
      [
        a('juan', php(-200000)),
        a('cash', php(210000)),
        c('rewards', php(-10000)),
      ],
    ),
    (
      'Juan repays ₱2,000 (collection, no interest)',
      DebtCollectionDraft(
        debtAccountId: 'juan',
        toAccountId: 'cash',
        principal: php(200000),
        occurredOn: day,
      ),
      TransactionType.debtCollect,
      [a('juan', php(-200000)), a('cash', php(200000))],
    ),
    (
      'Card annual fee',
      ExpenseDraft(
        accountId: 'card',
        lines: [CategoryLine('fees', php(150000))],
        occurredOn: day,
      ),
      TransactionType.expense,
      [a('card', php(-150000)), c('fees', php(150000))],
    ),
    (
      'Card cashback',
      IncomeDraft(
        accountId: 'card',
        lines: [CategoryLine('rewards', php(5000))],
        occurredOn: day,
      ),
      TransactionType.income,
      [a('card', php(5000)), c('rewards', php(-5000))],
    ),
    (
      r'Convert $100 → ₱5,800',
      FxTransferDraft(
        fromAccountId: 'usd',
        fromAmount: usd(10000),
        toAccountId: 'bpi',
        toAmount: php(580000),
        occurredOn: day,
      ),
      TransactionType.fx,
      [
        a('usd', usd(-10000)),
        c('fx', usd(10000)),
        c('fx', php(-580000)),
        a('bpi', php(580000)),
      ],
    ),
    (
      'Card-to-card balance transfer stays a plain transfer',
      TransferDraft(
        fromAccountId: 'card2',
        toAccountId: 'card',
        amount: php(1000),
        occurredOn: day,
      ),
      TransactionType.transfer,
      [a('card2', php(-1000)), a('card', php(1000))],
    ),
  ];

  group('FINANCIAL_ENGINE §3 posting table', () {
    for (final (name, draft, type, postings) in rows) {
      test(name, () {
        final e = build(draft);
        expect(e.type, type);
        expect(e.postings, postings);
      });
    }
  });

  test('credit card: purchase + repayment = exactly one expense', () {
    final purchase = build(rows[3].$2);
    final payment = build(rows[4].$2);
    final expenseCategoryTotal = [purchase, payment]
        .expand((e) => e.postings)
        .where((p) => p.categoryId != null)
        .fold(php(0), (s, p) => s + p.amount);
    expect(expenseCategoryTotal, php(200000));
    final cardBalance = [purchase, payment]
        .expand((e) => e.postings)
        .where((p) => p.accountId == 'card')
        .fold(php(0), (s, p) => s + p.amount);
    expect(cardBalance, php(0), reason: 'paid off');
  });

  test('draft metadata is carried through, texts trimmed', () {
    final e = build(
      ExpenseDraft(
        accountId: 'cash',
        lines: [CategoryLine('food', php(100), memo: ' rice ')],
        occurredOn: day,
        occurredTime: ClockTime(8, 30),
        payee: '  Jollibee ',
        memo: '   ',
      ),
    );
    expect(e.occurredOn, day);
    expect(e.occurredTime, ClockTime(8, 30));
    expect(e.payee, 'Jollibee');
    expect(e.memo, isNull);
    expect(e.status, TransactionStatus.posted);
    expect(e.accountIds, {'cash'});
    expect(e.categoryIds, {'food'});
    expect(e.postings[1].memo, ' rice ');
  });

  group('validation', () {
    final cases = <(String, TransactionDraft, LedgerViolation)>[
      (
        'no lines',
        ExpenseDraft(accountId: 'cash', lines: const [], occurredOn: day),
        LedgerViolation.noLines,
      ),
      (
        'zero line',
        ExpenseDraft(
          accountId: 'cash',
          lines: [CategoryLine('food', php(0))],
          occurredOn: day,
        ),
        LedgerViolation.zeroAmount,
      ),
      (
        'negative line',
        ExpenseDraft(
          accountId: 'cash',
          lines: [CategoryLine('food', php(-1))],
          occurredOn: day,
        ),
        LedgerViolation.negativeAmount,
      ),
      (
        'duplicate category in split',
        ExpenseDraft(
          accountId: 'cash',
          lines: [CategoryLine('food', php(1)), CategoryLine('food', php(2))],
          occurredOn: day,
        ),
        LedgerViolation.duplicateCategory,
      ),
      (
        'income category on expense',
        ExpenseDraft(
          accountId: 'cash',
          lines: [CategoryLine('salary', php(1))],
          occurredOn: day,
        ),
        LedgerViolation.wrongCategoryKind,
      ),
      (
        'expense category on income',
        IncomeDraft(
          accountId: 'cash',
          lines: [CategoryLine('food', php(1))],
          occurredOn: day,
        ),
        LedgerViolation.wrongCategoryKind,
      ),
      (
        'income category on refund',
        RefundDraft(
          accountId: 'cash',
          lines: [CategoryLine('salary', php(1))],
          occurredOn: day,
        ),
        LedgerViolation.wrongCategoryKind,
      ),
      (
        'system category chosen by user',
        ExpenseDraft(
          accountId: 'cash',
          lines: [CategoryLine('opening', php(1))],
          occurredOn: day,
        ),
        LedgerViolation.systemCategoryNotAllowed,
      ),
      (
        'USD amount on PHP account',
        ExpenseDraft(
          accountId: 'cash',
          lines: [CategoryLine('food', usd(1))],
          occurredOn: day,
        ),
        LedgerViolation.currencyMismatch,
      ),
      (
        'unknown account',
        ExpenseDraft(
          accountId: 'nope',
          lines: [CategoryLine('food', php(1))],
          occurredOn: day,
        ),
        LedgerViolation.missingReference,
      ),
      (
        'unknown category',
        ExpenseDraft(
          accountId: 'cash',
          lines: [CategoryLine('nope', php(1))],
          occurredOn: day,
        ),
        LedgerViolation.missingReference,
      ),
      (
        'account from other profile',
        ExpenseDraft(
          accountId: 'foreign',
          lines: [CategoryLine('food', php(1))],
          occurredOn: day,
        ),
        LedgerViolation.profileMismatch,
      ),
      (
        'category from other profile',
        ExpenseDraft(
          accountId: 'cash',
          lines: [CategoryLine('foreignFood', php(1))],
          occurredOn: day,
        ),
        LedgerViolation.profileMismatch,
      ),
      (
        'transfer to self',
        TransferDraft(
          fromAccountId: 'cash',
          toAccountId: 'cash',
          amount: php(1),
          occurredOn: day,
        ),
        LedgerViolation.sameAccount,
      ),
      (
        'transfer across currencies',
        TransferDraft(
          fromAccountId: 'usd',
          toAccountId: 'bpi',
          amount: usd(1),
          occurredOn: day,
        ),
        LedgerViolation.wrongCurrencyPairing,
      ),
      (
        'transfer zero',
        TransferDraft(
          fromAccountId: 'cash',
          toAccountId: 'bpi',
          amount: php(0),
          occurredOn: day,
        ),
        LedgerViolation.zeroAmount,
      ),
      (
        'transfer negative',
        TransferDraft(
          fromAccountId: 'cash',
          toAccountId: 'bpi',
          amount: php(-5),
          occurredOn: day,
        ),
        LedgerViolation.negativeAmount,
      ),
      (
        'transfer wrong currency amount',
        TransferDraft(
          fromAccountId: 'cash',
          toAccountId: 'bpi',
          amount: usd(5),
          occurredOn: day,
        ),
        LedgerViolation.currencyMismatch,
      ),
      (
        'opening balance zero',
        OpeningBalanceDraft(
          accountId: 'cash',
          balance: php(0),
          occurredOn: day,
        ),
        LedgerViolation.zeroAmount,
      ),
      (
        'adjustment zero',
        AdjustmentDraft(accountId: 'cash', delta: php(0), occurredOn: day),
        LedgerViolation.zeroAmount,
      ),
      (
        'adjustment wrong currency',
        AdjustmentDraft(accountId: 'cash', delta: usd(1), occurredOn: day),
        LedgerViolation.currencyMismatch,
      ),
      (
        'repay to an asset',
        DebtRepaymentDraft(
          fromAccountId: 'bpi',
          debtAccountId: 'cash',
          principal: php(1),
          occurredOn: day,
        ),
        LedgerViolation.accountClassNotAllowed,
      ),
      (
        'repay interest without category',
        DebtRepaymentDraft(
          fromAccountId: 'bpi',
          debtAccountId: 'loan',
          principal: php(1),
          interest: php(1),
          occurredOn: day,
        ),
        LedgerViolation.missingReference,
      ),
      (
        'repay interest with income category',
        DebtRepaymentDraft(
          fromAccountId: 'bpi',
          debtAccountId: 'loan',
          principal: php(1),
          interest: php(1),
          interestCategoryId: 'salary',
          occurredOn: day,
        ),
        LedgerViolation.wrongCategoryKind,
      ),
      (
        'repay across currencies',
        DebtRepaymentDraft(
          fromAccountId: 'usd',
          debtAccountId: 'loan',
          principal: usd(1),
          occurredOn: day,
        ),
        LedgerViolation.wrongCurrencyPairing,
      ),
      (
        'collect from a non-receivable',
        DebtCollectionDraft(
          debtAccountId: 'loan',
          toAccountId: 'cash',
          principal: php(1),
          occurredOn: day,
        ),
        LedgerViolation.accountClassNotAllowed,
      ),
      (
        'collect into the receivable itself',
        DebtCollectionDraft(
          debtAccountId: 'juan',
          toAccountId: 'juan',
          principal: php(1),
          occurredOn: day,
        ),
        LedgerViolation.sameAccount,
      ),
      (
        'collect interest without category',
        DebtCollectionDraft(
          debtAccountId: 'juan',
          toAccountId: 'cash',
          principal: php(1),
          interest: php(1),
          occurredOn: day,
        ),
        LedgerViolation.missingReference,
      ),
      (
        'collect interest category without amount',
        DebtCollectionDraft(
          debtAccountId: 'juan',
          toAccountId: 'cash',
          principal: php(1),
          interestCategoryId: 'rewards',
          occurredOn: day,
        ),
        LedgerViolation.missingReference,
      ),
      (
        'collect interest with expense category',
        DebtCollectionDraft(
          debtAccountId: 'juan',
          toAccountId: 'cash',
          principal: php(1),
          interest: php(1),
          interestCategoryId: 'interest',
          occurredOn: day,
        ),
        LedgerViolation.wrongCategoryKind,
      ),
      (
        'collect zero interest',
        DebtCollectionDraft(
          debtAccountId: 'juan',
          toAccountId: 'cash',
          principal: php(1),
          interest: php(0),
          interestCategoryId: 'rewards',
          occurredOn: day,
        ),
        LedgerViolation.zeroAmount,
      ),
      (
        'collect zero principal',
        DebtCollectionDraft(
          debtAccountId: 'juan',
          toAccountId: 'cash',
          principal: php(0),
          occurredOn: day,
        ),
        LedgerViolation.zeroAmount,
      ),
      (
        'collect across currencies',
        DebtCollectionDraft(
          debtAccountId: 'juan',
          toAccountId: 'usd',
          principal: php(1),
          occurredOn: day,
        ),
        LedgerViolation.wrongCurrencyPairing,
      ),
      (
        'collect principal in another currency',
        DebtCollectionDraft(
          debtAccountId: 'juan',
          toAccountId: 'cash',
          principal: usd(1),
          occurredOn: day,
        ),
        LedgerViolation.currencyMismatch,
      ),
      (
        'fx same currency',
        FxTransferDraft(
          fromAccountId: 'cash',
          fromAmount: php(1),
          toAccountId: 'bpi',
          toAmount: php(1),
          occurredOn: day,
        ),
        LedgerViolation.wrongCurrencyPairing,
      ),
      (
        'fx amount in wrong currency',
        FxTransferDraft(
          fromAccountId: 'usd',
          fromAmount: php(1),
          toAccountId: 'bpi',
          toAmount: php(1),
          occurredOn: day,
        ),
        LedgerViolation.currencyMismatch,
      ),
      (
        'payee too long',
        ExpenseDraft(
          accountId: 'cash',
          lines: [CategoryLine('food', php(1))],
          payee: 'x' * 201,
          occurredOn: day,
        ),
        LedgerViolation.textTooLong,
      ),
      (
        'memo too long',
        ExpenseDraft(
          accountId: 'cash',
          lines: [CategoryLine('food', php(1))],
          memo: 'x' * 1001,
          occurredOn: day,
        ),
        LedgerViolation.textTooLong,
      ),
      (
        'line memo too long',
        ExpenseDraft(
          accountId: 'cash',
          lines: [CategoryLine('food', php(1), memo: 'x' * 501)],
          occurredOn: day,
        ),
        LedgerViolation.textTooLong,
      ),
    ];
    for (final (name, draft, violation) in cases) {
      test(name, () {
        expect(
          () => build(draft),
          throwsA(
            isA<LedgerValidationException>().having(
              (e) => e.violation,
              'violation',
              violation,
            ),
          ),
        );
      });
    }

    test('missing system categories are reported, not guessed', () {
      final noSystem = MapLedgerRefs(
        accounts: accounts,
        categories: categories.where((c) => !c.isSystem),
      );
      for (final d in <TransactionDraft>[
        OpeningBalanceDraft(
          accountId: 'cash',
          balance: php(1),
          occurredOn: day,
        ),
        AdjustmentDraft(accountId: 'cash', delta: php(1), occurredOn: day),
        FxTransferDraft(
          fromAccountId: 'usd',
          fromAmount: usd(1),
          toAccountId: 'bpi',
          toAmount: php(1),
          occurredOn: day,
        ),
      ]) {
        expect(
          () => build(d, using: noSystem),
          throwsA(
            isA<LedgerValidationException>().having(
              (e) => e.violation,
              'v',
              LedgerViolation.missingReference,
            ),
          ),
        );
      }
    });

    test('overflowing split total throws instead of wrapping', () {
      const max = 9223372036854775807;
      expect(
        () => build(
          ExpenseDraft(
            accountId: 'cash',
            lines: [
              CategoryLine('food', php(max)),
              CategoryLine('shopping', php(1)),
            ],
            occurredOn: day,
          ),
        ),
        throwsA(isA<MoneyOverflowException>()),
      );
    });
  });

  group('JournalEntry invariants (direct construction)', () {
    JournalEntry entry(
      List<Posting> postings, {
      String? refundOfId,
      TransactionType type = TransactionType.expense,
    }) => JournalEntry(
      type: type,
      occurredOn: day,
      postings: postings,
      refundOfId: refundOfId,
    );

    LedgerViolation violationOf(void Function() f) {
      try {
        f();
      } on LedgerValidationException catch (e) {
        return e.violation;
      }
      fail('expected LedgerValidationException');
    }

    test('unbalanced is unrepresentable', () {
      expect(
        violationOf(() => entry([a('x', php(-100)), c('y', php(99))])),
        LedgerViolation.unbalanced,
      );
    });

    test('balanced per currency, not across currencies', () {
      expect(
        violationOf(() => entry([a('x', usd(-100)), c('y', php(100))])),
        LedgerViolation.unbalanced,
      );
      entry([
        a('x', usd(-100)),
        c('fx', usd(100)),
        c('fx', php(-5800)),
        a('z', php(5800)),
      ]);
    });

    test('at least two postings, none zero', () {
      expect(
        violationOf(() => entry([a('x', php(0))])),
        LedgerViolation.tooFewPostings,
      );
      expect(
        violationOf(() => entry([a('x', php(0)), c('y', php(0))])),
        LedgerViolation.zeroAmount,
      );
    });

    test('refund link only on refunds', () {
      expect(
        violationOf(
          () => entry([a('x', php(1)), c('y', php(-1))], refundOfId: 't'),
        ),
        LedgerViolation.invalidRefundTarget,
      );
    });

    test('postings list is immutable', () {
      final e = entry([a('x', php(-1)), c('y', php(1))]);
      expect(() => e.postings.add(a('z', php(1))), throwsUnsupportedError);
    });
  });

  group('AccountRef display/ledger conversion', () {
    test('assets are identity, liabilities negate', () {
      final cash = accounts.first;
      final card = accounts.firstWhere((x) => x.id == 'card');
      expect(cash.toLedger(php(500)), php(500));
      expect(card.toLedger(php(500)), php(-500));
      expect(card.toDisplay(card.toLedger(php(123))), php(123));
    });
  });
}
