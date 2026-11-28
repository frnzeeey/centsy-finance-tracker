import 'dart:convert';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_service.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_digest.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_sync_server.dart';
import '../../support/ledger_harness.dart';

/// The full resync and the integrity digests (M5.8b, ADR-054;
/// CLOUD_SYNC_ARCHITECTURE §6, §8) against the server's rules in memory.
/// Device A (a full ledger) syncs; device B joins the same account. The
/// whole matrix, a full resync after being offline longer than retention
/// and a server restored to an older state included, is in
/// sync_matrix_test.dart; the real server in test/cloud.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  const user = '0190aaaa-0000-7000-8000-000000000001';

  late FakeSyncServer server;
  late LedgerHarness a;
  late SyncStore storeA;
  late SyncService syncA;
  final others = <LedgerHarness>[];

  setUp(() async {
    server = FakeSyncServer();
    a = await LedgerHarness.create();
    storeA = SyncStore(a.db, clock: a.clock, ids: a.ids);
    syncA = SyncService(storeA, server.api(user), currentUserId: () => user);
  });

  tearDown(() async {
    await a.close();
    for (final h in others) {
      await h.close();
    }
    others.clear();
  });

  /// Device B, joined to the account: its ledger, store and service.
  Future<(LedgerHarness, SyncStore, SyncService)> joinB() async {
    final db = CentsyDatabase(
      NativeDatabase.memory(setup: configureConnection),
    );
    final clock = FixedClock(a.clock.millis + 5000);
    final store = SyncStore(
      db,
      clock: clock,
      ids: UuidV7Generator(clock: clock),
    );
    await store.link(user);
    final service = SyncService(
      store,
      server.api(user),
      currentUserId: () => user,
    );
    await service.syncNow();
    final h = await LedgerHarness.attach(db, clock);
    others.add(h);
    return (h, store, service);
  }

  Future<String> expense(LedgerHarness h, int minor, {String? account}) =>
      h.service.record(
        h.profile,
        ExpenseDraft(
          accountId: h.acct[account ?? 'cash']!,
          lines: [CategoryLine(h.cat['food']!, php(minor))],
          occurredOn: day,
          payee: 'Market',
        ),
      );

  /// A write no app path makes (a fault): not captured, not sent.
  Future<void> fault(
    CentsyDatabase db,
    String sql, [
    List<Object?> args = const [],
  ]) async {
    await db.customStatement(
      "INSERT INTO sync_state (\"key\", value) VALUES ('applying_remote', '1')",
    );
    await db.customStatement(sql, args);
    await db.customStatement(
      "DELETE FROM sync_state WHERE \"key\" = 'applying_remote'",
    );
  }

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

  /// An edit made here, as the app does (captured and sent).
  Future<void> edit(LedgerHarness h, String table, String id, String set) =>
      h.db.customStatement(
        'UPDATE $table SET $set, updated_at = max(updated_at, ?) WHERE id = ?',
        [h.clock.nowMillis(), id],
      );

  group('digests', () {
    test('a part is the md5 of the ids (lowercased) and versions, sorted '
        'by id, as the server makes it', () {
      expect(
        DigestPart.empty,
        const DigestPart(0, 'd41d8cd98f00b204e9800998ecf8427e'),
      );
      const x = '0190aaaa-0000-7000-8000-00000000000b';
      const y = '0190AAAA-0000-7000-8000-00000000000A';
      expect(
        DigestPart.of([(x, 7), (y, 12)]),
        DigestPart.of([(y.toLowerCase(), 12), (x, 7)]),
      );
      // The value supabase/tests/sync_digest_test.sql pins for the server.
      expect(
        DigestPart.of([
          ('01900000-0000-7000-8000-000000000002', 4),
          ('01900000-0000-7000-8000-000000000001', 1),
        ]),
        const DigestPart(2, '18b8b4082bea94434402a6e2537f44f8'),
      );
      expect(DigestPart.of([(x, 7)]).count, 1);
      expect(DigestPart.of([(x, 7)]), isNot(DigestPart.of([(x, 8)])));
    });

    test('the server answer is read; comparing names the differing kinds and '
        'counts the differing balances, kinds this app does not sync '
        'aside', () {
      final server = SyncDigest.fromJson({
        'feed_version': 41,
        'pruned_through': 3,
        'entities': {
          'account': {'count': 2, 'hash': 'aa'},
          'device': {'count': 1, 'hash': 'dd'},
        },
        'balances': [
          {
            'account_id': 'A',
            'currency_code': 'PHP',
            'balance_minor': '-9223372036854775808',
          },
          {'account_id': 'b', 'currency_code': 'USD', 'balance_minor': '5'},
        ],
      });
      expect(server.feedVersion, 41);
      expect(server.prunedThrough, 3);
      expect(server.balances['a:PHP'], '-9223372036854775808');
      final local = SyncDigest(
        entities: {
          'account': const DigestPart(2, 'aa'),
          'category': const DigestPart(1, 'cc'),
        },
        balances: {'a:PHP': '-9223372036854775808', 'b:USD': '6'},
      );
      final d = compareDigests(
        local,
        server,
        kinds: const ['account', 'category'],
      );
      expect(d.entities, {'category'});
      expect(d.balances, 1);
      expect(d.none, isFalse);
      expect(
        compareDigests(local, local, kinds: const ['account']).none,
        isTrue,
      );
    });
  });

  group('the integrity check', () {
    test('runs after the first sync, then a week later, not before', () async {
      await syncA.turnOn(a.profile);
      expect(server.digestCalls, 1);
      final status = await storeA.integrityStatus();
      expect(status!.result, IntegrityResult.ok);
      expect(status.checkedAt, a.clock.nowMillis());
      expect((await storeA.counts()).integrity?.result, IntegrityResult.ok);

      a.clock.advance(const Duration(days: 6));
      expect((await syncA.syncNow()).integrity, isNull);
      expect(server.digestCalls, 1);
      a.clock.advance(const Duration(days: 1));
      expect((await syncA.syncNow()).integrity, IntegrityResult.ok);
      expect(server.digestCalls, 2);
      expect((await syncA.checkNow()).integrity, IntegrityResult.ok);
      expect(server.digestCalls, 3, reason: 'on demand, whatever the date');
    });

    test('records waiting to be sent or for the user are left out on both '
        'sides', () async {
      await syncA.turnOn(a.profile);
      final (b, _, syncB) = await joinB();
      final tx = await expense(a, 1500);
      await syncA.syncNow();
      await syncB.syncNow();
      // The same transaction changed on both: held on A.
      await edit(b, 'transactions', tx, "memo = 'B'");
      await syncB.syncNow();
      await edit(a, 'transactions', tx, "memo = 'A'");
      await syncA.syncNow();
      expect(await storeA.openIssues(), hasLength(1));
      // And a change not sent yet.
      await edit(a, 'categories', a.cat['food']!, "name = 'Meals'");

      final local = await storeA.localDigest();
      expect(
        local.exclude,
        containsAll([('transaction', tx), ('category', a.cat['food']!)]),
      );
      final report = await syncA.checkNow();
      expect(report.integrity, IntegrityResult.ok);
      expect(server.lastExclude, contains(('transaction', tx)));
    });

    test('a posting moved here by a fault: the balances differ, transactions '
        'are pulled again, and the check says repaired', () async {
      final tx = await expense(a, 4200);
      await syncA.turnOn(a.profile);
      final cash = await a.ledger('cash');
      await fault(
        a.db,
        'UPDATE ledger_entries SET account_id = ? WHERE transaction_id = ? '
        'AND account_id IS NOT NULL',
        [a.acct['gcash'], tx],
      );
      expect(await a.ledger('cash'), isNot(cash));

      final report = await syncA.checkNow();
      expect(report.integrity, IntegrityResult.repaired);
      expect(report.resync, isNull);
      expect(await a.ledger('cash'), cash);
      final status = await storeA.integrityStatus();
      expect(status!.result, IntegrityResult.repaired);
      expect(status.entities, ['transaction']);
    });

    test('a record whose server version was lost here by a fault: the counts '
        'differ, that kind is pulled again, repaired', () async {
      await syncA.turnOn(a.profile);
      final food = a.cat['food']!;
      final version = (await row(a.db, 'categories', food))['server_version'];
      await fault(
        a.db,
        'UPDATE categories SET server_version = NULL WHERE id = ?',
        [food],
      );
      final report = await syncA.checkNow();
      expect(report.integrity, IntegrityResult.repaired);
      expect((await row(a.db, 'categories', food))['server_version'], version);
      expect((await storeA.integrityStatus())!.entities, ['category']);
    });

    test('a difference that stays is logged as a mismatch, names only, and '
        'makes a full resync; one that stays after it is not resynced '
        'again', () async {
      await syncA.turnOn(a.profile);
      server.digestFault = (d) => SyncDigest(
        feedVersion: d.feedVersion,
        prunedThrough: d.prunedThrough,
        entities: {...d.entities, 'account': const DigestPart(1, 'bad')},
        balances: d.balances,
      );
      final report = await syncA.checkNow();
      expect(report.integrity, IntegrityResult.mismatch);
      expect(report.resync, isNotNull);
      expect(await storeA.resyncRequired(), isFalse);
      final status = await storeA.integrityStatus();
      expect(status!.result, IntegrityResult.mismatch);
      expect(status.entities, ['account']);
      final stored = await a.db
          .customSelect(
            "SELECT value FROM sync_state WHERE \"key\" = 'integrity'",
          )
          .getSingle();
      expect(
        (jsonDecode(stored.read<String>('value')) as Map).keys,
        unorderedEquals(['checked_at', 'result', 'entities']),
      );

      // Not due again for a week: the next sync does not check.
      final calls = server.digestCalls;
      expect((await syncA.syncNow()).resync, isNull);
      expect(server.digestCalls, calls);
    });

    test('another device synced meanwhile: no conclusion, nothing '
        'recorded', () async {
      await syncA.turnOn(a.profile);
      final before = await storeA.integrityStatus();
      server.digestFault = (d) => SyncDigest(
        feedVersion: d.feedVersion + 1,
        prunedThrough: d.prunedThrough,
        entities: d.entities,
        balances: d.balances,
      );
      a.clock.advance(const Duration(minutes: 1));
      expect((await syncA.checkNow()).integrity, isNull);
      expect((await storeA.integrityStatus())!.checkedAt, before!.checkedAt);
    });
  });

  group('the full resync', () {
    test('a record changed here by a fault, at the version the server has, '
        'gets the server version back', () async {
      await syncA.turnOn(a.profile);
      final food = a.cat['food']!;
      await fault(a.db, "UPDATE categories SET name = 'Wrong' WHERE id = ?", [
        food,
      ]);
      server.resync = true;
      final report = await syncA.syncNow();
      expect(report.resync!.written, 1);
      expect((await row(a.db, 'categories', food))['name'], 'food');
      expect(await storeA.resyncRequired(), isFalse);
    });

    test(
      'an account deleted elsewhere (its tombstone dropped) that a '
      'transaction here posts to is archived and sent again as new',
      () async {
        await syncA.turnOn(a.profile);
        final (b, storeB, syncB) = await joinB();
        final gcash = a.acct['gcash']!;
        await edit(a, 'accounts', gcash, 'deleted_at = ${a.clock.nowMillis()}');
        await syncA.syncNow();
        server.pruneTombstones(user, through: server.lastVersion(user));
        // Meanwhile, offline, B posted to it.
        final tx = await expense(b, 700, account: 'gcash');

        final report = await syncB.syncNow();
        expect(report.resync, isNotNull);
        final account = await row(b.db, 'accounts', gcash);
        expect(account['deleted_at'], isNull);
        expect(account['is_archived'], 1);
        expect(account['server_version'], isNotNull, reason: 'sent as new');
        expect(server.record(user, 'account', gcash)!['op'], 'upsert');
        expect(server.record(user, 'transaction', tx), isNotNull);
        expect(await storeB.openIssues(), isEmpty);
      },
    );

    test('a record deleted on both, the server copy gone: forgotten, nothing '
        'sent and nothing held', () async {
      final tx = await expense(a, 900);
      await syncA.turnOn(a.profile);
      final (b, storeB, syncB) = await joinB();
      await a.service.delete(a.profile, tx);
      await syncA.syncNow();
      server.pruneTombstones(user, through: server.lastVersion(user));
      await b.service.delete(b.profile, tx);

      final report = await syncB.syncNow();
      expect(report.resync, isNotNull);
      expect(await storeB.openIssues(), isEmpty);
      final gone = await row(b.db, 'transactions', tx);
      expect(gone['deleted_at'], isNotNull);
      expect(gone['server_version'], isNull);
      expect(server.record(user, 'transaction', tx), isNull);
      expect((await b.db.select(b.db.syncOutboxTable).get()), isEmpty);
    });

    test('keep theirs on a record deleted elsewhere leaves it deleted with no '
        'server version; nothing is sent', () async {
      final tx = await expense(a, 900);
      await syncA.turnOn(a.profile);
      final (b, storeB, syncB) = await joinB();
      await a.service.delete(a.profile, tx);
      await syncA.syncNow();
      server.pruneTombstones(user, through: server.lastVersion(user));
      await edit(b, 'transactions', tx, "memo = 'kept?'");
      await syncB.syncNow();
      final [held] = await storeB.openIssues();
      expect(held.kind, 'conflict');
      expect(held.remoteDeleted, isTrue);

      await storeB.resolve(held.id, SyncChoice.keepTheirs);
      final gone = await row(b.db, 'transactions', tx);
      expect(gone['deleted_at'], isNotNull);
      expect(gone['server_version'], isNull);
      final pushes = server.pushCalls;
      await syncB.syncNow();
      expect(server.pushCalls, pushes, reason: 'nothing to send');
      expect(await storeB.openIssues(), isEmpty);
    });
  });
}
