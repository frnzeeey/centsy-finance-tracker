import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/debts/data/debt_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

/// Debts on the ledger (M4.1a, ADR-007, ADR-037): FINANCIAL_ENGINE §3
/// rows through the service, figures from postings, atomic writes.
void main() {
  late LedgerHarness h;
  setUp(() async => h = await LedgerHarness.create());
  tearDown(() => h.db.close());

  Matcher violation(DebtViolation v) => throwsA(
    isA<DebtValidationException>().having((e) => e.violation, 'violation', v),
  );

  Future<DebtState> debt(String id) async =>
      (await h.debts.find(h.profile, id))!;

  Future<String> lendToJuan({int amount = 500000, String? via = 'cash'}) =>
      h.debtService.create(
        profileId: h.profile,
        direction: DebtDirection.owedToMe,
        counterparty: '  Juan  ',
        amount: php(amount),
        occurredOn: day,
        viaAccountId: via == null ? null : h.acct[via],
        dueOn: CalendarDate(2026, 12, 15),
        notes: 'For the trip',
      );

  Future<String> borrowFromBank({int amount = 2000000}) => h.debtService.create(
    profileId: h.profile,
    direction: DebtDirection.iOwe,
    counterparty: 'BPI salary loan',
    amount: php(amount),
    occurredOn: day,
    viaAccountId: h.acct['bpi'],
    interestRateBps: 1250,
  );

  Future<CashFlow> month() =>
      h.summary.cashFlow(h.profile, DatePeriod.month(2026, 11));

  Future<Money> netWorth() async => (await h.summary.balanceSheet(
    h.profile,
    asOf: null,
  )).netWorth.of(Currencies.php);

  Future<TransactionType> typeOf(String transactionId) async =>
      (await h.repo.findTransaction(h.profile, transactionId))!.type;

  test('lend ₱5,000 to Juan: a receivable named after him, a transfer '
      'from cash, never income or spending', () async {
    final before = await netWorth();
    final id = await lendToJuan();
    final d = await debt(id);
    expect(d.direction, DebtDirection.owedToMe);
    expect(d.counterparty, 'Juan');
    expect(
      (d.principal, d.repaid, d.outstanding),
      (php(500000), php(0), php(500000)),
    );
    expect(d.dueOn, CalendarDate(2026, 12, 15));
    expect(d.notes, 'For the trip');
    expect(d.isArchived, isFalse);

    final account = await (h.db.select(
      h.db.accountTable,
    )..where((a) => a.id.equals(d.accountId))).getSingle();
    expect(account.name, 'Juan');
    expect(account.kind, AccountKind.receivable);
    expect(account.isSpendable, isFalse);
    expect(account.includeInNetWorth, isTrue);

    expect(await h.ledger('cash'), -500000);
    final tx = await h.db.select(h.db.transactionTable).getSingle();
    expect(tx.type, TransactionType.debtLend);
    expect(tx.payee, 'Juan');
    final flow = await month();
    expect(flow.income.isZero && flow.expenses.isZero, isTrue);
    expect(await netWorth(), before, reason: 'cash became a receivable');
    expect(await h.integrityProblems(), isEmpty);
  });

  test('borrow ₱20,000, pay ₱2,500 with ₱500 interest: the interest is an '
      'expense, the rest reduces the loan', () async {
    final id = await borrowFromBank();
    var d = await debt(id);
    expect(d.direction, DebtDirection.iOwe);
    expect(d.interestRateBps, 1250);
    expect(await h.ledger('bpi'), 2000000);

    final paymentId = await h.debtService.recordPayment(
      profileId: h.profile,
      debtId: id,
      principal: php(200000),
      interest: php(50000),
      interestCategoryId: h.cat['interest'],
      accountId: h.acct['bpi']!,
      occurredOn: day,
    );
    d = await debt(id);
    expect(
      (d.principal, d.repaid, d.interest, d.outstanding),
      (php(2000000), php(200000), php(50000), php(1800000)),
    );
    expect(d.progress(day).paidBasisPoints, 1000);
    expect(await h.ledger('bpi'), 2000000 - 250000);
    expect(await typeOf(paymentId), TransactionType.debtRepay);
    expect((await month()).expenses.of(Currencies.php), php(50000));
    expect(await h.categoryTotal('interest'), 50000);
    expect(await h.integrityProblems(), isEmpty);
  });

  test(
    'Juan repays ₱2,000 with ₱100 interest: the interest is income',
    () async {
      final id = await lendToJuan();
      final paymentId = await h.debtService.recordPayment(
        profileId: h.profile,
        debtId: id,
        principal: php(200000),
        interest: php(10000),
        interestCategoryId: h.cat['rewards'],
        accountId: h.acct['gcash']!,
        occurredOn: day,
        memo: 'First half',
      );
      final d = await debt(id);
      expect(
        (d.repaid, d.interest, d.outstanding),
        (php(200000), php(10000), php(300000)),
      );
      expect(await h.ledger('gcash'), 210000);
      expect(await typeOf(paymentId), TransactionType.debtCollect);
      expect((await month()).income.of(Currencies.php), php(10000));

      final p = (await h.debts.findPayment(h.profile, d.accountId, paymentId))!;
      expect(p.accountId, h.acct['gcash']);
      expect(
        (p.principal, p.interest, p.interestCategoryId),
        (php(200000), php(10000), h.cat['rewards']),
      );
      expect((p.occurredOn, p.memo), (day, 'First half'));
    },
  );

  test('a debt from before Centsy: an opening balance, not a transfer; '
      'net worth changes, income and spending do not', () async {
    final before = await netWorth();
    final id = await h.debtService.create(
      profileId: h.profile,
      direction: DebtDirection.iOwe,
      counterparty: 'Tita Mila',
      amount: php(300000),
      occurredOn: day,
    );
    final d = await debt(id);
    expect((d.principal, d.outstanding), (php(300000), php(300000)));
    final tx = await h.db.select(h.db.transactionTable).getSingle();
    expect(tx.type, TransactionType.openingBalance);
    expect(await netWorth(), before - php(300000));
    final flow = await month();
    expect(flow.income.isZero && flow.expenses.isZero, isTrue);
  });

  test('lend more, partial repayments, then settled exactly', () async {
    final id = await lendToJuan();
    final more = await h.debtService.addMore(
      profileId: h.profile,
      debtId: id,
      amount: php(100000),
      accountId: h.acct['cash']!,
      occurredOn: day,
    );
    expect(await typeOf(more), TransactionType.debtLend);
    for (final amount in [200000, 400000]) {
      await h.debtService.recordPayment(
        profileId: h.profile,
        debtId: id,
        principal: php(amount),
        accountId: h.acct['cash']!,
        occurredOn: day,
      );
    }
    final p = (await debt(id)).progress(day);
    expect((p.principal, p.repaid), (php(600000), php(600000)));
    expect(p.settled, isTrue);
    expect(p.daysUntilDue, isNull, reason: 'nothing left to be due');
    expect(await h.ledger('cash'), 0);
  });

  test('borrow more: the loan grows through the account', () async {
    final id = await borrowFromBank();
    final more = await h.debtService.addMore(
      profileId: h.profile,
      debtId: id,
      amount: php(500000),
      accountId: h.acct['gcash']!,
      occurredOn: day,
      memo: 'Top-up',
    );
    expect(await typeOf(more), TransactionType.debtBorrow);
    expect((await debt(id)).outstanding, php(2500000));
    expect(await h.ledger('gcash'), 500000);
  });

  test(
    'overpaying flips the sign: recorded as asked, shown as overpaid',
    () async {
      final id = await lendToJuan(amount: 100000);
      final d0 = await debt(id);
      expect(
        DebtCalculator.overpayment(
          outstanding: d0.outstanding,
          payment: php(120000),
        ),
        php(20000),
      );
      await h.debtService.recordPayment(
        profileId: h.profile,
        debtId: id,
        principal: php(120000),
        accountId: h.acct['cash']!,
        occurredOn: day,
      );
      final d = await debt(id);
      expect(d.outstanding, php(-20000));
      expect(d.progress(day).overpaid, php(20000));
      expect(await h.ledger('juan'), 0, reason: 'the seeded receivable');
      expect(await h.integrityProblems(), isEmpty);
    },
  );

  test('editing a payment replaces it; only its own payments', () async {
    final id = await borrowFromBank();
    final paymentId = await h.debtService.recordPayment(
      profileId: h.profile,
      debtId: id,
      principal: php(200000),
      accountId: h.acct['bpi']!,
      occurredOn: day,
    );
    await h.debtService.editPayment(
      profileId: h.profile,
      debtId: id,
      transactionId: paymentId,
      principal: php(150000),
      interest: php(20000),
      interestCategoryId: h.cat['interest'],
      accountId: h.acct['cash']!,
      occurredOn: CalendarDate(2026, 11, 20),
    );
    final d = await debt(id);
    expect((d.repaid, d.interest), (php(150000), php(20000)));
    expect(await h.ledger('cash'), -170000);
    expect(await h.ledger('bpi'), 2000000);

    // The borrowing itself is not a payment; nor is another debt's.
    final borrowing = (await h.db.select(h.db.transactionTable).get())
        .singleWhere((t) => t.type == TransactionType.debtBorrow)
        .id;
    final other = await lendToJuan();
    for (final (debtId, txId) in [(id, borrowing), (other, paymentId)]) {
      await expectLater(
        h.debtService.editPayment(
          profileId: h.profile,
          debtId: debtId,
          transactionId: txId,
          principal: php(1),
          accountId: h.acct['cash']!,
          occurredOn: day,
        ),
        violation(DebtViolation.notFound),
      );
    }
  });

  test(
    'a deleted payment no longer counts; restoring brings it back',
    () async {
      final id = await lendToJuan();
      final paymentId = await h.debtService.recordPayment(
        profileId: h.profile,
        debtId: id,
        principal: php(200000),
        interest: php(5000),
        interestCategoryId: h.cat['rewards'],
        accountId: h.acct['cash']!,
        occurredOn: day,
      );
      await h.service.delete(h.profile, paymentId);
      var d = await debt(id);
      expect((d.repaid, d.interest), (php(0), php(0)));
      expect(
        await h.debts.findPayment(h.profile, d.accountId, paymentId),
        isNull,
      );
      await h.service.restore(h.profile, paymentId);
      d = await debt(id);
      expect((d.repaid, d.interest), (php(200000), php(5000)));
    },
  );

  test('interest counts only from repayments: a fee charged to the loan '
      'adds to what is owed', () async {
    final id = await borrowFromBank();
    final d0 = await debt(id);
    await h.service.record(
      h.profile,
      ExpenseDraft(
        accountId: d0.accountId,
        lines: [CategoryLine(h.cat['interest']!, php(30000))],
        occurredOn: day,
      ),
    );
    final d = await debt(id);
    expect((d.principal, d.interest), (php(2030000), php(0)));
  });

  test('watch lists debts oldest first and updates with the ledger', () async {
    final juan = await lendToJuan();
    h.clock.advance(const Duration(seconds: 1));
    final bank = await borrowFromBank();
    final stream = h.debts.watch(h.profile);
    expect((await stream.first).map((d) => d.id), [juan, bank]);
    await h.debtService.recordPayment(
      profileId: h.profile,
      debtId: juan,
      principal: php(100000),
      accountId: h.acct['cash']!,
      occurredOn: day,
    );
    final updated = (await stream.first).first;
    expect(updated.repaid, php(100000));
    expect(
      (await h.debts.findByAccount(h.profile, updated.accountId))!.id,
      juan,
    );
    final otherProfile = await h.profiles.createProfile();
    expect(await h.debts.watch(otherProfile).first, isEmpty);
    expect(await h.debts.find(otherProfile, juan), isNull);
  });

  test('update: details change and the account follows the name', () async {
    final id = await lendToJuan();
    await h.debtService.update(
      profileId: h.profile,
      debtId: id,
      counterparty: 'Juan Dela Cruz',
      interestRateBps: 500,
      notes: '   ',
    );
    final d = await debt(id);
    expect(d.counterparty, 'Juan Dela Cruz');
    expect((d.interestRateBps, d.dueOn, d.notes), (500, null, null));
    final account = await (h.db.select(
      h.db.accountTable,
    )..where((a) => a.id.equals(d.accountId))).getSingle();
    expect(account.name, 'Juan Dela Cruz');
    expect(account.version, 2);

    Future<void> update({String name = 'Juan', int? rate, String? notes}) =>
        h.debtService.update(
          profileId: h.profile,
          debtId: id,
          counterparty: name,
          interestRateBps: rate,
          notes: notes,
        );
    await expectLater(
      update(name: ' '),
      violation(DebtViolation.invalidCounterparty),
    );
    await expectLater(
      update(name: 'x' * 101),
      violation(DebtViolation.invalidCounterparty),
    );
    await expectLater(
      update(rate: -1),
      violation(DebtViolation.invalidInterestRate),
    );
    await expectLater(
      update(rate: 100001),
      violation(DebtViolation.invalidInterestRate),
    );
    await expectLater(
      update(notes: 'n' * 1001),
      violation(DebtViolation.invalidNotes),
    );
    expect((await debt(id)).counterparty, 'Juan Dela Cruz');
  });

  test('settled debts are archived with their account, and back', () async {
    final id = await lendToJuan();
    await h.debtService.setArchived(h.profile, id, archived: true);
    expect((await debt(id)).isArchived, isTrue);
    await h.debtService.setArchived(h.profile, id, archived: false);
    expect((await debt(id)).isArchived, isFalse);
  });

  test('a debt with history cannot be deleted; one without goes with its '
      'account', () async {
    final id = await lendToJuan();
    await expectLater(
      h.debtService.delete(h.profile, id),
      violation(DebtViolation.inUse),
    );

    // A debt row on an unused loan account (not made by the service).
    final accountId = await h.accountsRepo.create(
      profileId: h.profile,
      name: 'Old loan',
      kind: AccountKind.loan,
      currency: Currencies.php,
    );
    final bare = await h.debts.create(
      profileId: h.profile,
      accountId: accountId,
      direction: DebtDirection.iOwe,
      counterparty: 'Old loan',
    );
    await h.debtService.delete(h.profile, bare);
    expect(await h.debts.find(h.profile, bare), isNull);
    expect(
      await h.count('accounts', "id = '$accountId' AND deleted_at IS NOT NULL"),
      1,
    );

    // Deleting the account directly takes its debt too.
    final second = await h.accountsRepo.create(
      profileId: h.profile,
      name: 'Ana',
      kind: AccountKind.receivable,
      currency: Currencies.php,
    );
    final debtId = await h.debts.create(
      profileId: h.profile,
      accountId: second,
      direction: DebtDirection.owedToMe,
      counterparty: 'Ana',
    );
    await h.accountsRepo.delete(h.profile, second);
    expect(await h.debts.find(h.profile, debtId), isNull);
    expect(
      await h.count('debts', "id = '$debtId' AND deleted_at IS NOT NULL"),
      1,
    );
    await expectLater(
      h.debtService.delete(h.profile, debtId),
      violation(DebtViolation.notFound),
    );
  });

  test('all or nothing: a refused first transaction leaves no account or '
      'debt behind', () async {
    final accounts = await h.count('accounts');
    await expectLater(
      lendToJuan(via: 'usd'), // a USD account for a peso debt
      throwsA(isA<LedgerValidationException>()),
    );
    await expectLater(
      lendToJuan(amount: 0),
      violation(DebtViolation.invalidAmount),
    );
    await expectLater(
      h.debtService.create(
        profileId: h.profile,
        direction: DebtDirection.owedToMe,
        counterparty: '',
        amount: php(1),
        occurredOn: day,
      ),
      violation(DebtViolation.invalidCounterparty),
    );
    await expectLater(
      h.debtService.create(
        profileId: h.profile,
        direction: DebtDirection.owedToMe,
        counterparty: 'Juan',
        amount: php(1),
        occurredOn: day,
        interestRateBps: -5,
      ),
      violation(DebtViolation.invalidInterestRate),
    );
    expect(await h.count('accounts'), accounts);
    expect(await h.count('debts'), 0);
    expect(await h.count('transactions'), 0);
  });

  test('payments: positive, in the debt currency, on a live debt', () async {
    final id = await lendToJuan();
    Future<String> pay(Money principal, {String debtId = ''}) =>
        h.debtService.recordPayment(
          profileId: h.profile,
          debtId: debtId.isEmpty ? id : debtId,
          principal: principal,
          accountId: h.acct['cash']!,
          occurredOn: day,
        );
    await expectLater(pay(php(0)), violation(DebtViolation.invalidAmount));
    await expectLater(pay(php(-5)), violation(DebtViolation.invalidAmount));
    await expectLater(pay(usd(5)), violation(DebtViolation.invalidAmount));
    await expectLater(
      pay(php(5), debtId: h.ids.newId()),
      violation(DebtViolation.notFound),
    );
    await expectLater(
      h.debtService.recordPayment(
        profileId: h.profile,
        debtId: id,
        principal: php(5),
        interest: php(5),
        interestCategoryId: h.cat['interest'], // an expense: not for income
        accountId: h.acct['cash']!,
        occurredOn: day,
      ),
      throwsA(isA<LedgerValidationException>()),
    );
    expect((await debt(id)).repaid, php(0));
  });
}
