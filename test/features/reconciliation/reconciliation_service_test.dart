import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/reconciliation/application/reconciliation_service.dart';
import 'package:centsy_finance_tracker/features/reconciliation/data/reconciliation_repository.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

Matcher refused(ReconciliationViolation v) => throwsA(
  isA<ReconciliationException>().having((e) => e.violation, 'violation', v),
);

CalendarDate nov(int d) => CalendarDate(2026, 11, d);

/// Reconciliation (M4.3a, ADR-039; FINANCIAL_ENGINE §8; TESTING_STRATEGY
/// §2 "Reconciliation"): statement date and balance, ticking entries off,
/// completing only when matched or with an approved adjustment, and
/// unlocking reconciled transactions.
void main() {
  late LedgerHarness h;
  late String p;
  late ReconciliationService r;
  final today = nov(21);

  setUp(() async {
    h = await LedgerHarness.create();
    p = h.profile;
    r = h.reconciliationService;
  });
  tearDown(() => h.close());

  Future<String> spend(
    String account,
    int minor,
    CalendarDate on, {
    String category = 'food',
  }) => h.service.record(
    p,
    ExpenseDraft(
      accountId: h.acct[account]!,
      lines: [CategoryLine(h.cat[category]!, php(minor))],
      occurredOn: on,
    ),
  );

  Future<String> earn(String account, int minor, CalendarDate on) =>
      h.service.record(
        p,
        IncomeDraft(
          accountId: h.acct[account]!,
          lines: [CategoryLine(h.cat['salary']!, php(minor))],
          occurredOn: on,
        ),
      );

  Future<String> start(String account, int balance, {CalendarDate? on}) =>
      r.start(
        p,
        accountId: h.acct[account]!,
        statementOn: on ?? nov(15),
        statementBalance: php(balance),
        today: today,
      );

  /// Ticks off the items whose transaction is in [transactions].
  Future<int> tick(String rec, List<String> transactions) async {
    final items = await r.items(p, rec);
    return r.setCleared(p, rec, [
      for (final i in items)
        if (transactions.contains(i.transactionId)) i.entryId,
    ], cleared: true);
  }

  Future<List<String>> statuses(String transactionId) async => [
    for (final e
        in await (h.db.select(h.db.ledgerEntryTable)..where(
              (e) =>
                  e.transactionId.equals(transactionId) &
                  e.accountId.isNotNull(),
            ))
            .get())
      e.clearStatus.code,
  ];

  Future<int> version(String transactionId) async =>
      (await h.repo.findTransaction(
        p,
        transactionId,
        includeDeleted: true,
      ))!.version;

  group('starting', () {
    test('a statement on a live account, in its currency, not in the '
        'future, one at a time', () async {
      await expectLater(
        r.start(
          p,
          accountId: 'nope',
          statementOn: nov(15),
          statementBalance: php(0),
          today: today,
        ),
        refused(ReconciliationViolation.accountNotFound),
      );
      await expectLater(
        r.start(
          p,
          accountId: h.acct['cash']!,
          statementOn: nov(15),
          statementBalance: usd(0),
          today: today,
        ),
        refused(ReconciliationViolation.currencyMismatch),
      );
      await expectLater(
        start('cash', 0, on: nov(22)),
        refused(ReconciliationViolation.futureStatement),
      );
      final id = await start('cash', 0, on: today);
      await expectLater(
        start('cash', 0),
        refused(ReconciliationViolation.alreadyOpen),
      );
      await start('bpi', 0);
      final open = (await r.openFor(p, h.acct['cash']!))!;
      expect(open.id, id);
      expect(open.isOpen, isTrue);
      expect(open.statementOn, today);
      expect(await r.lastCompleted(p, h.acct['cash']!), isNull);
      await expectLater(
        r.find('other-profile', id),
        refused(ReconciliationViolation.notFound),
      );
    });

    test('items: not reconciled, live, dated on or before the statement, '
        'oldest first, in display terms', () async {
      final salary = await earn('bpi', 2000000, nov(1));
      final food = await spend('bpi', 50000, nov(10));
      await spend('bpi', 7000, nov(16)); // after the statement
      final gone = await spend('bpi', 100, nov(12));
      await h.service.delete(p, gone);
      await spend('cash', 300, nov(10)); // another account
      final rec = await start('bpi', 1950000);

      final items = await r.items(p, rec);
      expect(items.map((i) => i.transactionId), [salary, food]);
      expect(items.map((i) => i.amount), [php(2000000), php(-50000)]);
      expect(items.first.type, TransactionType.income);
      expect(items.first.occurredOn, nov(1));
      expect(items.every((i) => !i.cleared), isTrue);

      final p0 = await r.progress(p, rec);
      expect(p0.clearedBalance, php(0));
      expect(p0.unclearedTotal, php(1950000));
      expect(p0.ledgerBalance, php(1950000));
      expect(p0.unclearedCount, 2);
      expect(p0.difference, php(1950000));
    });

    test('a correction of the statement, while in progress', () async {
      final rec = await start('cash', 100);
      await r.updateStatement(
        p,
        rec,
        statementOn: nov(20),
        statementBalance: php(250),
        today: today,
      );
      final found = await r.find(p, rec);
      expect((found.statementOn, found.statementBalance), (nov(20), php(250)));
      await expectLater(
        r.updateStatement(
          p,
          rec,
          statementOn: nov(30),
          statementBalance: php(250),
          today: today,
        ),
        refused(ReconciliationViolation.futureStatement),
      );
    });
  });

  group('completing', () {
    test('only when the cleared balance equals the statement; entries '
        'become reconciled and leave the list', () async {
      final salary = await earn('bpi', 2000000, nov(1));
      final food = await spend('bpi', 50000, nov(10));
      final late = await spend('bpi', 9900, nov(14));
      final rec = await start('bpi', 1950000);
      final v = await version(salary);

      expect(await tick(rec, [salary, food]), 2);
      expect(await version(salary), v + 1, reason: 'synced with its txn');
      final p1 = await r.progress(p, rec);
      expect(p1.isBalanced, isTrue);
      expect(p1.clearedCount, 2);
      expect(p1.unclearedTotal, php(-9900));
      // Clearing twice changes nothing.
      expect(await tick(rec, [salary]), 0);

      expect(await r.complete(p, rec), isNull);
      expect(await statuses(salary), ['reconciled']);
      expect(await statuses(food), ['reconciled']);
      expect(await statuses(late), ['uncleared']);
      final done = (await r.lastCompleted(p, h.acct['bpi']!))!;
      expect(done.id, rec);
      expect(done.isOpen, isFalse);
      expect(done.completedAt, h.clock.nowMillis());
      expect(await r.openFor(p, h.acct['bpi']!), isNull);

      // The next statement starts from the reconciled balance.
      final next = await start('bpi', 1940100, on: nov(20));
      expect((await r.items(p, next)).map((i) => i.transactionId), [late]);
      final p2 = await r.progress(p, next);
      expect(p2.reconciledBalance, php(1950000));
      expect(p2.difference, php(-9900));
      await tick(next, [late]);
      expect((await r.progress(p, next)).isBalanced, isTrue);
    });

    test('a difference: refused, or posted as an approved adjustment on '
        'the statement date', () async {
      final salary = await earn('bpi', 2000000, nov(1));
      final rec = await start('bpi', 1999000); // the bank charged ₱10
      await tick(rec, [salary]);
      await expectLater(
        r.complete(p, rec),
        refused(ReconciliationViolation.notBalanced),
      );
      expect(await statuses(salary), ['cleared'], reason: 'nothing written');

      final adjustment = (await r.complete(p, rec, adjust: true))!;
      final tx = (await h.repo.findTransaction(p, adjustment))!;
      expect(tx.type, TransactionType.adjustment);
      expect(tx.occurredOn, '2026-11-15');
      expect(tx.memo, ReconciliationService.adjustmentMemo);
      expect(await statuses(adjustment), ['reconciled']);
      expect(await statuses(salary), ['reconciled']);
      expect(await h.ledger('bpi'), 1999000);
      expect(await h.integrityProblems(), isEmpty);
    });

    test(
      'a credit card: owed amounts are positive, as on the statement',
      () async {
        final shoes = await spend('card', 280000, nov(3), category: 'shopping');
        final payment = await h.service.record(
          p,
          TransferDraft(
            fromAccountId: h.acct['bpi']!,
            toAccountId: h.acct['card']!,
            amount: php(100000),
            occurredOn: nov(10),
          ),
        );
        final rec = await start('card', 180000); // owed
        final items = await r.items(p, rec);
        expect(items.map((i) => i.amount), [php(280000), php(-100000)]);
        await tick(rec, [shoes]);
        expect((await r.progress(p, rec)).difference, php(-100000));
        await tick(rec, [payment]);
        await r.complete(p, rec);
        expect(await statuses(payment), ['uncleared', 'reconciled']);

        // Owing more than the statement says → an adjustment adds to it.
        await spend('card', 5000, nov(18));
        final next = await start('card', 190000, on: nov(20));
        await tick(next, [
          for (final i in await r.items(p, next)) i.transactionId,
        ]);
        final adjustment = (await r.complete(p, next, adjust: true))!;
        expect(await h.ledger('card'), -190000);
        expect(await statuses(adjustment), ['reconciled']);
      },
    );

    test('cleared entries after the statement date are left for the next '
        'one', () async {
      final a = await spend('cash', 100, nov(10));
      final rec = await start('cash', -100);
      final b = await spend('cash', 200, nov(18));
      // Ticked from another screen while this statement is open.
      final entry = (await h.db.select(h.db.ledgerEntryTable).get()).firstWhere(
        (e) => e.transactionId == b && e.accountId != null,
      );
      await r.setCleared(p, rec, [entry.id], cleared: true);
      await tick(rec, [a]);
      expect((await r.progress(p, rec)).clearedCount, 1);
      await r.complete(p, rec);
      expect(await statuses(a), ['reconciled']);
      expect(await statuses(b), ['cleared']);
    });

    test('only in progress: complete, tick, correct', () async {
      final rec = await start('cash', 0);
      await r.complete(p, rec);
      await expectLater(
        r.complete(p, rec),
        refused(ReconciliationViolation.notOpen),
      );
      await expectLater(
        r.setCleared(p, rec, ['x'], cleared: true),
        refused(ReconciliationViolation.notOpen),
      );
      await expectLater(
        r.updateStatement(
          p,
          rec,
          statementOn: nov(16),
          statementBalance: php(0),
          today: today,
        ),
        refused(ReconciliationViolation.notOpen),
      );
      await expectLater(
        r.cancel(p, rec),
        refused(ReconciliationViolation.notOpen),
      );
    });

    test(
      'a new statement cannot be dated before the last completed one',
      () async {
        await r.complete(p, await start('cash', 0));
        await expectLater(
          start('cash', 0, on: nov(14)),
          refused(ReconciliationViolation.beforeLastStatement),
        );
        final rec = await start('cash', 0, on: nov(15));
        await expectLater(
          r.updateStatement(
            p,
            rec,
            statementOn: nov(1),
            statementBalance: php(0),
            today: today,
          ),
          refused(ReconciliationViolation.beforeLastStatement),
        );
      },
    );
  });

  group('ticking', () {
    test('only entries of the account, not reconciled; unticking', () async {
      final a = await spend('cash', 100, nov(10));
      final other = await spend('bpi', 100, nov(10));
      final rec = await start('cash', -100);
      final all = await h.db.select(h.db.ledgerEntryTable).get();
      expect(await r.setCleared(p, rec, [], cleared: true), 0);
      expect(
        await r.setCleared(p, rec, [for (final e in all) e.id], cleared: true),
        1,
        reason: 'the cash posting only, not bpi nor the categories',
      );
      expect(await statuses(other), ['uncleared']);
      expect(await statuses(a), ['cleared']);
      final itemId = (await r.items(p, rec)).single.entryId;
      expect(await r.setCleared(p, rec, [itemId], cleared: false), 1);
      expect(await statuses(a), ['uncleared']);
    });

    test('cancelling keeps what was ticked for the next attempt', () async {
      final a = await spend('cash', 100, nov(10));
      final rec = await start('cash', -100);
      await tick(rec, [a]);
      await r.cancel(p, rec);
      expect(await r.openFor(p, h.acct['cash']!), isNull);
      await expectLater(
        r.find(p, rec),
        refused(ReconciliationViolation.notFound),
      );
      final again = await start('cash', -100);
      expect((await r.items(p, again)).single.cleared, isTrue);
      expect((await r.progress(p, again)).isBalanced, isTrue);
    });
  });

  group('undoing and unlocking', () {
    Future<(String, String)> reconciled() async {
      final a = await spend('cash', 100, nov(10));
      final rec = await start('cash', -100);
      await tick(rec, [a]);
      await r.complete(p, rec);
      return (rec, a);
    }

    test('undo: entries back to cleared, the reconciliation in progress '
        'again', () async {
      final (rec, a) = await reconciled();
      await expectLater(
        r.undo(p, await start('bpi', 0)),
        refused(ReconciliationViolation.notCompleted),
      );
      await r.undo(p, rec);
      expect(await statuses(a), ['cleared']);
      expect((await r.find(p, rec)).isOpen, isTrue);
      expect((await r.progress(p, rec)).isBalanced, isTrue);
      await r.complete(p, rec);
      expect(await statuses(a), ['reconciled']);
    });

    test('undo of an older one, or with another in progress: removed '
        'instead', () async {
      final (first, a) = await reconciled();
      final b = await spend('cash', 50, nov(18));
      final second = await start('cash', -150, on: nov(20));
      await tick(second, [b]);
      await r.complete(p, second);

      await r.undo(p, first);
      expect(await statuses(a), ['cleared']);
      await expectLater(
        r.find(p, first),
        refused(ReconciliationViolation.notFound),
      );
      expect(await statuses(b), ['reconciled'], reason: 'untouched');

      final third = await start('cash', -150, on: nov(21));
      await r.undo(p, second);
      await expectLater(
        r.find(p, second),
        refused(ReconciliationViolation.notFound),
      );
      expect((await r.openFor(p, h.acct['cash']!))!.id, third);
      expect((await r.progress(p, third)).isBalanced, isTrue);
    });

    test('editing a reconciled transaction (confirmed) reopens its '
        'reconciliation; the same amount stays cleared', () async {
      final (rec, a) = await reconciled();
      await expectLater(
        h.service.edit(
          p,
          a,
          ExpenseDraft(
            accountId: h.acct['cash']!,
            lines: [CategoryLine(h.cat['groceries']!, php(100))],
            occurredOn: nov(10),
          ),
        ),
        throwsA(isA<LedgerValidationException>()),
      );
      await r.editReconciled(
        p,
        a,
        ExpenseDraft(
          accountId: h.acct['cash']!,
          lines: [CategoryLine(h.cat['groceries']!, php(100))],
          occurredOn: nov(10),
          payee: 'Market',
        ),
      );
      expect(await statuses(a), ['cleared']);
      expect((await r.find(p, rec)).isOpen, isTrue);
      expect((await r.progress(p, rec)).isBalanced, isTrue);
    });

    test('a changed amount comes back uncleared', () async {
      final (rec, a) = await reconciled();
      await r.editReconciled(
        p,
        a,
        ExpenseDraft(
          accountId: h.acct['cash']!,
          lines: [CategoryLine(h.cat['food']!, php(120))],
          occurredOn: nov(10),
        ),
      );
      expect(await statuses(a), ['uncleared']);
      expect((await r.progress(p, rec)).difference, php(-100));
    });

    test('deleting a reconciled transaction (confirmed); undo brings it '
        'back cleared', () async {
      final (rec, a) = await reconciled();
      await r.deleteReconciled(p, a);
      expect((await r.find(p, rec)).isOpen, isTrue);
      expect((await r.progress(p, rec)).difference, php(-100));
      await h.service.restore(p, a);
      expect(await statuses(a), ['cleared']);
      expect((await r.progress(p, rec)).isBalanced, isTrue);
      await expectLater(
        r.deleteReconciled(p, 'missing'),
        throwsA(isA<LedgerValidationException>()),
      );
    });

    test('unlockThen runs another service\'s change after unlocking; if the '
        'change fails, the reconciliation stays completed', () async {
      final (rec, a) = await reconciled();
      await expectLater(
        r.unlockThen(p, a, () async => throw StateError('refused')),
        throwsStateError,
      );
      expect((await r.find(p, rec)).isOpen, isFalse);
      expect(await statuses(a), ['reconciled']);

      final result = await r.unlockThen(p, a, () async {
        await h.service.delete(p, a);
        return 'done';
      });
      expect(result, 'done');
      expect((await r.find(p, rec)).isOpen, isTrue);
    });

    test(
      'an unreconciled transaction is edited and deleted the same way',
      () async {
        final a = await spend('cash', 100, nov(10));
        await r.editReconciled(
          p,
          a,
          ExpenseDraft(
            accountId: h.acct['cash']!,
            lines: [CategoryLine(h.cat['food']!, php(150))],
            occurredOn: nov(10),
          ),
        );
        expect(await h.ledger('cash'), -150);
        await r.deleteReconciled(p, a);
        expect(await h.ledger('cash'), 0);
      },
    );
  });

  group('around the ledger', () {
    test('an ordinary edit keeps cleared postings whose account and amount '
        'stay', () async {
      final t = await h.service.record(
        p,
        TransferDraft(
          fromAccountId: h.acct['bpi']!,
          toAccountId: h.acct['cash']!,
          amount: php(5000),
          occurredOn: nov(10),
        ),
      );
      final rec = await start('cash', 5000);
      await tick(rec, [t]);
      expect(await statuses(t), ['uncleared', 'cleared']);
      Future<void> moveTo(String to, int minor) => h.service.edit(
        p,
        t,
        TransferDraft(
          fromAccountId: h.acct['bpi']!,
          toAccountId: h.acct[to]!,
          amount: php(minor),
          occurredOn: nov(11),
        ),
      );
      await moveTo('cash', 5000);
      expect(await statuses(t), ['uncleared', 'cleared']);
      await moveTo('gcash', 5000);
      expect(await statuses(t), ['uncleared', 'uncleared']);
    });

    test('deleting an unused account removes its reconciliation', () async {
      await start('gcash', 0);
      await h.accountsRepo.delete(p, h.acct['gcash']!);
      expect(await h.count('reconciliations', 'deleted_at IS NULL'), 0);
      expect(await h.count('reconciliations'), 1);
    });
  });
}
