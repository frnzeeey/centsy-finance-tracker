@Tags(['cloud'])
library;

import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:centsy_finance_tracker/features/sync/application/guest_migration_service.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_service.dart';
import 'package:centsy_finance_tracker/features/sync/data/migration_builder.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_api.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_digest.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../support/fake_key_store.dart';
import '../support/ledger_harness.dart';
import 'cloud_support.dart';

/// Rows of the sync test matrix (CLOUD_SYNC_ARCHITECTURE §10, M5.8a)
/// through the local Supabase with real sign-in tokens: what the real
/// API, its JSON and its answers change. The full matrix runs against
/// the server's rules in memory in test/features/sync/sync_matrix_test.dart;
/// pruned tombstones (`resync_required`) are tested in the database
/// (supabase/tests/sync_server_test.sql).
///
/// Run as `test/cloud/auth_live_test.dart` says.
void main() {
  final cloud = Cloud.fromEnvironment();

  setUpAll(Cloud.useRealNetwork);
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final now = DateTime.now().millisecondsSinceEpoch;
  const twoDays = 2 * Duration.millisecondsPerDay;

  /// One device on the signed-in account, through [api].
  SyncService service(LedgerHarness h, SyncApi api, String user) => SyncService(
    SyncStore(h.db, clock: h.clock, ids: h.ids),
    api,
    currentUserId: () => user,
    pageSize: 50,
  );

  /// An empty device that takes the account's data.
  Future<LedgerHarness> join(
    SyncApi api,
    String user, {
    int? millis,
    CentsyDatabase? into,
  }) async {
    final db =
        into ??
        CentsyDatabase(NativeDatabase.memory(setup: configureConnection));
    final clock = FixedClock(millis ?? now);
    final store = SyncStore(
      db,
      clock: clock,
      ids: UuidV7Generator(clock: clock),
    );
    await store.link(user);
    final r = await SyncService(
      store,
      api,
      currentUserId: () => user,
    ).syncNow();
    expect(r.pulled.failed, 0);
    return LedgerHarness.attach(db, clock);
  }

  /// What two devices must agree on (as sync_matrix_test.dart): deleted
  /// records only as deleted, postings of live transactions.
  Future<Map<String, Object?>> shared(CentsyDatabase db) async => {
    for (final t in [
      'profiles',
      'accounts',
      'categories',
      'transactions',
      'ledger_entries',
      'budgets',
      'budget_lines',
      'savings_goals',
      'goal_allocations',
    ])
      t: [
        for (final r
            in await db
                .customSelect(
                  t == 'ledger_entries'
                      ? 'SELECT e.* FROM ledger_entries e JOIN transactions t '
                            'ON t.id = e.transaction_id '
                            'WHERE t.deleted_at IS NULL ORDER BY e.id'
                      : 'SELECT * FROM $t ORDER BY id',
                )
                .get())
          r.data['deleted_at'] != null
              ? {'id': r.data['id'], 'deleted': true}
              : ({...r.data}..remove('version')),
      ],
  };

  Future<void> expectSame(LedgerHarness x, LedgerHarness y) async {
    expect(await shared(y.db), await shared(x.db));
    for (final h in [x, y]) {
      expect(await h.count('sync_outbox'), 0);
      expect(await h.count('sync_conflicts', 'resolved_at IS NULL'), 0);
    }
  }

  Future<String> expense(LedgerHarness h, int minor, {String? payee}) =>
      h.service.record(
        h.profile,
        ExpenseDraft(
          accountId: h.acct['cash']!,
          lines: [CategoryLine(h.cat['food']!, php(minor))],
          occurredOn: day,
          payee: payee,
        ),
      );

  Future<void> editExpense(
    LedgerHarness h,
    String id,
    int minor, {
    String? payee,
  }) => h.service.edit(
    h.profile,
    id,
    ExpenseDraft(
      accountId: h.acct['cash']!,
      lines: [CategoryLine(h.cat['food']!, php(minor))],
      occurredOn: day,
      payee: payee,
    ),
  );

  test('integrity digests (M5.8b): the real server\'s digest equals this '
      'device\'s, kind by kind and balance by balance, with records left out '
      'on request; a device whose cursor is ahead of the server resyncs in '
      'full from it', () async {
    final auth = await cloud.signIn(Cloud.newEmail('m58b-digest'));
    final user = auth.account!.userId;
    final api = SupabaseSyncApi(cloud.config!, auth.accessToken);
    final a = await LedgerHarness.create(millis: now);
    addTearDown(a.close);
    final p = a.profile;
    final kept = await expense(a, 1234, payee: 'Kept');
    final gone = await expense(a, 99, payee: 'Gone');
    await a.service.record(
      p,
      IncomeDraft(
        accountId: a.acct['bpi']!,
        lines: [CategoryLine(a.cat['salary']!, php(5000000))],
        occurredOn: day,
      ),
    );
    await a.budgets.setLimit(
      profileId: p,
      categoryId: a.cat['food']!,
      limit: php(800000),
      today: day,
    );
    final goal = await a.goals.create(
      profileId: p,
      name: 'Trip',
      target: php(3000000),
      mode: GoalMode.allocations,
    );
    await a.goals.allocate(
      profileId: p,
      goalId: goal,
      amount: php(100000),
      on: day,
    );
    await a.debtService.create(
      profileId: p,
      direction: DebtDirection.owedToMe,
      counterparty: 'Juan',
      amount: php(200000),
      occurredOn: day,
      viaAccountId: a.acct['cash'],
    );
    final store = SyncStore(a.db, clock: a.clock, ids: a.ids);
    final sync = service(a, api, user);
    expect((await sync.turnOn(p)).integrity, IntegrityResult.ok);
    await a.service.delete(p, gone);
    await sync.syncNow();

    final local = await store.localDigest();
    expect(local.exclude, isEmpty);
    final server = await api.digest();
    for (final e in SyncEntity.values) {
      expect(
        local.digest.entities[e.wire],
        server.entities[e.wire] ?? DigestPart.empty,
        reason: e.wire,
      );
    }
    expect(
      server.entities['transaction']!.count,
      3,
      reason: 'kept, income, debt',
    );
    expect(local.digest.balances, server.balances);
    expect(server.balances.length, greaterThan(2));
    expect(server.feedVersion, local.cursor);
    expect(server.prunedThrough, 0);
    final without = await api.digest(exclude: [('transaction', kept)]);
    expect(
      without.entities['transaction']!.count,
      server.entities['transaction']!.count - 1,
    );

    // The server never handed out this cursor (as after a server restore).
    await a.db.customStatement(
      "UPDATE sync_state SET value = '999999' WHERE \"key\" = 'pull_cursor'",
    );
    final resynced = await sync.syncNow();
    expect(resynced.resync, isNotNull);
    expect(resynced.resync!.deleted, 0);
    expect(resynced.resync!.written, 0, reason: 'everything was the same');
    expect(resynced.integrity, IntegrityResult.ok);
    expect(await store.pullCursor(), server.feedVersion);
  }, skip: cloud.skip);

  test('interrupted push, the same batch again, and a pull cut between '
      'pages', () async {
    final auth = await cloud.signIn(Cloud.newEmail('m58-cut'));
    final user = auth.account!.userId;
    final api = _FlakyApi(SupabaseSyncApi(cloud.config!, auth.accessToken));

    final a = await LedgerHarness.create(millis: now);
    addTearDown(a.close);
    for (var i = 1; i <= 230; i++) {
      await expense(a, 100 * i, payee: 'Shop $i');
    }
    // The second batch is applied, its answer lost: the app was killed.
    api.loseAnswerOfPush = 2;
    await expectLater(
      service(a, api, user).turnOn(a.profile),
      throwsA(isA<SyncFailure>()),
    );
    final answered = api.answered.length;
    final before = api.sent.toList();
    expect(before.length, greaterThan(230));
    expect(answered, 200);

    // The next start sends the same changes again: answered as
    // duplicates, each with its first version.
    final restart = await service(a, api, user).syncNow();
    expect(restart.pushed.rejected, 0);
    expect(
      api.sent.sublist(before.length, before.length + before.length - 200),
      before.sublist(200),
      reason: 'the lost batch, resent as it was',
    );
    final again = api.answered.sublist(answered);
    expect(again.map((r) => r.status).toSet(), {'duplicate'});

    // Another device's pull is cut on its third page: nothing of it is
    // written; the next sync gets everything.
    final dbB = CentsyDatabase(
      NativeDatabase.memory(setup: configureConnection),
    );
    addTearDown(dbB.close);
    final storeB = SyncStore(
      dbB,
      clock: FixedClock(now),
      ids: UuidV7Generator(),
    );
    await storeB.link(user);
    final apiB = _FlakyApi(SupabaseSyncApi(cloud.config!, auth.accessToken))
      ..dropPull = 3;
    final syncB = SyncService(
      storeB,
      apiB,
      currentUserId: () => user,
      pageSize: 50,
    );
    await expectLater(syncB.syncNow(), throwsA(isA<SyncFailure>()));
    expect(await dbB.select(dbB.transactionTable).get(), isEmpty);
    expect(await storeB.pullCursor(), 0);
    expect((await syncB.syncNow()).pulled.failed, 0);
    await expectSame(a, await LedgerHarness.attach(dbB, FixedClock(now)));
  }, skip: cloud.skip);

  test('clock skew of ±2 days: the device behind changes what the device '
      'ahead made; a transaction edited on both is held', () async {
    final auth = await cloud.signIn(Cloud.newEmail('m58-skew'));
    final user = auth.account!.userId;
    final api = SupabaseSyncApi(cloud.config!, auth.accessToken);

    final ahead = await LedgerHarness.create(millis: now + twoDays);
    addTearDown(ahead.close);
    final id = await expense(ahead, 25000);
    await ahead.budgets.setLimit(
      profileId: ahead.profile,
      categoryId: ahead.cat['food']!,
      limit: php(800000),
      today: day,
    );
    final goal = await ahead.goals.create(
      profileId: ahead.profile,
      name: 'Trip',
      target: php(3000000),
      mode: GoalMode.allocations,
    );
    final syncAhead = service(ahead, api, user);
    await syncAhead.turnOn(ahead.profile);

    final behind = await join(api, user, millis: now - twoDays);
    addTearDown(behind.close);
    final syncBehind = service(behind, api, user);
    await behind.budgets.setLimit(
      profileId: behind.profile,
      categoryId: behind.cat['food']!,
      limit: php(900000),
      today: day,
    );
    await behind.goals.update(
      profileId: behind.profile,
      id: goal,
      name: 'Japan',
      target: php(4000000),
    );
    await behind.profiles.setBaseCurrency(behind.profile, Currencies.usd);
    expect((await syncBehind.syncNow()).pushed.rejected, 0);
    await syncAhead.syncNow();
    await expectSame(ahead, behind);

    behind.clock.advance(const Duration(hours: 1));
    await editExpense(behind, id, 40000, payee: 'Behind');
    await editExpense(ahead, id, 30000, payee: 'Ahead');
    await syncBehind.syncNow();
    expect((await syncAhead.syncNow()).pushed.conflicts, 1);
    final store = SyncStore(ahead.db, clock: ahead.clock, ids: ahead.ids);
    final issue = (await store.openIssues()).single;
    await store.resolve(issue.id, SyncChoice.keepBoth);
    for (var i = 0; i < 2; i++) {
      await syncAhead.syncNow();
      await syncBehind.syncNow();
    }
    await expectSame(ahead, behind);
    expect(await behind.ledger('cash'), -70000);
  }, skip: cloud.skip);

  test('restored from an older backup: changes the backup had queued come '
      'back from the server as its own and settle; reinstalled: a new '
      "install takes the account's data", () async {
    final auth = await cloud.signIn(Cloud.newEmail('m58-restore'));
    final user = auth.account!.userId;
    final api = SupabaseSyncApi(cloud.config!, auth.accessToken);
    final dir = Directory.systemTemp.createTempSync('centsy_live_');
    final file = File(p.join(dir.path, 'centsy.db'));
    final backup = File(p.join(dir.path, 'backup.db'));
    final keys = FakeKeyStore();

    final a = await LedgerHarness.create(millis: now);
    addTearDown(a.close);
    final id = await expense(a, 25000);
    final syncA = service(a, api, user);
    await syncA.turnOn(a.profile);

    var b = await join(api, user, into: await CentsyDatabase.open(file, keys));
    Future<LedgerHarness> reopen() async {
      final clock = FixedClock(b.clock.millis + 60000);
      await b.close();
      return LedgerHarness.attach(await CentsyDatabase.open(file, keys), clock);
    }

    addTearDown(() async {
      await b.close();
      dir.deleteSync(recursive: true);
    });

    // An edit is queued on B, then B's backup is taken.
    b.clock.advance(const Duration(minutes: 1));
    await editExpense(b, id, 26000, payee: 'Queued');
    await b.close();
    file.copySync(backup.path);
    b = await reopen();
    await service(b, api, user).syncNow();
    final later = await expense(a, 9000, payee: 'Later');
    await syncA.syncNow();
    await service(b, api, user).syncNow();

    // Restored: the server answers the queued edit as a conflict with its
    // own copy (through Postgres JSON), which settles by itself.
    await b.close();
    backup.copySync(file.path);
    b = await reopen();
    for (var i = 0; i < 2; i++) {
      await service(b, api, user).syncNow();
      await syncA.syncNow();
    }
    await expectSame(a, b);
    expect(
      await b.count('transactions', "id = '$later'"),
      1,
      reason: 'caught up',
    );
    expect(await a.ledger('cash'), -26000 - 9000);

    // Reinstalled: a fresh install signs in and takes the account's data.
    final fresh = await LedgerHarness.create(millis: now + 3600000);
    addTearDown(fresh.close);
    await expectLater(
      service(fresh, api, user).turnOn(fresh.profile),
      throwsA(
        isA<SyncFailure>().having(
          (f) => f.problem,
          'problem',
          SyncProblem.cloudHasOtherData,
        ),
      ),
    );
    final look = await GuestMigrationService(
      db: fresh.db,
      api: api,
      currentUserId: () => user,
      databaseFile: File('unused.db'),
      keyStore: FakeKeyStore(),
      clock: fresh.clock,
      ids: fresh.ids,
    ).look();
    final target = CentsyDatabase(
      NativeDatabase.memory(setup: configureConnection),
    );
    addTearDown(target.close);
    await MigrationBuilder(
      source: fresh.db,
      target: target,
      clock: fresh.clock,
      ids: fresh.ids,
    ).fillFromCloud(look, user);
    await expectSame(a, await LedgerHarness.attach(target, fresh.clock));
  }, skip: cloud.skip);
}

/// The real API, with an answer lost or a pull cut on purpose (the app
/// killed, or the connection dropped), recording what crossed.
final class _FlakyApi implements SyncApi {
  _FlakyApi(this._real);

  final SyncApi _real;
  int? loseAnswerOfPush;
  int? dropPull;
  var _pushes = 0;
  var _pulls = 0;

  /// Change ids sent, in order, repeats included.
  final sent = <String>[];

  /// Answers that arrived (a lost answer's are not here).
  final answered = <PushResult>[];

  @override
  Future<List<PushResult>> push({
    required String deviceId,
    required int schemaVersion,
    required List<Map<String, Object?>> changes,
  }) async {
    _pushes++;
    sent.addAll([for (final c in changes) c['change_id']! as String]);
    final results = await _real.push(
      deviceId: deviceId,
      schemaVersion: schemaVersion,
      changes: changes,
    );
    if (_pushes == loseAnswerOfPush) {
      throw const SyncFailure(SyncProblem.offline, 'answer lost');
    }
    answered.addAll(results);
    return results;
  }

  @override
  Future<PullPage> pull({required int since, int pageSize = 500}) {
    _pulls++;
    if (_pulls == dropPull) {
      throw const SyncFailure(SyncProblem.offline, 'cut between pages');
    }
    return _real.pull(since: since, pageSize: pageSize);
  }

  @override
  Future<SyncDigest> digest({List<(String, String)> exclude = const []}) =>
      _real.digest(exclude: exclude);
}
