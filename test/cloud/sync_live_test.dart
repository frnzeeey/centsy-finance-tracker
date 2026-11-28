@Tags(['cloud'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/database_key_store.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:centsy_finance_tracker/features/sync/application/guest_migration_service.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_service.dart';
import 'package:centsy_finance_tracker/features/sync/data/migration_builder.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_api.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../support/ledger_harness.dart';
import 'cloud_support.dart';

/// The sync functions (M5.2, ADR-044) through the real API, with real
/// sign-in tokens: the calling contract the sync client (M5.3) relies on.
/// The rules themselves are tested in the database:
/// `supabase/tests/sync_server_test.sql` (`npx supabase test db`).
///
/// Run as `test/cloud/auth_live_test.dart` says.
void main() {
  final cloud = Cloud.fromEnvironment();

  setUpAll(Cloud.useRealNetwork);

  const device = '00000000-0000-4000-8000-0000000000d1';
  var serial = 0;
  String uuid() =>
      '01900000-0000-7000-8000-'
      '${(DateTime.now().microsecondsSinceEpoch % 1000000000).toString().padLeft(9, '0')}'
      '${(serial++ % 1000).toString().padLeft(3, '0')}';

  Map<String, Object?> transaction(String id, int amount) => {
    'id': id,
    'type': 'expense',
    'entries': [
      {'account_id': uuid(), 'amount_minor': -amount, 'currency_code': 'PHP'},
      {'category_id': uuid(), 'amount_minor': amount, 'currency_code': 'PHP'},
    ],
  };

  Map<String, Object?> change(String id, int? base, int amount) => {
    'change_id': uuid(),
    'entity': 'transaction',
    'id': id,
    'op': 'upsert',
    'base_server_version': base,
    'payload': transaction(id, amount),
    'hlc': '${DateTime.now().millisecondsSinceEpoch}:0:d1',
  };

  Object? decode(http.Response r) => jsonDecode(r.body);

  test('push, pull, conflicts and isolation through the API', () async {
    final ana = await cloud.signIn(Cloud.newEmail('m52-ana'));
    final ben = await cloud.signIn(Cloud.newEmail('m52-ben'));
    final anaToken = await ana.accessToken();
    final benToken = await ben.accessToken();

    final id = uuid();
    final create = change(id, null, 15000);
    final pushed = await cloud.rpc('sync_push', {
      'device_id': device,
      'schema_version': 9,
      'changes': [create],
    }, token: anaToken);
    expect(pushed.statusCode, 200, reason: pushed.body);
    expect(decode(pushed), {
      'results': [
        {
          'change_id': create['change_id'],
          'status': 'applied',
          'server_version': 1,
        },
      ],
    });

    // Retrying the same push is safe.
    final again = await cloud.rpc('sync_push', {
      'device_id': device,
      'schema_version': 9,
      'changes': [create],
    }, token: anaToken);
    expect(
      ((decode(again)! as Map)['results'] as List).single,
      containsPair('status', 'duplicate'),
    );

    final pulled = await cloud.rpc('sync_pull', {
      'since': 0,
      'page_size': 100,
    }, token: anaToken);
    expect(pulled.statusCode, 200, reason: pulled.body);
    final page = decode(pulled)! as Map<String, Object?>;
    expect(page['next_cursor'], 1);
    expect(page['has_more'], false);
    expect(page['resync_required'], false);
    final changes = page['changes']! as List<Object?>;
    expect(changes, hasLength(1));
    expect(changes.single, containsPair('payload', create['payload']));
    expect(changes.single, containsPair('op', 'upsert'));

    // An edit from an older version comes back as a conflict.
    await cloud.rpc('sync_push', {
      'device_id': device,
      'schema_version': 9,
      'changes': [change(id, 1, 20000)],
    }, token: anaToken);
    final stale = await cloud.rpc('sync_push', {
      'device_id': device,
      'schema_version': 9,
      'changes': [change(id, 1, 30000)],
    }, token: anaToken);
    final result =
        ((decode(stale)! as Map)['results'] as List).single
            as Map<String, Object?>;
    expect(result['status'], 'conflict');
    expect(result['server_version'], 2);
    expect(
      (((result['server_payload']! as Map)['entries'] as List).last
          as Map)['amount_minor'],
      20000,
    );

    // Another user sees nothing of it.
    final other = await cloud.rpc('sync_pull', {'since': 0}, token: benToken);
    expect((decode(other)! as Map)['changes'], isEmpty);
  }, skip: cloud.skip);

  test('signed out, the functions and tables are closed', () async {
    final push = await cloud.rpc('sync_push', {
      'device_id': device,
      'schema_version': 9,
      'changes': <Object?>[],
    });
    expect(push.statusCode, anyOf(401, 403), reason: push.body);
    final pull = await cloud.rpc('sync_pull', {'since': 0});
    expect(pull.statusCode, anyOf(401, 403), reason: pull.body);

    // The tables are in a schema the API does not serve, even signed in.
    final ana = await cloud.signIn(Cloud.newEmail('m52-tables'));
    final table = await http.get(
      Uri.parse('${cloud.config!.url}/rest/v1/records?select=*'),
      headers: {
        'apikey': cloud.config!.anonKey,
        'Authorization': 'Bearer ${await ana.accessToken()}',
        'Accept-Profile': 'centsy_sync',
      },
    );
    expect(table.statusCode, isNot(200), reason: table.body);
  }, skip: cloud.skip);

  test('pushes at the same time get distinct versions in order', () async {
    final ana = await cloud.signIn(Cloud.newEmail('m52-race'));
    final token = await ana.accessToken();
    final responses = await Future.wait([
      for (var i = 0; i < 8; i++)
        cloud.rpc('sync_push', {
          'device_id': device,
          'schema_version': 9,
          'changes': [for (var j = 0; j < 5; j++) change(uuid(), null, 100)],
        }, token: token),
    ]);
    final versions = <int>[];
    for (final r in responses) {
      expect(r.statusCode, 200, reason: r.body);
      final batch = [
        for (final x in (decode(r)! as Map)['results'] as List)
          (x as Map)['server_version'] as int,
      ];
      // Each push's versions are consecutive: pushes do not interleave.
      expect(batch, [for (var k = 0; k < 5; k++) batch.first + k]);
      versions.addAll(batch);
    }
    versions.sort();
    expect(versions, [for (var v = 1; v <= 40; v++) v]);

    final page =
        decode(
              await cloud.rpc('sync_pull', {
                'since': 0,
                'page_size': 1000,
              }, token: token),
            )!
            as Map;
    expect((page['changes'] as List).length, 40);
    expect(page['next_cursor'], 40);
  }, skip: cloud.skip);

  test('two local databases sync one account through the server '
      '(M5.3a client)', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final auth = await cloud.signIn(Cloud.newEmail('m53-sync'));
    final userId = auth.account!.userId;
    SyncService service(SyncStore store) => SyncService(
      store,
      SupabaseSyncApi(cloud.config!, auth.accessToken),
      currentUserId: () => auth.account?.userId,
    );

    final a = await LedgerHarness.create();
    addTearDown(a.close);
    final expense = await a.service.record(
      a.profile,
      ExpenseDraft(
        accountId: a.acct['cash']!,
        lines: [CategoryLine(a.cat['food']!, php(25000))],
        occurredOn: day,
      ),
    );
    final syncA = service(SyncStore(a.db, clock: a.clock, ids: a.ids));
    final first = await syncA.turnOn(a.profile);
    expect(first.pushed.applied, greaterThan(10));
    expect(first.pushed.rejected, 0);

    final b = CentsyDatabase(NativeDatabase.memory(setup: configureConnection));
    addTearDown(b.close);
    const clock = SystemClock();
    final storeB = SyncStore(b, clock: clock, ids: UuidV7Generator());
    await storeB.link(userId);
    final pulled = await service(storeB).syncNow();
    expect(pulled.pulled.failed, 0);
    expect(pulled.pulled.applied, first.pushed.applied);

    Future<List<Map<String, Object?>>> rows(
      CentsyDatabase db,
      String t,
    ) async => [
      for (final r
          in await db.customSelect('SELECT * FROM $t ORDER BY id').get())
        {...r.data}..remove('version'),
    ];
    for (final t in [
      'profiles',
      'accounts',
      'categories',
      'transactions',
      'ledger_entries',
    ]) {
      expect(await rows(b, t), await rows(a.db, t), reason: t);
    }

    // An edit on B reaches A; nothing is queued afterwards.
    await b.customStatement(
      "UPDATE accounts SET name = 'Wallet', updated_at = updated_at + 1 "
      'WHERE id = ?',
      [a.acct['cash']],
    );
    expect((await service(storeB).syncNow()).pushed.applied, 1);
    expect((await syncA.syncNow()).pulled.applied, 1);
    expect(await rows(a.db, 'accounts'), await rows(b, 'accounts'));
    expect(await b.select(b.syncOutboxTable).get(), isEmpty);

    // M5.4: a category edited on both settles by the later edit; a
    // transaction edited on both is held, and keep both makes a copy.
    Future<void> edit(
      CentsyDatabase db,
      String t,
      String id,
      String set,
      int at,
    ) => db.customStatement('UPDATE $t SET $set, updated_at = ? WHERE id = ?', [
      clock.nowMillis() + at,
      id,
    ]);
    final food = a.cat['food']!;
    await edit(a.db, 'categories', food, "name = 'Meals'", 1000);
    await edit(b, 'categories', food, "name = 'Dining'", 2000);
    await edit(a.db, 'transactions', expense, "memo = 'A'", 1000);
    await edit(b, 'transactions', expense, "memo = 'B'", 2000);
    await syncA.syncNow();
    expect((await service(storeB).syncNow()).pushed.conflicts, 2);
    final held = (await storeB.openIssues()).single;
    expect(held.entityId, expense);
    expect(held.remoteHlc, isNotNull);
    final copy = await storeB.resolve(held.id, SyncChoice.keepBoth);
    await service(storeB).syncNow();
    await syncA.syncNow();
    for (final t in ['categories', 'transactions', 'ledger_entries']) {
      expect(await rows(b, t), await rows(a.db, t), reason: t);
    }
    final names = {
      for (final r in await rows(a.db, 'transactions')) r['id']: r['memo'],
    };
    expect((names[expense], names[copy]), ('A', 'B'));
    expect(
      (await rows(
        a.db,
        'categories',
      )).firstWhere((r) => r['id'] == food)['name'],
      'Dining',
    );

    // M5.4c: different fields of a category edited on both are combined
    // against the last agreed version, through the server's JSON (which
    // does not keep key order).
    final shopping = a.cat['shopping']!;
    await edit(a.db, 'categories', shopping, "name = 'Shops'", 3000);
    await edit(b, 'categories', shopping, 'color = 255', 2500);
    await syncA.syncNow();
    expect((await service(storeB).syncNow()).pushed.conflicts, 1);
    await syncA.syncNow();
    expect(await rows(b, 'categories'), await rows(a.db, 'categories'));
    final combined = (await rows(
      a.db,
      'categories',
    )).firstWhere((r) => r['id'] == shopping);
    expect((combined['name'], combined['color']), ('Shops', 255));
    expect(
      (await storeB.settledAutomatically(0)).map((c) => c.resolution),
      contains('auto_merged'),
    );
  }, skip: cloud.skip);

  test('a device with its own data merges into the account (M5.5a)', () async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    final auth = await cloud.signIn(Cloud.newEmail('m55-merge'));
    final api = SupabaseSyncApi(cloud.config!, auth.accessToken);
    String? user() => auth.account?.userId;

    final a = await LedgerHarness.create();
    addTearDown(a.close);
    final syncA = SyncService(
      SyncStore(a.db, clock: a.clock, ids: a.ids),
      api,
      currentUserId: user,
    );
    await syncA.turnOn(a.profile);

    // Another device with its own ledger: same account names, other ids.
    final b = await LedgerHarness.create();
    addTearDown(b.close);
    await b.service.record(
      b.profile,
      ExpenseDraft(
        accountId: b.acct['cash']!,
        lines: [CategoryLine(b.cat['food']!, php(4200))],
        occurredOn: day,
      ),
    );
    await expectLater(
      SyncService(
        SyncStore(b.db, clock: b.clock, ids: b.ids),
        api,
        currentUserId: user,
      ).turnOn(b.profile),
      throwsA(
        isA<SyncFailure>().having(
          (f) => f.problem,
          'problem',
          SyncProblem.cloudHasOtherData,
        ),
      ),
    );

    final migration = GuestMigrationService(
      db: b.db,
      api: api,
      currentUserId: user,
      databaseFile: File('unused.db'),
      keyStore: _NoKeys(),
      clock: b.clock,
      ids: b.ids,
    );
    final look = await migration.look();
    expect(look.profileId, a.profile);
    final plan = await migration.plan(look, b.profile);
    final cash = plan.offered.singleWhere((m) => m.localId == b.acct['cash']);

    final merged = CentsyDatabase(
      NativeDatabase.memory(setup: configureConnection),
    );
    addTearDown(merged.close);
    final builder = MigrationBuilder(
      source: b.db,
      target: merged,
      clock: b.clock,
      ids: b.ids,
    );
    expect((await builder.fillFromCloud(look, user()!)).failed, 0);
    await builder.addLocal(plan, chosen: {cash.localId});
    final up = await SyncService(
      SyncStore(merged, clock: b.clock, ids: b.ids),
      api,
      currentUserId: user,
    ).syncNow();
    expect(up.pushed.rejected, 0);
    expect(up.pushed.conflicts, 0);

    await syncA.syncNow();
    Future<int> cashOf(CentsyDatabase db) async =>
        (await db
                .customSelect(
                  'SELECT COALESCE(SUM(amount_minor), 0) AS b FROM ledger_entries '
                  'WHERE is_live = 1 AND account_id = ?',
                  variables: [Variable(a.acct['cash']!)],
                )
                .getSingle())
            .read<int>('b');
    expect(await cashOf(a.db), -4200);
    expect(await cashOf(a.db), await cashOf(merged));
    final count = await a.db
        .customSelect('SELECT COUNT(*) AS n FROM transactions')
        .getSingle();
    expect(count.read<int>('n'), 1);
  }, skip: cloud.skip);
}

class _NoKeys implements DatabaseKeyStore {
  @override
  Future<String?> readKey() async => null;
  @override
  Future<void> writeKey(String hexKey) async {}
}
