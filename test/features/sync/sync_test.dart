import 'dart:convert';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:centsy_finance_tracker/features/recurring/data/recurring_repository.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_service.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_api.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_sync_server.dart';
import '../../support/ledger_harness.dart';

/// The sync client (M5.3a, ADR-045) end to end against the server's rules
/// in memory (FakeSyncServer): device A (a full ledger) turns sync on,
/// device B starts empty on the same account. The real server is covered
/// by test/cloud/sync_live_test.dart.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  const user = '0190aaaa-0000-7000-8000-000000000001';
  const otherUser = '0190aaaa-0000-7000-8000-000000000002';

  late FakeSyncServer server;
  late LedgerHarness a;
  late SyncStore storeA;
  late SyncService syncA;
  late CentsyDatabase dbB;
  late SyncStore storeB;
  late SyncService syncB;
  String? signedInA = user;

  setUp(() async {
    server = FakeSyncServer();
    a = await LedgerHarness.create();
    storeA = SyncStore(a.db, clock: a.clock, ids: a.ids);
    signedInA = user;
    syncA = SyncService(
      storeA,
      server.api(user),
      currentUserId: () => signedInA,
      pageSize: 7, // several pages
    );
    dbB = CentsyDatabase(NativeDatabase.memory(setup: configureConnection));
    final clockB = FixedClock(a.clock.millis + 5000);
    storeB = SyncStore(
      dbB,
      clock: clockB,
      ids: UuidV7Generator(clock: clockB),
    );
    syncB = SyncService(storeB, server.api(user), currentUserId: () => user);
  });

  tearDown(() async {
    await a.close();
    await dbB.close();
  });

  /// One of every synced kind on A.
  Future<Map<String, String>> populate() async {
    final p = a.profile;
    final ids = <String, String>{};
    ids['sub'] = await a.addCategory(
      p,
      'snacks',
      CategoryKind.expense,
      parentId: a.cat['food'],
    );
    ids['expense'] = await a.service.record(
      p,
      ExpenseDraft(
        accountId: a.acct['cash']!,
        lines: [
          CategoryLine(ids['sub']!, php(25000)),
          CategoryLine(a.cat['groceries']!, php(10000)),
        ],
        occurredOn: day,
        payee: 'Market',
      ),
    );
    ids['income'] = await a.service.record(
      p,
      IncomeDraft(
        accountId: a.acct['bpi']!,
        lines: [CategoryLine(a.cat['salary']!, php(5000000))],
        occurredOn: day,
      ),
    );
    ids['refund'] = await a.service.record(
      p,
      RefundDraft(
        refundOfId: ids['expense']!,
        accountId: a.acct['cash']!,
        lines: [CategoryLine(a.cat['groceries']!, php(2000))],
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
    ids['allocation'] = await a.goals.allocate(
      profileId: p,
      goalId: goal,
      amount: php(100000),
      on: day,
    );
    await a.recurring.create(
      p,
      RecurringInput(
        name: 'Rent',
        type: TransactionType.expense,
        accountId: a.acct['bpi']!,
        categoryId: a.cat['household'],
        amount: php(1500000),
        rule: RecurrenceRule.monthly(day: 1),
        startsOn: CalendarDate(2027, 1, 1),
      ),
      today: day,
    );
    await a.debtService.create(
      profileId: p,
      direction: DebtDirection.owedToMe,
      counterparty: 'Juan',
      amount: php(200000),
      occurredOn: day,
      viaAccountId: a.acct['cash'],
    );
    await a.rates.save(
      p,
      ExchangeRate.parse(Currencies.usd, Currencies.php, '58.1'),
      asOf: day,
      today: day,
    );
    final rec = await a.reconciliationService.start(
      p,
      accountId: a.acct['bpi']!,
      statementOn: day,
      statementBalance: php(5000000),
      today: day,
    );
    final entries = await (a.db.select(
      a.db.ledgerEntryTable,
    )..where((e) => e.accountId.equals(a.acct['bpi']!))).get();
    await a.reconciliationService.setCleared(p, rec, [
      for (final e in entries) e.id,
    ], cleared: true);
    await a.reconciliationService.complete(p, rec, adjust: true);
    await a.settings.write('date_style', 'iso', scope: SettingScope.profile);
    await a.settings.write('theme', 'dark'); // device scope: never synced
    return ids;
  }

  const syncedTables = [
    'profiles',
    'accounts',
    'categories',
    'transactions',
    'ledger_entries',
    'budgets',
    'budget_lines',
    'savings_goals',
    'goal_allocations',
    'recurring_templates',
    'debts',
    'reconciliations',
    'exchange_rates',
  ];

  /// What two devices must agree on: every synced row except the local
  /// edit counter, and the profile-scope settings. A deletion carries no
  /// data, so other devices know that, not exactly when (ADR-045).
  Future<Map<String, List<Map<String, Object?>>>> shared(
    CentsyDatabase db,
  ) async => {
    for (final t in syncedTables)
      t: [
        for (final r
            in await db.customSelect('SELECT * FROM $t ORDER BY id').get())
          {
            ...r.data,
            if (r.data['deleted_at'] != null) ...{
              'deleted_at': true,
              'updated_at': null,
            },
          }..remove('version'),
      ],
    'app_settings': [
      for (final r
          in await db
              .customSelect(
                "SELECT * FROM app_settings WHERE scope = 'profile' ORDER BY key",
              )
              .get())
        r.data,
    ],
  };

  Future<int> outbox(CentsyDatabase db) async =>
      (await db.select(db.syncOutboxTable).get()).length;

  Future<void> touch(CentsyDatabase db, String table, String id, String set) =>
      db.customStatement(
        'UPDATE $table SET $set, updated_at = updated_at + 1 WHERE id = ?',
        [id],
      );

  Future<void> bothOn() async {
    await syncA.turnOn(a.profile);
    await storeB.link(user);
    await syncB.syncNow();
  }

  group('capture', () {
    test('nothing is queued until sync is on; then every change is', () async {
      await populate();
      expect(await outbox(a.db), 0);
      await storeA.enable(a.profile, user);
      final queued = await a.db.select(a.db.syncOutboxTable).get();
      expect(
        {for (final r in queued) r.entity},
        {
          'profile',
          'settings',
          'account',
          'category',
          'transaction',
          'debt',
          'budget',
          'savings_goal',
          'goal_allocation',
          'recurring_template',
          'reconciliation',
          'exchange_rate',
        },
      );
      // One row per record, whatever it took to make it.
      expect(
        queued.where((r) => r.entity == 'transaction').length,
        await a.count('transactions'),
      );
    });

    test('several edits of a record are one pending change', () async {
      final ids = await populate();
      await storeA.enable(a.profile, user);
      await syncA.syncNow();
      expect(await outbox(a.db), 0);

      await touch(a.db, 'transactions', ids['expense']!, "memo = 'one'");
      await touch(a.db, 'transactions', ids['expense']!, "memo = 'two'");
      await a.db.customStatement(
        "UPDATE ledger_entries SET memo = 'line' WHERE transaction_id = ?",
        [ids['expense']],
      );
      final rows = await a.db.select(a.db.syncOutboxTable).get();
      expect(rows.single.entity, 'transaction');
      expect(rows.single.generation, greaterThan(1));
      final changes = await storeA.nextChanges();
      final payload = changes.single['payload']! as Map<String, Object?>;
      expect(payload['memo'], 'two');
      expect(
        (payload['entries']! as List).every(
          (e) => (e! as Map)['memo'] == 'line',
        ),
        isTrue,
      );
    });

    test('budget lines, postings and profile settings travel with their '
        'record', () async {
      await populate();
      await storeA.enable(a.profile, user);
      await syncA.syncNow();
      final budget = (await a.db.select(a.db.budgetTable).getSingle()).id;
      await a.budgets.setLimit(
        profileId: a.profile,
        categoryId: a.cat['shopping']!,
        limit: php(100000),
        today: day,
      );
      await a.settings.write(
        'week_start',
        'monday',
        scope: SettingScope.profile,
      );
      await a.settings.write('device_only', 'x');
      final rows = await a.db.select(a.db.syncOutboxTable).get();
      expect(
        {for (final r in rows) '${r.entity}:${r.entityId}'},
        {'budget:$budget', 'settings:${a.profile}'},
      );
      final changes = await storeA.nextChanges();
      final settings = changes.firstWhere((c) => c['entity'] == 'settings');
      expect(
        ((settings['payload']! as Map)['values']! as Map).keys,
        unorderedEquals(['date_style', 'week_start']),
      );
      final b = changes.firstWhere((c) => c['entity'] == 'budget');
      expect(((b['payload']! as Map)['lines']! as List), hasLength(2));
    });

    test('the payload leaves out what is per device', () async {
      final ids = await populate();
      await storeA.enable(a.profile, user);
      final changes = await storeA.nextChanges(limit: 1000);
      final profile = changes.firstWhere((c) => c['entity'] == 'profile');
      expect(
        (profile['payload']! as Map).keys,
        isNot(anyOf(contains('cloud_enabled'), contains('remote_user_id'))),
      );
      final txn = changes.firstWhere((c) => c['id'] == ids['expense']);
      final payload = txn['payload']! as Map<String, Object?>;
      expect(
        payload.keys,
        isNot(anyOf(contains('version'), contains('server_version'))),
      );
      expect(payload['entries'], hasLength(3));
      expect(
        (payload['entries']! as List).first,
        isNot(anyOf(contains('transaction_id'), contains('is_live'))),
      );
      expect(txn['base_server_version'], isNull);
      expect(txn['op'], 'upsert');
      expect(txn['hlc'], matches(RegExp(r'^\d{13}:\d{4}:[0-9a-f-]{36}$')));
    });

    test('a record made and deleted before the server had it is never '
        'sent', () async {
      await storeA.enable(a.profile, user);
      await syncA.syncNow();
      final id = await a.service.record(
        a.profile,
        ExpenseDraft(
          accountId: a.acct['cash']!,
          lines: [CategoryLine(a.cat['food']!, php(100))],
          occurredOn: day,
        ),
      );
      await a.service.delete(a.profile, id);
      expect(await outbox(a.db), 1);
      await syncA.syncNow();
      expect(await outbox(a.db), 0);
      expect(server.record(user, 'transaction', id), isNull);
    });
  });

  group('two devices', () {
    test('an empty device gets everything, exactly', () async {
      await populate();
      await bothOn();
      expect(await shared(dbB), await shared(a.db));
      expect(await outbox(a.db), 0);
      expect(await outbox(dbB), 0, reason: 'pulled writes are not captured');
      expect(await dbB.select(dbB.syncConflictTable).get(), isEmpty);
      final profileB = await dbB.select(dbB.profileTable).getSingle();
      expect(profileB.cloudEnabled, isTrue);
      expect(profileB.remoteUserId, user);
      // Device settings stay on their device.
      expect(
        await dbB
            .customSelect("SELECT 1 FROM app_settings WHERE key = 'theme'")
            .get(),
        isEmpty,
      );
    });

    test('edits and deletions flow both ways; undoing a delete '
        'too', () async {
      final ids = await populate();
      await bothOn();

      await touch(dbB, 'accounts', a.acct['cash']!, "name = 'Wallet'");
      await dbB.customStatement(
        "UPDATE app_settings SET value = 'dayFirst', updated_at = updated_at + 1 "
        "WHERE key = 'date_style'",
      );
      await a.service.delete(a.profile, ids['refund']!);
      await syncB.syncNow();
      await syncA.syncNow();
      await syncB.syncNow();
      expect(await shared(dbB), await shared(a.db));
      final refund = await (dbB.select(
        dbB.transactionTable,
      )..where((t) => t.id.equals(ids['refund']!))).getSingle();
      expect(refund.deletedAt, isNotNull);
      expect(
        server.record(user, 'transaction', ids['refund']!)!['payload'],
        isNull,
      );

      await a.service.restore(a.profile, ids['refund']!);
      await syncA.syncNow();
      await syncB.syncNow();
      expect(await shared(dbB), await shared(a.db));
      expect(
        (await (dbB.select(
          dbB.transactionTable,
        )..where((t) => t.id.equals(ids['refund']!))).getSingle()).deletedAt,
        isNull,
      );
    });

    test('the same record edited on both: the second is held as a '
        'conflict with both sides, and nothing is overwritten', () async {
      final ids = await populate();
      await bothOn();
      final id = ids['expense']!;
      await touch(a.db, 'transactions', id, "memo = 'from A'");
      await touch(dbB, 'transactions', id, "memo = 'from B'");
      await syncA.syncNow();
      final report = await syncB.syncNow();
      expect(report.pushed.conflicts, 1);

      Future<String?> memo(CentsyDatabase db) async => (await (db.select(
        db.transactionTable,
      )..where((t) => t.id.equals(id))).getSingle()).memo;
      expect(await memo(dbB), 'from B', reason: 'kept until reviewed (M5.4)');
      expect(await memo(a.db), 'from A');
      final issue = await dbB.select(dbB.syncConflictTable).getSingle();
      expect(issue.kind, 'conflict');
      expect(issue.entityId, id);
      expect((jsonDecode(issue.localPayload!) as Map)['memo'], 'from B');
      expect((jsonDecode(issue.remotePayload!) as Map)['memo'], 'from A');
      final held = await dbB.select(dbB.syncOutboxTable).getSingle();
      expect(held.state, 'conflict');

      // A newer server side refreshes the held item; still not applied.
      await touch(a.db, 'transactions', id, "memo = 'from A again'");
      await syncA.syncNow();
      await syncB.syncNow();
      expect(await memo(dbB), 'from B');
      final again = await dbB.select(dbB.syncConflictTable).getSingle();
      expect((jsonDecode(again.remotePayload!) as Map)['memo'], 'from A again');
      expect((await storeB.counts()).openIssues, 1);
    });

    test('a lost answer: the change is resent as is, applied once, and a '
        'later edit goes from the new version', () async {
      final ids = await populate();
      await bothOn();
      final id = ids['expense']!;
      await touch(a.db, 'transactions', id, "memo = 'first'");
      server.loseNextAnswer = true;
      await expectLater(
        syncA.syncNow(),
        throwsA(
          isA<SyncFailure>().having(
            (f) => f.problem,
            'problem',
            SyncProblem.offline,
          ),
        ),
      );
      final applied = server.lastVersion(user);
      await touch(a.db, 'transactions', id, "memo = 'second'");
      final report = await syncA.syncNow();
      expect(report.pushed.conflicts, 0);
      expect(report.pushed.applied, 2, reason: 'duplicate, then the new edit');
      expect(server.lastVersion(user), applied + 1);
      expect(
        server.record(user, 'transaction', id)!['payload'],
        containsPair('memo', 'second'),
      );
      await syncB.syncNow();
      expect(await shared(dbB), await shared(a.db));
    });

    test('a change the server refuses is held as rejected; a new edit '
        'tries again', () async {
      final ids = await populate();
      await bothOn();
      final id = ids['expense']!;
      // Not possible through the app; the server checks L1 regardless.
      final line =
          await (a.db.select(a.db.ledgerEntryTable)..where(
                (e) => e.transactionId.equals(id) & e.categoryId.isNotNull(),
              ))
              .get();
      await a.db.customStatement(
        'UPDATE ledger_entries SET amount_minor = amount_minor + 1 WHERE id = ?',
        [line.first.id],
      );
      final report = await syncA.syncNow();
      expect(report.pushed.rejected, 1);
      final issue = await a.db.select(a.db.syncConflictTable).getSingle();
      expect((issue.kind, issue.reason), ('rejected', 'unbalanced'));
      expect(
        (await a.db.select(a.db.syncOutboxTable).getSingle()).state,
        'rejected',
      );

      await a.db.customStatement(
        'UPDATE ledger_entries SET amount_minor = amount_minor - 1 WHERE id = ?',
        [line.first.id],
      );
      expect(
        (await a.db.select(a.db.syncOutboxTable).getSingle()).state,
        'pending',
      );
      expect((await syncA.syncNow()).pushed.applied, 1);
    });

    test('a pulled record a local rule refuses is kept as apply_failed; '
        'the rest are written and the cursor moves', () async {
      await populate();
      await bothOn();
      // Another app version wrote a category this schema refuses.
      final api = server.api(user);
      final bad = a.ids.newId();
      await api.push(
        deviceId: bad,
        schemaVersion: 99,
        changes: [
          {
            'change_id': a.ids.newId(),
            'entity': 'category',
            'id': bad,
            'op': 'upsert',
            'base_server_version': null,
            'payload': {
              'id': bad,
              'profile_id': a.profile,
              'name': 'Odd',
              'kind': 'savings', // unknown kind
              'created_at': 1,
              'updated_at': 1,
            },
            'hlc': '1:0:x',
          },
        ],
      );
      await touch(a.db, 'accounts', a.acct['cash']!, "name = 'Wallet'");
      await syncA.syncNow();
      final report = await syncB.syncNow();
      expect(report.pulled.failed, 1);
      expect(report.pulled.applied, greaterThanOrEqualTo(1));
      final issue = await dbB.select(dbB.syncConflictTable).getSingle();
      expect((issue.kind, issue.entityId), ('apply_failed', bad));
      expect((jsonDecode(issue.remotePayload!) as Map)['name'], 'Odd');
      expect(await storeB.pullCursor(), server.lastVersion(user));
      expect(
        (await (dbB.select(
          dbB.accountTable,
        )..where((t) => t.id.equals(a.acct['cash']!))).getSingle()).name,
        'Wallet',
      );
    });

    test('pulls ignore kinds this version does not sync', () async {
      await bothOn();
      final id = a.ids.newId();
      await server
          .api(user)
          .push(
            deviceId: id,
            schemaVersion: 10,
            changes: [
              {
                'change_id': a.ids.newId(),
                'entity': 'device',
                'id': id,
                'op': 'upsert',
                'base_server_version': null,
                'payload': {'id': id, 'name': 'Phone'},
                'hlc': '1:0:x',
              },
            ],
          );
      final report = await syncB.syncNow();
      expect(report.pulled.skipped, 1);
      expect(report.pulled.failed, 0);
    });
  });

  group('refusals', () {
    test('turning on refuses an account that holds another profile', () async {
      await bothOn();
      final c = await LedgerHarness.create();
      addTearDown(c.close);
      final sync = SyncService(
        SyncStore(c.db, clock: c.clock, ids: c.ids),
        server.api(user),
        currentUserId: () => user,
      );
      await expectLater(
        sync.turnOn(c.profile),
        throwsA(
          isA<SyncFailure>().having(
            (f) => f.problem,
            'problem',
            SyncProblem.cloudHasOtherData,
          ),
        ),
      );
      expect(
        (await c.db.select(c.db.profileTable).getSingle()).cloudEnabled,
        isFalse,
      );
    });

    test('a plan without sync (Free, lifetime; M6.1): nothing is sent or '
        'read, and the data here is untouched', () async {
      await syncA.turnOn(a.profile);
      final changed = await a.service.record(
        a.profile,
        ExpenseDraft(
          accountId: a.acct['cash']!,
          lines: [CategoryLine(a.cat['food']!, php(1200))],
          occurredOn: day,
        ),
      );
      final queued = (await storeA.counts()).pending;
      final calls = (server.pushCalls, server.pullCalls);
      final notIncluded = throwsA(
        isA<SyncFailure>().having(
          (f) => f.problem,
          'p',
          SyncProblem.notIncluded,
        ),
      );
      for (final plan in const [
        EntitlementService(enforcesLimits: true),
        EntitlementService(tier: Tier.lifetime, enforcesLimits: true),
      ]) {
        final free = SyncService(
          storeA,
          server.api(user),
          currentUserId: () => user,
          entitlements: plan,
        );
        await expectLater(free.syncNow(), notIncluded);
        await expectLater(free.checkNow(), notIncluded);
        await expectLater(free.turnOn(a.profile), notIncluded);
      }
      expect((server.pushCalls, server.pullCalls), calls);
      expect((await storeA.counts()).pending, queued);
      expect(await storeA.linkedUser(), user);

      // Pro: the queued change goes.
      final pro = SyncService(
        storeA,
        server.api(user),
        currentUserId: () => user,
        entitlements: const EntitlementService(
          tier: Tier.pro,
          enforcesLimits: true,
        ),
      );
      await pro.syncNow();
      expect((await storeA.counts()).pending, 0);
      expect(server.pushCalls, greaterThan(calls.$1));
      expect(changed, isNotEmpty);
    });

    test('a device that has not turned sync on is refused before it reads '
        'the account', () async {
      final free = SyncService(
        storeB,
        server.api(user),
        currentUserId: () => user,
        entitlements: const EntitlementService(enforcesLimits: true),
      );
      await expectLater(
        free.turnOn('0190aaaa-0000-7000-8000-0000000000ff'),
        throwsA(
          isA<SyncFailure>().having(
            (f) => f.problem,
            'p',
            SyncProblem.notIncluded,
          ),
        ),
      );
      expect(server.pullCalls, 0);
      expect(await storeB.linkedUser(), isNull);
    });

    test('signed out, or signed in to another account: no sync', () async {
      await bothOn();
      signedInA = null;
      await expectLater(
        syncA.syncNow(),
        throwsA(
          isA<SyncFailure>().having(
            (f) => f.problem,
            'p',
            SyncProblem.signedOut,
          ),
        ),
      );
      signedInA = otherUser;
      await expectLater(
        syncA.syncNow(),
        throwsA(
          isA<SyncFailure>().having(
            (f) => f.problem,
            'p',
            SyncProblem.otherAccount,
          ),
        ),
      );
      await expectLater(storeA.link(otherUser), throwsA(isA<SyncFailure>()));
      await expectLater(
        storeA.enable(a.profile, otherUser),
        throwsA(isA<SyncFailure>()),
      );
    });

    test('resync required: the sync resyncs in full and carries on; one '
        'remembered from an unfinished resync is made first', () async {
      await bothOn();
      server.resync = true;
      final report = await syncB.syncNow();
      expect(report.resync, isNotNull);
      expect(report.integrity, IntegrityResult.ok);
      expect((await storeB.counts()).resyncRequired, isFalse);
      server.resync = false;

      await storeB.markResyncRequired();
      expect((await storeB.counts()).resyncRequired, isTrue);
      final again = await syncB.syncNow();
      expect(again.resync, isNotNull);
      expect((await storeB.counts()).resyncRequired, isFalse);
    });

    test('offline: nothing is lost, the next sync carries on', () async {
      final ids = await populate();
      await bothOn();
      await touch(a.db, 'transactions', ids['expense']!, "memo = 'later'");
      server.offline = true;
      await expectLater(syncA.syncNow(), throwsA(isA<SyncFailure>()));
      expect(await outbox(a.db), 1);
      server.offline = false;
      await syncA.syncNow();
      await syncB.syncNow();
      expect(await shared(dbB), await shared(a.db));
    });

    test('one sync at a time', () async {
      await populate();
      await storeA.enable(a.profile, user);
      final first = syncA.syncNow();
      final second = syncA.syncNow();
      expect(identical(first, second), isTrue);
      await first;
    });
  });
}
