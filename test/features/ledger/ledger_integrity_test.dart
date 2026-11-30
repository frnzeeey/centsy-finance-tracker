import 'dart:io';
import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_integrity_service.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../support/ledger_harness.dart';

/// Each corruption is built by switching off the protection that normally
/// prevents it (triggers, foreign keys), as a buggy migration, restore or
/// sync merge might. The checker must name it; it must never repair it.
void main() {
  late LedgerHarness h;
  late LedgerIntegrityService checker;
  late String expenseId;

  setUp(() async {
    h = await LedgerHarness.create();
    checker = LedgerIntegrityService(h.db);
    final p = h.profile;
    await h.service.record(
      p,
      OpeningBalanceDraft(
        accountId: h.acct['bpi']!,
        balance: php(1000000),
        occurredOn: day,
      ),
    );
    expenseId = await h.service.record(
      p,
      ExpenseDraft(
        accountId: h.acct['cash']!,
        lines: [
          CategoryLine(h.cat['food']!, php(5000)),
          CategoryLine(h.cat['household']!, php(2000)),
        ],
        occurredOn: day,
      ),
    );
    await h.service.record(
      p,
      TransferDraft(
        fromAccountId: h.acct['bpi']!,
        toAccountId: h.acct['card']!,
        amount: php(3000),
        occurredOn: day,
      ),
    );
    final deleted = await h.service.record(
      p,
      IncomeDraft(
        accountId: h.acct['bpi']!,
        lines: [CategoryLine(h.cat['salary']!, php(100))],
        occurredOn: day,
      ),
    );
    await h.service.delete(p, deleted);
    await h.service.record(
      p,
      FxTransferDraft(
        fromAccountId: h.acct['usd']!,
        fromAmount: usd(1000),
        toAccountId: h.acct['bpi']!,
        toAmount: php(58000),
        occurredOn: day,
      ),
    );
  });
  tearDown(() => h.close());

  Future<String> entryId({
    String? account,
    String? category,
    String? txn,
  }) async {
    final row = await h.db
        .customSelect(
          'SELECT id FROM ledger_entries WHERE transaction_id = ? AND '
          '${account != null ? 'account_id = ?' : 'category_id = ?'} LIMIT 1',
          variables: [
            Variable(txn ?? expenseId),
            Variable(account != null ? h.acct[account]! : h.cat[category]!),
          ],
        )
        .getSingle();
    return row.read<String>('id');
  }

  Future<void> sql(String s, [List<Object?> args = const []]) =>
      h.db.customStatement(s, args);

  Future<Set<IntegrityIssueKind>> kinds() async =>
      (await checker.check()).kinds;

  test(
    'ledger-only depth catches logical problems without SQLite scans',
    () async {
      expect(
        (await checker.check(depth: IntegrityCheckDepth.ledgerOnly)).isHealthy,
        isTrue,
      );
      await sql(
        'UPDATE ledger_entries SET amount_minor = amount_minor + 1 WHERE id = ?',
        [await entryId(category: 'food')],
      );
      await sql('UPDATE accounts SET deleted_at = ? WHERE id = ?', [
        h.clock.millis,
        h.acct['bpi'],
      ]);
      final report = await checker.check(depth: IntegrityCheckDepth.ledgerOnly);
      expect(report.kinds, {
        IntegrityIssueKind.unbalancedTransaction,
        IntegrityIssueKind.postingToDeletedAccount,
      });
      await expectLater(
        checker.requireHealthy(depth: IntegrityCheckDepth.ledgerOnly),
        throwsA(isA<LedgerIntegrityException>()),
      );
    },
  );

  test('one posting can carry several problems; each is reported', () async {
    await sql('DROP TRIGGER ledger_entries_currency_update');
    await sql('DROP TRIGGER ledger_entries_copy_check_update');
    await sql(
      "UPDATE ledger_entries SET currency_code = 'USD', occurred_on = '2020-01-01' WHERE id = ?",
      [await entryId(account: 'cash')],
    );
    expect(
      await kinds(),
      containsAll({
        IntegrityIssueKind.currencyMismatch,
        IntegrityIssueKind.copyMismatch,
      }),
    );
  });

  test('a healthy ledger reports nothing', () async {
    final report = await checker.check();
    expect(report.isHealthy, isTrue, reason: '$report');
    expect(await checker.requireHealthy(), isA<IntegrityReport>());
  });

  test(
    'unbalanced transaction (amount changed outside the write path)',
    () async {
      await sql(
        'UPDATE ledger_entries SET amount_minor = amount_minor + 1 WHERE id = ?',
        [await entryId(category: 'food')],
      );
      final report = await checker.check();
      expect(report.kinds, {IntegrityIssueKind.unbalancedTransaction});
      expect(report.issues.single.rowId, expenseId);
      await expectLater(
        checker.requireHealthy(),
        throwsA(isA<LedgerIntegrityException>()),
      );
    },
  );

  test('deleted transactions are checked too (they can be restored)', () async {
    final deleted =
        (await h.db
                .customSelect(
                  'SELECT id FROM transactions WHERE deleted_at IS NOT NULL',
                )
                .getSingle())
            .read<String>('id');
    await sql(
      'UPDATE ledger_entries SET amount_minor = 7 WHERE transaction_id = ? AND category_id IS NOT NULL',
      [deleted],
    );
    expect(await kinds(), contains(IntegrityIssueKind.unbalancedTransaction));
  });

  test('a transaction with a single posting', () async {
    await sql('DELETE FROM ledger_entries WHERE id = ?', [
      await entryId(category: 'household'),
    ]);
    await sql('DELETE FROM ledger_entries WHERE id = ?', [
      await entryId(category: 'food'),
    ]);
    expect(
      await kinds(),
      containsAll({
        IntegrityIssueKind.tooFewPostings,
        IntegrityIssueKind.unbalancedTransaction,
      }),
    );
  });

  test('orphan posting and foreign key violation', () async {
    await sql('PRAGMA foreign_keys = OFF');
    await sql('UPDATE ledger_entries SET category_id = ? WHERE id = ?', [
      h.ids.newId(),
      await entryId(category: 'food'),
    ]);
    await sql('PRAGMA foreign_keys = ON');
    expect(
      await kinds(),
      containsAll({
        IntegrityIssueKind.orphanPosting,
        IntegrityIssueKind.foreignKeyViolation,
      }),
    );
  });

  test('live postings to a soft-deleted account', () async {
    await sql('UPDATE accounts SET deleted_at = ? WHERE id = ?', [
      h.clock.millis,
      h.acct['cash'],
    ]);
    expect(await kinds(), {IntegrityIssueKind.postingToDeletedAccount});
  });

  test('live postings to a soft-deleted category', () async {
    await sql('UPDATE categories SET deleted_at = ? WHERE id = ?', [
      h.clock.millis,
      h.cat['food'],
    ]);
    expect(await kinds(), {IntegrityIssueKind.postingToDeletedCategory});
  });

  test('posting currency differs from its account', () async {
    await sql('DROP TRIGGER ledger_entries_currency_update');
    await sql("UPDATE ledger_entries SET currency_code = 'USD' WHERE id = ?", [
      await entryId(account: 'cash'),
    ]);
    expect(
      await kinds(),
      containsAll({
        IntegrityIssueKind.currencyMismatch,
        IntegrityIssueKind.unbalancedTransaction,
      }),
    );
  });

  test('date / live copies out of sync', () async {
    await sql('DROP TRIGGER ledger_entries_copy_check_update');
    await sql(
      "UPDATE ledger_entries SET occurred_on = '2020-01-01' WHERE id = ?",
      [await entryId(account: 'cash')],
    );
    expect(await kinds(), {IntegrityIssueKind.copyMismatch});
  });

  test('the chunked passes find the same problems in any chunk size '
      '(M7.3)', () async {
    await sql('DROP TRIGGER ledger_entries_copy_check_update');
    // Every other posting out of sync: problems in every chunk, at both
    // edges of each.
    await sql(
      "UPDATE ledger_entries SET occurred_on = '2020-01-01' "
      'WHERE rowid % 2 = 0',
    );
    final postings = await h.db
        .customSelect('SELECT count(*) AS n FROM ledger_entries')
        .getSingle()
        .then((r) => r.read<int>('n'));
    addTearDown(() => LedgerIntegrityService.postingChunk = 20000);
    Future<List<String>> found(int chunk) async {
      LedgerIntegrityService.postingChunk = chunk;
      final report = await checker.check(depth: IntegrityCheckDepth.ledgerOnly);
      return [for (final i in report.issues) '${i.kind.name} ${i.rowId}']
        ..sort();
    }

    final whole = await found(20000);
    expect(whole, hasLength(postings ~/ 2));
    // Unbalanced transactions and ones left with a single posting too.
    await sql(
      'UPDATE ledger_entries SET amount_minor = amount_minor + 1 '
      'WHERE rowid % 3 = 0',
    );
    await sql('PRAGMA foreign_keys = OFF');
    await sql(
      'DELETE FROM ledger_entries WHERE rowid IN (SELECT max(rowid) '
      'FROM ledger_entries GROUP BY transaction_id) AND rowid % 4 = 1',
    );
    await sql('PRAGMA foreign_keys = ON');
    final kinds = (await checker.check(
      depth: IntegrityCheckDepth.ledgerOnly,
    )).kinds;
    expect(
      kinds,
      containsAll([
        IntegrityIssueKind.copyMismatch,
        IntegrityIssueKind.unbalancedTransaction,
        IntegrityIssueKind.tooFewPostings,
      ]),
    );
    final all = await found(20000);
    for (final chunk in [1, 2, 3, postings - 1, postings, postings + 1]) {
      expect(await found(chunk), all, reason: 'chunk $chunk');
    }
  });

  test('posting to another profile\'s account', () async {
    final other = await h.profiles.createProfile();
    final foreign = await h.accountsRepo.create(
      profileId: other,
      name: 'Other cash',
      kind: AccountKind.cash,
      currency: Currencies.php,
    );
    await sql('UPDATE ledger_entries SET account_id = ? WHERE id = ?', [
      foreign,
      await entryId(account: 'cash'),
    ]);
    expect(await kinds(), {IntegrityIssueKind.crossProfilePosting});
  });

  test('a profile missing a system category', () async {
    await sql('DROP TRIGGER categories_system_no_soft_delete');
    await sql(
      "UPDATE categories SET deleted_at = ? WHERE system_key = 'fx_clearing' AND profile_id = ?",
      [h.clock.millis, h.profile],
    );
    expect(
      await kinds(),
      containsAll({
        IntegrityIssueKind.missingSystemCategory,
        IntegrityIssueKind.postingToDeletedCategory,
      }),
    );
  });

  test('invalid category nesting', () async {
    final child = await h.addCategory(
      h.profile,
      'Dining',
      CategoryKind.expense,
      parentId: h.cat['food'],
    );
    await sql('DROP TRIGGER categories_parent_update');
    await sql('UPDATE categories SET parent_id = ? WHERE id = ?', [
      child,
      h.cat['household'],
    ]); // depth 3
    await sql('UPDATE categories SET parent_id = ? WHERE id = ?', [
      h.cat['salary'],
      h.cat['shopping'],
    ]); // kind mismatch
    final report = await checker.check();
    expect(report.kinds, {IntegrityIssueKind.invalidCategoryNesting});
    expect(report.issues.map((i) => i.rowId).toSet(), {
      h.cat['household'],
      h.cat['shopping'],
    });
  });

  test('issues per kind are capped', () async {
    final many = LedgerHarness.create();
    final big = await many;
    addTearDown(big.close);
    await big.db.transaction(() async {
      for (var i = 0; i < LedgerIntegrityService.maxIssuesPerKind + 20; i++) {
        await big.service.record(
          big.profile,
          ExpenseDraft(
            accountId: big.acct['cash']!,
            lines: [CategoryLine(big.cat['food']!, php(i + 1))],
            occurredOn: day,
          ),
        );
      }
    });
    await big.db.customStatement(
      'UPDATE ledger_entries SET amount_minor = amount_minor + 1 WHERE category_id IS NOT NULL',
    );
    final report = await LedgerIntegrityService(big.db).check();
    expect(report.issues, hasLength(LedgerIntegrityService.maxIssuesPerKind));
  });

  test('report carries identifiers only (no amounts or text)', () async {
    await sql(
      'UPDATE ledger_entries SET amount_minor = 123456789 WHERE id = ?',
      [await entryId(category: 'food')],
    );
    final text =
        (await checker.check()).toString() +
        (await checker.check()).issues.join();
    expect(text, isNot(contains('123456789')));
    expect(text, isNot(contains('Food')));
  });

  test('damaged storage is reported, not thrown', () async {
    final dir = Directory.systemTemp.createTempSync('centsy_corrupt_');
    addTearDown(() {
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // best effort
      }
    });
    final file = File(p.join(dir.path, 'plain.db'));
    // Plain (unencrypted) file so bytes can be damaged predictably.
    var db = CentsyDatabase(NativeDatabase(file, setup: configureConnection));
    final big = 'x' * 3000;
    for (var i = 0; i < 200; i++) {
      await db.customStatement(
        'INSERT INTO app_settings (key, scope, value, updated_at) VALUES (?, ?, ?, ?)',
        ['k$i', 'device', big, 1],
      );
    }
    await db.customStatement('PRAGMA wal_checkpoint(TRUNCATE)');
    await db.close();

    final raf = file.openSync(mode: FileMode.append);
    final pageSize = 4096;
    final rng = Random(1);
    for (var page = 20; page < 60; page++) {
      raf.setPositionSync(page * pageSize);
      raf.writeFromSync(List.generate(64, (_) => rng.nextInt(256)));
    }
    raf.closeSync();

    db = CentsyDatabase(NativeDatabase(file, setup: configureConnection));
    addTearDown(db.close);
    final report = await LedgerIntegrityService(db).check();
    expect(report.kinds, {IntegrityIssueKind.storageCorruption});
  });
}
