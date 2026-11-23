import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/accounts/data/account_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

Matcher violates(LedgerViolation v) => throwsA(
  isA<LedgerValidationException>().having((e) => e.violation, 'violation', v),
);

void main() {
  late LedgerHarness h;
  late String p;

  setUp(() async {
    h = await LedgerHarness.create();
    p = h.profile;
  });
  tearDown(() => h.close());

  ExpenseDraft expense(
    String account,
    Map<String, int> lines, {
    CalendarDate? on,
  }) => ExpenseDraft(
    accountId: h.acct[account]!,
    lines: [
      for (final e in lines.entries) CategoryLine(h.cat[e.key]!, php(e.value)),
    ],
    occurredOn: on ?? day,
  );

  group('profile and accounts', () {
    test('a new profile has exactly the three system categories', () async {
      expect(
        await h.count(
          'categories',
          "system_key IS NOT NULL AND profile_id = '$p'",
        ),
        3,
      );
      await h.profiles.ensureSystemCategories(p);
      expect(
        await h.count(
          'categories',
          "system_key IS NOT NULL AND profile_id = '$p'",
        ),
        3,
      );
    });

    test(
      'account creation validates card-only fields and sets defaults',
      () async {
        expect(
          () => h.accountsRepo.create(
            profileId: p,
            name: 'x',
            kind: AccountKind.cash,
            currency: Currencies.php,
            dueDay: 5,
          ),
          throwsA(
            isA<AccountValidationException>().having(
              (e) => e.violation,
              'violation',
              AccountViolation.invalidCardDetails,
            ),
          ),
        );
        expect(
          () => h.accountsRepo.create(
            profileId: p,
            name: '  ',
            kind: AccountKind.cash,
            currency: Currencies.php,
          ),
          throwsA(
            isA<AccountValidationException>().having(
              (e) => e.violation,
              'violation',
              AccountViolation.invalidName,
            ),
          ),
        );
        final rows = await h.db.select(h.db.accountTable).get();
        final cash = rows.singleWhere((r) => r.id == h.acct['cash']);
        final card = rows.singleWhere((r) => r.id == h.acct['card']);
        expect(cash.isSpendable, isTrue);
        expect(card.isSpendable, isFalse);
        expect(card.accountClass, AccountClass.liability);
      },
    );
  });

  group('recording (persisted postings and balances)', () {
    test('expense and its stored row', () async {
      final id = await h.service.record(
        p,
        ExpenseDraft(
          accountId: h.acct['gcash']!,
          lines: [CategoryLine(h.cat['food']!, php(50000))],
          occurredOn: day,
          occurredTime: ClockTime(12, 30),
          payee: ' Jollibee ',
        ),
      );
      expect(await h.ledger('gcash'), -50000);
      expect(await h.categoryTotal('food'), 50000);
      final row = (await h.repo.findTransaction(p, id))!;
      expect(row.type, TransactionType.expense);
      expect(row.occurredOn, '2026-11-21');
      expect(row.occurredTime, '12:30');
      expect(row.payee, 'Jollibee');
      expect(row.version, 1);
      expect(row.createdAt, row.updatedAt);
      expect(await h.count('ledger_entries', "transaction_id = '$id'"), 2);
    });

    test('credit card: purchase, payment and refund', () async {
      await h.service.record(p, expense('card', {'shopping': 200000}));
      await h.service.record(
        p,
        TransferDraft(
          fromAccountId: h.acct['bpi']!,
          toAccountId: h.acct['card']!,
          amount: php(200000),
          occurredOn: day,
        ),
      );
      expect(await h.ledger('card'), 0);
      expect(await h.ledger('bpi'), -200000);
      expect(
        await h.categoryTotal('shopping'),
        200000,
        reason: 'one expense, not two',
      );

      final purchase = await h.service.record(
        p,
        expense('card', {'shopping': 100000}),
      );
      await h.service.record(
        p,
        RefundDraft(
          accountId: h.acct['card']!,
          lines: [CategoryLine(h.cat['shopping']!, php(30000))],
          refundOfId: purchase,
          occurredOn: day,
        ),
      );
      expect(await h.ledger('card'), -70000);
      expect(await h.categoryTotal('shopping'), 270000);
    });

    test('opening balances, adjustments, split, debt, fx', () async {
      await h.service.record(
        p,
        OpeningBalanceDraft(
          accountId: h.acct['bpi']!,
          balance: php(1000000),
          occurredOn: day,
        ),
      );
      await h.service.record(
        p,
        OpeningBalanceDraft(
          accountId: h.acct['card']!,
          balance: php(400000),
          occurredOn: day,
        ),
      );
      await h.service.record(
        p,
        expense('cash', {'groceries': 100000, 'household': 20000}),
      );
      await h.service.record(
        p,
        TransferDraft(
          fromAccountId: h.acct['loan']!,
          toAccountId: h.acct['bpi']!,
          amount: php(2000000),
          occurredOn: day,
        ),
      );
      await h.service.record(
        p,
        DebtRepaymentDraft(
          fromAccountId: h.acct['bpi']!,
          debtAccountId: h.acct['loan']!,
          principal: php(200000),
          interest: php(50000),
          interestCategoryId: h.cat['interest'],
          occurredOn: day,
        ),
      );
      await h.service.record(
        p,
        FxTransferDraft(
          fromAccountId: h.acct['usd']!,
          fromAmount: usd(10000),
          toAccountId: h.acct['bpi']!,
          toAmount: php(580000),
          occurredOn: day,
        ),
      );

      expect(await h.ledger('bpi'), 1000000 + 2000000 - 250000 + 580000);
      expect(await h.ledger('card'), -400000);
      expect(await h.ledger('cash'), -120000);
      expect(await h.ledger('loan'), -2000000 + 200000);
      expect(await h.ledger('usd'), -10000);
      expect(await h.categoryTotal('interest'), 50000);
      expect(await h.categoryTotal('groceries'), 100000);
      expect(await h.integrityProblems(), isEmpty);
    });

    test(
      'future-dated transactions are excluded from balance as of today',
      () async {
        await h.service.record(
          p,
          expense('cash', {'food': 100}, on: CalendarDate(2026, 12, 25)),
        );
        expect(await h.ledger('cash', asOf: day), 0);
        expect(await h.ledger('cash'), -100);
      },
    );
  });

  group('adjustBalanceTo', () {
    test('posts only the difference, in display terms', () async {
      await h.service.record(
        p,
        OpeningBalanceDraft(
          accountId: h.acct['cash']!,
          balance: php(100000),
          occurredOn: day,
        ),
      );
      final id = await h.service.adjustBalanceTo(
        p,
        h.acct['cash']!,
        php(125000),
        on: day,
      );
      expect(id, isNotNull);
      expect(await h.ledger('cash'), 125000);
      expect(
        await h.service.adjustBalanceTo(
          p,
          h.acct['cash']!,
          php(125000),
          on: day,
        ),
        isNull,
      );

      await h.service.record(
        p,
        OpeningBalanceDraft(
          accountId: h.acct['card']!,
          balance: php(40000),
          occurredOn: day,
        ),
      );
      await h.service.adjustBalanceTo(
        p,
        h.acct['card']!,
        php(50000),
        on: day,
      ); // owed
      expect(await h.ledger('card'), -50000);
    });

    test('wrong currency target rejected', () async {
      expect(
        () => h.service.adjustBalanceTo(p, h.acct['cash']!, usd(1), on: day),
        violates(LedgerViolation.currencyMismatch),
      );
    });
  });

  group('edit', () {
    test('replaces postings atomically and bumps version', () async {
      final id = await h.service.record(
        p,
        expense('cash', {'groceries': 100000, 'household': 20000}),
      );
      h.clock.advance(const Duration(minutes: 5));
      await h.service.edit(p, id, expense('gcash', {'food': 30000}));

      expect(await h.ledger('cash'), 0);
      expect(await h.ledger('gcash'), -30000);
      expect(await h.categoryTotal('groceries'), 0);
      expect(await h.count('ledger_entries', "transaction_id = '$id'"), 2);
      final row = (await h.repo.findTransaction(p, id))!;
      expect(row.version, 2);
      expect(row.updatedAt, greaterThan(row.createdAt));
    });

    test('type can change (expense → income)', () async {
      final id = await h.service.record(p, expense('cash', {'food': 100}));
      await h.service.edit(
        p,
        id,
        IncomeDraft(
          accountId: h.acct['cash']!,
          lines: [CategoryLine(h.cat['salary']!, php(500))],
          occurredOn: day,
        ),
      );
      expect(
        (await h.repo.findTransaction(p, id))!.type,
        TransactionType.income,
      );
      expect(await h.ledger('cash'), 500);
    });

    test('device clock going backwards does not break updated_at', () async {
      final id = await h.service.record(p, expense('cash', {'food': 100}));
      h.clock.advance(const Duration(days: -2));
      await h.service.edit(p, id, expense('cash', {'food': 200}));
      final row = (await h.repo.findTransaction(p, id))!;
      expect(row.updatedAt, greaterThanOrEqualTo(row.createdAt));
      expect(row.version, 2);
    });

    test('deleted or unknown transactions cannot be edited', () async {
      final id = await h.service.record(p, expense('cash', {'food': 100}));
      await h.service.delete(p, id);
      await expectLater(
        h.service.edit(p, id, expense('cash', {'food': 1})),
        violates(LedgerViolation.missingReference),
      );
      await expectLater(
        h.service.edit(p, h.ids.newId(), expense('cash', {'food': 1})),
        violates(LedgerViolation.missingReference),
      );
    });

    test('invalid edit leaves the original untouched', () async {
      final id = await h.service.record(p, expense('cash', {'food': 100}));
      await expectLater(
        h.service.edit(
          p,
          id,
          ExpenseDraft(
            accountId: h.acct['cash']!,
            lines: [CategoryLine(h.cat['salary']!, php(1))],
            occurredOn: day,
          ),
        ),
        violates(LedgerViolation.wrongCategoryKind),
      );
      expect(await h.ledger('cash'), -100);
      expect((await h.repo.findTransaction(p, id))!.version, 1);
    });

    test('reconciled transactions are locked for edit and delete', () async {
      final id = await h.service.record(p, expense('cash', {'food': 100}));
      final r = h.reconciliationService;
      final rec = await r.start(
        p,
        accountId: h.acct['cash']!,
        statementOn: day,
        statementBalance: php(-100),
        today: day,
      );
      final items = await r.items(p, rec);
      await r.setCleared(p, rec, [items.single.entryId], cleared: true);
      await r.complete(p, rec);
      await expectLater(
        h.repo.replace(
          p,
          id,
          const JournalBuilder().build(
            expense('cash', {'food': 1}),
            await h.repo.loadRefs(
              p,
              accountIds: {h.acct['cash']!},
              categoryIds: {h.cat['food']!},
            ),
            profileId: p,
          ),
        ),
        violates(LedgerViolation.reconciledLocked),
        reason: 'the repository refuses too',
      );
      await expectLater(
        h.service.edit(p, id, expense('cash', {'food': 1})),
        violates(LedgerViolation.reconciledLocked),
      );
      await expectLater(
        h.service.delete(p, id),
        violates(LedgerViolation.reconciledLocked),
      );
    });
  });

  group('delete / restore', () {
    test(
      'soft delete excludes from balances; restore brings it back',
      () async {
        final id = await h.service.record(p, expense('cash', {'food': 100}));
        await h.service.delete(p, id);
        expect(await h.ledger('cash'), 0);
        expect(
          await h.count('ledger_entries', "transaction_id = '$id'"),
          2,
          reason: 'soft',
        );
        await expectLater(
          h.service.delete(p, id),
          violates(LedgerViolation.missingReference),
          reason: 'already deleted',
        );
        await h.service.restore(p, id);
        await h.service.restore(p, id); // idempotent: no second bump
        expect(await h.ledger('cash'), -100);
        expect((await h.repo.findTransaction(p, id))!.version, 3);
      },
    );
  });

  group('refund targets', () {
    test('must be a live expense of the same profile', () async {
      final income = await h.service.record(
        p,
        IncomeDraft(
          accountId: h.acct['cash']!,
          lines: [CategoryLine(h.cat['salary']!, php(100))],
          occurredOn: day,
        ),
      );
      final deletedExpense = await h.service.record(
        p,
        expense('cash', {'food': 100}),
      );
      await h.service.delete(p, deletedExpense);

      for (final target in [income, deletedExpense, h.ids.newId()]) {
        await expectLater(
          h.service.record(
            p,
            RefundDraft(
              accountId: h.acct['cash']!,
              lines: [CategoryLine(h.cat['food']!, php(10))],
              refundOfId: target,
              occurredOn: day,
            ),
          ),
          violates(LedgerViolation.invalidRefundTarget),
        );
      }
    });

    test('a refund cannot refund itself', () async {
      final purchase = await h.service.record(
        p,
        expense('cash', {'food': 100}),
      );
      final refund = await h.service.record(
        p,
        RefundDraft(
          accountId: h.acct['cash']!,
          lines: [CategoryLine(h.cat['food']!, php(10))],
          refundOfId: purchase,
          occurredOn: day,
        ),
      );
      await expectLater(
        h.service.edit(
          p,
          refund,
          RefundDraft(
            accountId: h.acct['cash']!,
            lines: [CategoryLine(h.cat['food']!, php(10))],
            refundOfId: refund,
            occurredOn: day,
          ),
        ),
        violates(LedgerViolation.invalidRefundTarget),
      );
    });
  });

  group('nothing is written on failure', () {
    test('validation failures', () async {
      await h.db.customStatement(
        'UPDATE accounts SET deleted_at = ? WHERE id = ?',
        [h.clock.millis, h.acct['gcash']],
      );
      final other = await h.profiles.createProfile();
      final otherFood = await h.addCategory(
        other,
        'food',
        CategoryKind.expense,
      );

      await expectLater(
        h.service.record(p, expense('gcash', {'food': 1})),
        violates(LedgerViolation.missingReference),
      );
      await expectLater(
        h.service.record(
          p,
          ExpenseDraft(
            accountId: h.acct['cash']!,
            lines: [CategoryLine(otherFood, php(1))],
            occurredOn: day,
          ),
        ),
        violates(LedgerViolation.profileMismatch),
      );
      await expectLater(
        h.service.record(other, expense('cash', {'food': 1})),
        violates(LedgerViolation.profileMismatch),
      );
      expect(await h.count('transactions'), 0);
      expect(await h.count('ledger_entries'), 0);
    });

    test(
      'database failure mid-write rolls back the whole transaction',
      () async {
        // Balanced, but the second posting references a non-existent account:
        // the transaction row is inserted first, then the FK fails.
        final bad = JournalEntry(
          type: TransactionType.transfer,
          occurredOn: day,
          postings: [
            Posting.account(h.acct['cash']!, php(-100)),
            Posting.account(h.ids.newId(), php(100)),
          ],
        );
        await expectLater(h.repo.insert(p, bad), throwsA(anything));

        // Balanced, but a posting in USD on a PHP account (trigger).
        final wrongCurrency = JournalEntry(
          type: TransactionType.expense,
          occurredOn: day,
          postings: [
            Posting.account(h.acct['cash']!, usd(-100)),
            Posting.category(h.cat['food']!, usd(100)),
          ],
        );
        await expectLater(h.repo.insert(p, wrongCurrency), throwsA(anything));

        expect(await h.count('transactions'), 0);
        expect(await h.count('ledger_entries'), 0);
      },
    );

    test('failed edit rolls back deletion of old postings', () async {
      final id = await h.service.record(p, expense('cash', {'food': 100}));
      final bad = JournalEntry(
        type: TransactionType.transfer,
        occurredOn: day,
        postings: [
          Posting.account(h.acct['cash']!, php(-5)),
          Posting.account(h.ids.newId(), php(5)),
        ],
      );
      await expectLater(h.repo.replace(p, id, bad), throwsA(anything));
      expect(await h.ledger('cash'), -100);
      expect(await h.count('ledger_entries', "transaction_id = '$id'"), 2);
      expect((await h.repo.findTransaction(p, id))!.version, 1);
    });
  });
}
