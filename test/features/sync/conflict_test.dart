import 'dart:convert';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_service.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_api.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_sync_server.dart';
import '../../support/ledger_harness.dart';

/// Conflicts settling by themselves and the user's choices (M5.4a,
/// ADR-047), two devices against the server's rules in memory: device A
/// (a ledger) and device B (empty, then a copy of A) on one account.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  const user = '0190aaaa-0000-7000-8000-000000000001';

  late FakeSyncServer server;
  late LedgerHarness a;
  late SyncStore storeA;
  late SyncService syncA;
  late CentsyDatabase dbB;
  late SyncStore storeB;
  late SyncService syncB;
  late String expense;

  setUp(() async {
    server = FakeSyncServer();
    a = await LedgerHarness.create();
    storeA = SyncStore(a.db, clock: a.clock, ids: a.ids);
    syncA = SyncService(storeA, server.api(user), currentUserId: () => user);
    dbB = CentsyDatabase(NativeDatabase.memory(setup: configureConnection));
    final clockB = FixedClock(a.clock.millis + 5000);
    storeB = SyncStore(
      dbB,
      clock: clockB,
      ids: UuidV7Generator(clock: clockB),
    );
    syncB = SyncService(storeB, server.api(user), currentUserId: () => user);

    expense = await a.service.record(
      a.profile,
      ExpenseDraft(
        accountId: a.acct['cash']!,
        lines: [CategoryLine(a.cat['food']!, php(25000))],
        occurredOn: day,
        payee: 'Market',
      ),
    );
    await a.settings.write('date_style', 'iso', scope: SettingScope.profile);
    await syncA.turnOn(a.profile);
    await storeB.link(user);
    await syncB.syncNow();
  });

  tearDown(() async {
    await a.close();
    await dbB.close();
  });

  /// An edit made at [at] (Unix ms), well after anything synced so far, so
  /// the clock stamps order the two sides by it.
  Future<void> edit(
    CentsyDatabase db,
    String table,
    String id,
    String set, {
    required int at,
  }) => db.customStatement(
    'UPDATE $table SET $set, updated_at = ? WHERE id = ?',
    [a.clock.millis + 1000000 + at, id],
  );

  Future<Map<String, Object?>> row(
    CentsyDatabase db,
    String table,
    String id,
  ) async =>
      (await db
              .customSelect(
                'SELECT * FROM $table WHERE id = ?',
                variables: [Variable(id)],
              )
              .getSingle())
          .data;

  Future<List<Map<String, Object?>>> rows(
    CentsyDatabase db,
    String table,
  ) async => [
    for (final r
        in await db.customSelect('SELECT * FROM $table ORDER BY id').get())
      {...r.data}..remove('version'),
  ];

  Future<SyncConflictRow> theIssue(CentsyDatabase db) => (db.select(
    db.syncConflictTable,
  )..where((c) => c.resolvedAt.isNull())).getSingle();

  /// A and B edit the expense's memo; A syncs first, so B holds a conflict.
  Future<SyncConflictRow> transactionConflict() async {
    await edit(a.db, 'transactions', expense, "memo = 'from A'", at: 1);
    await edit(dbB, 'transactions', expense, "memo = 'from B'", at: 2);
    await syncA.syncNow();
    final report = await syncB.syncNow();
    expect(report.pushed.conflicts, 1);
    return theIssue(dbB);
  }

  group('the rules', () {
    test('money and what an account is are reviewed; the rest settle by '
        'themselves', () {
      SettleRule rule(
        SyncEntity e, [
        Map<String, Object?>? local = const {},
        Map<String, Object?>? remote = const {},
      ]) => settleRule(e, local: local, remote: remote);

      for (final e in [
        SyncEntity.transaction,
        SyncEntity.debt,
        SyncEntity.goalAllocation,
        SyncEntity.reconciliation,
      ]) {
        expect(rule(e), SettleRule.review, reason: e.name);
      }
      for (final e in [
        SyncEntity.profile,
        SyncEntity.category,
        SyncEntity.budget,
        SyncEntity.savingsGoal,
        SyncEntity.recurringTemplate,
        SyncEntity.exchangeRate,
      ]) {
        expect(rule(e), SettleRule.laterWins, reason: e.name);
        expect(rule(e, null), SettleRule.laterWins, reason: 'deleted');
      }
      expect(rule(SyncEntity.settings), SettleRule.mergeSettings);

      const php = {'currency_code': 'PHP', 'account_class': 'asset'};
      expect(
        rule(SyncEntity.account, {...php, 'name': 'A'}, {...php, 'name': 'B'}),
        SettleRule.laterWins,
      );
      expect(
        rule(SyncEntity.account, php, {...php, 'currency_code': 'USD'}),
        SettleRule.review,
      );
      expect(
        rule(SyncEntity.account, php, {...php, 'account_class': 'liability'}),
        SettleRule.review,
      );
      expect(rule(SyncEntity.account, null, php), SettleRule.review);
      expect(rule(SyncEntity.account, php, null), SettleRule.review);
      expect(rule(SyncEntity.account, null, null), SettleRule.laterWins);
    });
  });

  group('settled by themselves', () {
    test('a category: the later edit wins on every device, and it is '
        'logged', () async {
      final food = a.cat['food']!;
      await edit(a.db, 'categories', food, "name = 'Meals'", at: 1);
      await edit(dbB, 'categories', food, "name = 'Dining'", at: 2);
      await syncA.syncNow();
      final report = await syncB.syncNow();
      expect(report.pushed.conflicts, 1);
      await syncA.syncNow();

      expect((await row(dbB, 'categories', food))['name'], 'Dining');
      expect((await row(a.db, 'categories', food))['name'], 'Dining');
      expect(await storeB.openIssues(), isEmpty);
      final log = await storeB.settledAutomatically(0);
      expect((log.single.entityId, log.single.resolution), (food, 'auto_mine'));
      expect(await rows(dbB, 'categories'), await rows(a.db, 'categories'));
    });

    test('an earlier edit loses: this device takes the server version and '
        'sends nothing', () async {
      final acct = a.acct['gcash']!;
      await edit(a.db, 'accounts', acct, "name = 'Later'", at: 2);
      await edit(dbB, 'accounts', acct, "name = 'Earlier'", at: 1);
      await syncA.syncNow();
      final calls = server.pushCalls;
      await syncB.syncNow();

      expect((await row(dbB, 'accounts', acct))['name'], 'Later');
      expect(await dbB.select(dbB.syncOutboxTable).get(), isEmpty);
      expect(server.pushCalls, calls + 1, reason: 'only the first push');
      expect(
        (await storeB.settledAutomatically(0)).single.resolution,
        'auto_theirs',
      );
      expect(await rows(dbB, 'accounts'), await rows(a.db, 'accounts'));
    });

    test('profile settings merge: each takes its later value, one set on '
        'one side is kept', () async {
      await a.settings.write(
        'date_style',
        'dayFirst',
        scope: SettingScope.profile,
      );
      await dbB.customStatement(
        "UPDATE app_settings SET value = 'monthFirst', updated_at = 1 "
        "WHERE key = 'date_style'",
      );
      await dbB.customStatement(
        'INSERT INTO app_settings (key, scope, value, updated_at) '
        "VALUES ('week_start', 'profile', 'monday', ?)",
        [a.clock.millis + 9000],
      );
      await syncA.syncNow();
      await syncB.syncNow();
      await syncA.syncNow();

      Future<Map<String, String>> values(CentsyDatabase db) async => {
        for (final r
            in await db
                .customSelect(
                  "SELECT key, value FROM app_settings WHERE scope = 'profile'",
                )
                .get())
          r.read<String>('key'): r.read<String>('value'),
      };
      final expected = {'date_style': 'dayFirst', 'week_start': 'monday'};
      expect(await values(dbB), expected);
      expect(await values(a.db), expected);
      expect(
        (await storeB.settledAutomatically(0)).single.resolution,
        'auto_merged',
      );
    });

    test('an account deleted on one device while a transaction on the '
        'other uses it is archived everywhere, not deleted', () async {
      final spare = await a.accountsRepo.create(
        profileId: a.profile,
        name: 'spare',
        kind: AccountKind.cash,
        currency: Currencies.php,
      );
      await syncA.syncNow();
      await syncB.syncNow();
      // B deletes it; A, not knowing, records a payment from it.
      await edit(dbB, 'accounts', spare, 'deleted_at = 1', at: 1);
      await a.service.record(
        a.profile,
        ExpenseDraft(
          accountId: spare,
          lines: [CategoryLine(a.cat['food']!, php(100))],
          occurredOn: day,
        ),
      );
      await syncA.syncNow(); // the payment
      await syncB.syncNow(); // the deletion, then the payment arrives
      await syncA.syncNow(); // the deletion arrives: archived, sent back
      await syncB.syncNow();

      for (final db in [a.db, dbB]) {
        final r = await row(db, 'accounts', spare);
        expect((r['deleted_at'], r['is_archived']), (null, 1));
      }
      expect(await rows(dbB, 'accounts'), await rows(a.db, 'accounts'));
      expect(await storeA.openIssues(), isEmpty);
    });

    test('a pulled record this device could not write is written once what '
        'it points at arrives', () async {
      final api = server.api(user);
      final account = server.record(user, 'account', a.acct['cash']!)!;
      final txn = server.record(user, 'transaction', expense)!;
      final newAccount = a.ids.newId();
      final newTxn = a.ids.newId();
      Map<String, Object?> change(
        String entity,
        String id,
        Map<String, Object?> payload,
      ) => {
        'change_id': a.ids.newId(),
        'entity': entity,
        'id': id,
        'op': 'upsert',
        'base_server_version': null,
        'payload': payload,
        'hlc': '1:0:x',
      };
      final txnPayload = jsonDecode(jsonEncode(txn['payload'])) as Map;
      // Another device's transaction, from an account not sent yet.
      await api.push(
        deviceId: newTxn,
        schemaVersion: 11,
        changes: [
          change('transaction', newTxn, {
            ...txnPayload.cast<String, Object?>(),
            'id': newTxn,
            'entries': [
              for (final e in txnPayload['entries'] as List)
                {
                  ...(e as Map).cast<String, Object?>(),
                  'id': a.ids.newId(),
                  if (e['account_id'] != null) 'account_id': newAccount,
                },
            ],
          }),
        ],
      );
      final first = await syncB.syncNow();
      expect(first.pulled.failed, 1);
      expect((await theIssue(dbB)).kind, 'apply_failed');

      await api.push(
        deviceId: newAccount,
        schemaVersion: 11,
        changes: [
          change('account', newAccount, {
            ...(account['payload']! as Map).cast<String, Object?>(),
            'id': newAccount,
            'name': 'Late',
          }),
        ],
      );
      await syncB.syncNow();
      expect(await storeB.openIssues(), isEmpty);
      expect((await row(dbB, 'transactions', newTxn))['id'], newTxn);
      final settled = await dbB.select(dbB.syncConflictTable).getSingle();
      expect(settled.resolution, 'applied');
    });
  });

  group('merged field by field (M5.4c, ADR-049)', () {
    String food() => a.cat['food']!;

    Future<void> syncAll() async {
      await syncA.syncNow();
      final report = await syncB.syncNow();
      expect(report.pushed.conflicts, 1);
      await syncA.syncNow();
    }

    test('different fields of a category: both devices keep both changes, '
        'and it is logged as combined', () async {
      await edit(a.db, 'categories', food(), "name = 'Meals'", at: 2);
      await edit(dbB, 'categories', food(), 'color = 255', at: 1);
      await syncAll();

      for (final db in [a.db, dbB]) {
        final r = await row(db, 'categories', food());
        expect((r['name'], r['color']), ('Meals', 255));
      }
      expect(await storeB.openIssues(), isEmpty);
      final settled = (await storeB.settledAutomatically(0)).single;
      expect(settled.resolution, 'auto_merged');
      expect(
        jsonDecode(settled.localPayload!),
        allOf(containsPair('name', 'Meals'), containsPair('color', 255)),
        reason: 'the log keeps the combined record',
      );
      expect(await rows(dbB, 'categories'), await rows(a.db, 'categories'));
    });

    test('a field changed on both takes the later edit; the others still '
        'combine', () async {
      await edit(
        a.db,
        'categories',
        food(),
        "name = 'Meals', icon = 'restaurant'",
        at: 1,
      );
      await edit(dbB, 'categories', food(), "name = 'Dining'", at: 2);
      await syncAll();

      for (final db in [a.db, dbB]) {
        final r = await row(db, 'categories', food());
        expect((r['name'], r['icon']), ('Dining', 'restaurant'));
      }
      expect(await rows(dbB, 'categories'), await rows(a.db, 'categories'));
    });

    test('without a last agreed version the later whole record wins, as '
        'before', () async {
      await dbB.customStatement('DELETE FROM sync_base');
      await edit(a.db, 'categories', food(), "name = 'Meals'", at: 2);
      await edit(dbB, 'categories', food(), 'color = 255', at: 1);
      await syncAll();

      final r = await row(dbB, 'categories', food());
      expect((r['name'], r['color']), ('Meals', null));
      expect(
        (await storeB.settledAutomatically(0)).single.resolution,
        'auto_theirs',
      );
    });

    test('the last agreed version is saved by applied pushes and pulls, '
        'only for records that settle by themselves, and forgotten with a '
        'deletion', () async {
      expect(
        await storeA.agreedVersion(SyncEntity.category, food()),
        containsPair('name', 'food'),
        reason: 'pushed',
      );
      expect(
        await storeB.agreedVersion(SyncEntity.category, food()),
        containsPair('name', 'food'),
        reason: 'pulled',
      );
      expect(
        await storeB.agreedVersion(SyncEntity.transaction, expense),
        isNull,
        reason: 'money waits for the user, never merged',
      );
      final rewards = a.cat['rewards']!;
      await edit(a.db, 'categories', rewards, 'deleted_at = 1', at: 1);
      await syncA.syncNow();
      await syncB.syncNow();
      expect(await storeA.agreedVersion(SyncEntity.category, rewards), isNull);
      expect(await storeB.agreedVersion(SyncEntity.category, rewards), isNull);

      await edit(a.db, 'categories', food(), "name = 'Meals'", at: 2);
      await syncA.syncNow();
      await syncB.syncNow();
      expect(
        await storeB.agreedVersion(SyncEntity.category, food()),
        containsPair('name', 'Meals'),
        reason: 'moves with each version',
      );
    });

    test('budget lines combine line by line', () async {
      for (final (category, limit) in [('food', 800000), ('shopping', 50000)]) {
        await a.budgets.setLimit(
          profileId: a.profile,
          categoryId: a.cat[category]!,
          limit: php(limit),
          today: day,
        );
      }
      await syncA.syncNow();
      await syncB.syncNow();
      Future<String> line(String category) async =>
          (await dbB
                  .customSelect(
                    'SELECT id FROM budget_lines WHERE category_id = ?',
                    variables: [Variable(a.cat[category]!)],
                  )
                  .getSingle())
              .read<String>('id');
      final foodLine = await line('food');
      final shopLine = await line('shopping');

      await edit(a.db, 'budget_lines', foodLine, 'limit_minor = 900000', at: 1);
      await edit(dbB, 'budget_lines', shopLine, 'limit_minor = 30000', at: 2);
      await syncAll();

      for (final db in [a.db, dbB]) {
        expect(
          (await row(db, 'budget_lines', foodLine))['limit_minor'],
          900000,
        );
        expect((await row(db, 'budget_lines', shopLine))['limit_minor'], 30000);
      }
      expect(
        (await storeB.settledAutomatically(0)).single.resolution,
        'auto_merged',
      );
      expect(await rows(dbB, 'budget_lines'), await rows(a.db, 'budget_lines'));
    });

    test('a combined record a local rule refuses falls back to the whole '
        'record rule', () async {
      await a.budgets.setLimit(
        profileId: a.profile,
        categoryId: food(),
        limit: php(800000),
        today: day,
      );
      await syncA.syncNow();
      await syncB.syncNow();
      final budget =
          (await dbB.customSelect('SELECT id FROM budgets').getSingle())
              .read<String>('id');
      // Both devices give groceries a limit: two lines for one category,
      // which a budget cannot hold.
      Future<void> addLine(CentsyDatabase db, String id, int at) =>
          db.customStatement(
            'INSERT INTO budget_lines (id, created_at, updated_at, budget_id, '
            'category_id, limit_minor) VALUES (?, ?, ?, ?, ?, 1000)',
            [id, at, at, budget, a.cat['groceries']!],
          );
      await addLine(a.db, a.ids.newId(), a.clock.millis + 1000001);
      await addLine(
        dbB,
        '0190bbbb-0000-7000-8000-000000000009',
        a.clock.millis + 1000002,
      );
      await edit(dbB, 'budgets', budget, "name = 'Later'", at: 3);
      await syncA.syncNow();
      final report = await syncB.syncNow();
      expect(report.pushed.conflicts, 1);

      expect(await storeB.openIssues(), isEmpty);
      expect(
        (await storeB.settledAutomatically(0)).single.resolution,
        'auto_mine',
        reason: "this device's edit is later",
      );
    });
  });

  group('the user chooses', () {
    test('a transaction is held for review with its choices', () async {
      final issue = await transactionConflict();
      expect(issue.localHlc, isNotNull);
      expect(issue.remoteHlc, isNotNull);
      expect(SyncStore.choicesFor(issue), {
        SyncChoice.keepMine,
        SyncChoice.keepTheirs,
        SyncChoice.keepBoth,
      });
      await syncB.syncNow();
      expect(await storeB.openIssues(), hasLength(1), reason: 'never alone');
    });

    test('keep mine: this device\'s version goes to the server and the '
        'other device', () async {
      final issue = await transactionConflict();
      expect(await storeB.resolve(issue.id, SyncChoice.keepMine), isNull);
      await syncB.syncNow();
      await syncA.syncNow();
      expect((await row(a.db, 'transactions', expense))['memo'], 'from B');
      expect(await dbB.select(dbB.syncOutboxTable).get(), isEmpty);
      expect(await rows(dbB, 'transactions'), await rows(a.db, 'transactions'));
      expect(
        await rows(dbB, 'ledger_entries'),
        await rows(a.db, 'ledger_entries'),
      );
    });

    test('keep theirs: the server version replaces this device\'s, nothing '
        'is sent', () async {
      final issue = await transactionConflict();
      await storeB.resolve(issue.id, SyncChoice.keepTheirs);
      expect((await row(dbB, 'transactions', expense))['memo'], 'from A');
      expect(await dbB.select(dbB.syncOutboxTable).get(), isEmpty);
      final calls = server.pushCalls;
      await syncB.syncNow();
      expect(server.pushCalls, calls);
      expect(await rows(dbB, 'transactions'), await rows(a.db, 'transactions'));
      expect(
        (await dbB.select(dbB.syncConflictTable).getSingle()).resolution,
        'theirs',
      );
    });

    test('keep both: the server version stays and this device\'s becomes a '
        'new transaction, on every device', () async {
      final issue = await transactionConflict();
      final copy = await storeB.resolve(issue.id, SyncChoice.keepBoth);
      expect(copy, isNot(expense));
      expect((await row(dbB, 'transactions', expense))['memo'], 'from A');
      final mine = await row(dbB, 'transactions', copy!);
      expect(
        (mine['memo'], mine['payee'], mine['server_version']),
        ('from B', 'Market', null),
      );
      final entries = await (dbB.select(
        dbB.ledgerEntryTable,
      )..where((e) => e.transactionId.equals(copy))).get();
      expect(entries, hasLength(2));
      expect(entries.map((e) => e.clearStatus.name).toSet(), {'uncleared'});
      await syncB.syncNow();
      await syncA.syncNow();
      expect((await row(a.db, 'transactions', copy))['memo'], 'from B');
      expect(await rows(dbB, 'transactions'), await rows(a.db, 'transactions'));
      expect(
        await rows(dbB, 'ledger_entries'),
        await rows(a.db, 'ledger_entries'),
      );
    });

    test('deleted on one device, edited on the other: keep mine brings it '
        'back everywhere', () async {
      await a.service.delete(a.profile, expense);
      await edit(dbB, 'transactions', expense, "memo = 'still here'", at: 2);
      await syncA.syncNow();
      await syncB.syncNow();
      final issue = await theIssue(dbB);
      expect((issue.remoteDeleted, issue.remotePayload), (true, null));
      expect(SyncStore.choicesFor(issue), contains(SyncChoice.keepTheirs));

      await storeB.resolve(issue.id, SyncChoice.keepMine);
      await syncB.syncNow();
      await syncA.syncNow();
      final back = await row(a.db, 'transactions', expense);
      expect((back['deleted_at'], back['memo']), (null, 'still here'));
    });

    test('deleted on one device, edited on the other: keep theirs deletes '
        'it here', () async {
      await a.service.delete(a.profile, expense);
      await edit(dbB, 'transactions', expense, "memo = 'still here'", at: 2);
      await syncA.syncNow();
      await syncB.syncNow();
      await storeB.resolve((await theIssue(dbB)).id, SyncChoice.keepTheirs);
      expect(
        (await row(dbB, 'transactions', expense))['deleted_at'],
        isNotNull,
      );
      final live = await (dbB.select(
        dbB.ledgerEntryTable,
      )..where((e) => e.transactionId.equals(expense))).get();
      expect(live.every((e) => !e.isLive), isTrue);
    });

    test('a lost answer: the server copy is pulled again, so it can be '
        'chosen', () async {
      await edit(a.db, 'transactions', expense, "memo = 'from A'", at: 1);
      await edit(dbB, 'transactions', expense, "memo = 'from B'", at: 2);
      await syncA.syncNow();
      server.loseNextAnswer = true;
      await expectLater(syncB.syncNow(), throwsA(isA<SyncFailure>()));
      // A pull without a push moves the cursor past A's version.
      final page = await server
          .api(user)
          .pull(since: await storeB.pullCursor());
      await storeB.applyPulled(page.records, nextCursor: page.nextCursor);

      await syncB.syncNow(); // duplicate answer: no server copy in it
      final issue = await theIssue(dbB);
      expect((jsonDecode(issue.remotePayload!) as Map)['memo'], 'from A');
      expect(SyncStore.choicesFor(issue), contains(SyncChoice.keepTheirs));
    });

    test('a refused change: dismiss stops showing it; retry sends it again; '
        'a fixed edit settles it', () async {
      final line =
          await (a.db.select(a.db.ledgerEntryTable)..where(
                (e) =>
                    e.transactionId.equals(expense) & e.categoryId.isNotNull(),
              ))
              .getSingle();
      Future<void> nudge(int by) => a.db.customStatement(
        'UPDATE ledger_entries SET amount_minor = amount_minor + ? '
        'WHERE id = ?',
        [by, line.id],
      );
      await nudge(1);
      await syncA.syncNow();
      var issue = await theIssue(a.db);
      expect(SyncStore.choicesFor(issue), {
        SyncChoice.retry,
        SyncChoice.dismiss,
      });

      await storeA.resolve(issue.id, SyncChoice.retry);
      expect((await syncA.syncNow()).pushed.rejected, 1, reason: 'still bad');
      issue = await theIssue(a.db);

      await storeA.resolve(issue.id, SyncChoice.dismiss);
      expect(await storeA.openIssues(), isEmpty);
      expect(await a.db.select(a.db.syncOutboxTable).get(), isEmpty);

      await nudge(-1); // fixed: captured again and applied
      expect((await syncA.syncNow()).pushed.applied, 1);
      expect(await storeA.openIssues(), isEmpty);
    });

    test('a choice the item does not allow is refused and changes '
        'nothing', () async {
      final issue = await transactionConflict();
      await expectLater(
        storeB.resolve(issue.id, SyncChoice.retry),
        throwsStateError,
      );
      await expectLater(
        storeB.resolve(
          '0190aaaa-0000-7000-8000-00000000dead',
          SyncChoice.keepMine,
        ),
        throwsStateError,
      );
      await storeB.resolve(issue.id, SyncChoice.keepTheirs);
      await expectLater(
        storeB.resolve(issue.id, SyncChoice.keepMine),
        throwsStateError,
        reason: 'already resolved',
      );
    });
  });
}
