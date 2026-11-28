import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/accounts/data/account_repository.dart';
import 'package:centsy_finance_tracker/features/backup/application/backup_service.dart';
import 'package:centsy_finance_tracker/features/categories/data/category_repository.dart';
import 'package:centsy_finance_tracker/features/debts/data/debt_repository.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:centsy_finance_tracker/features/exchange_rates/data/exchange_rate_repository.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:centsy_finance_tracker/features/sync/application/guest_migration_service.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_service.dart';
import 'package:centsy_finance_tracker/features/sync/data/migration_builder.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_api.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../support/app_harness.dart';
import '../../support/fake_key_store.dart';
import '../../support/fake_sync_server.dart';

/// Joining an account that already holds another device's data (M5.5a,
/// ADR-050, ACCOUNT_AND_AUTHENTICATION §3–4). Device A, the account's, is
/// a full sample ledger already syncing; this device (B) has its own full
/// sample ledger: the same starter categories and account names, other
/// ids. The new database is built beside B's, which is only read.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  const user = '0190aaaa-0000-7000-8000-000000000001';
  const otherUser = '0190aaaa-0000-7000-8000-000000000002';

  late FakeSyncServer server;
  late SeededApp a;
  late SyncService syncA;
  late SeededApp b;
  late CentsyDatabase target;

  IdGenerator ids() => UuidV7Generator(clock: sampleClock);
  SyncStore store(CentsyDatabase db) =>
      SyncStore(db, clock: sampleClock, ids: ids());
  SyncService sync(CentsyDatabase db) =>
      SyncService(store(db), server.api(user), currentUserId: () => user);

  GuestMigrationService migration(
    CentsyDatabase db, {
    File? file,
    FakeKeyStore? keys,
    String? signedIn = user,
  }) => GuestMigrationService(
    db: db,
    api: server.api(user),
    currentUserId: () => signedIn,
    databaseFile: file ?? File('unused.db'),
    keyStore: keys ?? FakeKeyStore(),
    clock: sampleClock,
    ids: ids(),
  );

  MigrationBuilder builder() => MigrationBuilder(
    source: b.db,
    target: target,
    clock: sampleClock,
    ids: ids(),
  );

  setUp(() async {
    server = FakeSyncServer();
    a = await SeededApp.create();
    syncA = sync(a.db);
    await syncA.turnOn(a.profileId);
    b = await SeededApp.create();
    target = emptyDatabase();
  });

  tearDown(() async {
    await a.db.close();
    await b.db.close();
    await target.close();
  });

  Future<List<Map<String, Object?>>> rows(
    CentsyDatabase db,
    String t,
  ) async => [
    for (final r in await db.customSelect('SELECT * FROM $t ORDER BY id').get())
      {...r.data}..remove('version'),
  ];

  Future<int> count(CentsyDatabase db, String t) async =>
      (await db.customSelect('SELECT COUNT(*) AS n FROM $t').getSingle())
          .read<int>('n');

  Future<int> balance(CentsyDatabase db, String account) async =>
      (await db
              .customSelect(
                'SELECT COALESCE(SUM(amount_minor), 0) AS b FROM '
                'ledger_entries WHERE is_live = 1 AND account_id = ?',
                variables: [Variable(account)],
              )
              .getSingle())
          .read<int>('b');

  Future<String?> setting(CentsyDatabase db, String key) =>
      SettingsRepository(db, clock: sampleClock).read(key);

  CategoryRepository categories(CentsyDatabase db) =>
      CategoryRepository(db, clock: sampleClock, ids: ids());

  group('looking and matching', () {
    test('joining is turning sync on: a plan without sync is refused before '
        'the account is read (M6.1)', () async {
      final pulls = server.pullCalls;
      final free = GuestMigrationService(
        db: b.db,
        api: server.api(user),
        currentUserId: () => user,
        databaseFile: File('unused.db'),
        keyStore: FakeKeyStore(),
        clock: sampleClock,
        ids: ids(),
        entitlements: const EntitlementService(enforcesLimits: true),
      );
      await expectLater(
        free.look(),
        throwsA(
          isA<SyncFailure>().having(
            (f) => f.problem,
            'p',
            SyncProblem.notIncluded,
          ),
        ),
      );
      expect(server.pullCalls, pulls);
    });

    test('the account holds another profile; starter and equity '
        'categories combine by themselves, same-name accounts are '
        'offered', () async {
      final look = await migration(b.db).look();
      expect(look.profileId, a.profileId);
      expect(look.holdsOtherProfile(b.profileId), isTrue);
      expect(look.holdsOtherProfile(a.profileId), isFalse);

      final plan = await migration(b.db).plan(look, b.profileId);
      expect(plan.cloudProfileId, a.profileId);
      final accounts = plan.matches.where((m) => m.kind == MergeKind.account);
      expect(accounts, hasLength(b.accountIds.length));
      expect(accounts.every((m) => !m.automatic), isTrue);
      expect(
        accounts.map((m) => m.name),
        containsAll(['Cash', 'GCash', 'BDO Credit Card']),
      );
      expect(accounts.first.detail, 'PHP');

      final live = await count(b.db, 'categories');
      final cats = plan.matches.where((m) => m.kind == MergeKind.category);
      expect(cats, hasLength(live), reason: 'every category has a twin');
      expect(cats.every((m) => m.automatic), isTrue);
      expect(cats.where((m) => m.detail == 'equity'), hasLength(3));
      expect(plan.offered.every((m) => m.kind == MergeKind.account), isTrue);
    });

    test('custom categories are offered; a subcategory only under a '
        'matched parent, and it combines only with its parent', () async {
      Future<(String, String)> pets(CentsyDatabase db, String profile) async {
        final top = await categories(
          db,
        ).create(profileId: profile, name: 'Pets', kind: CategoryKind.expense);
        final vet = await categories(db).create(
          profileId: profile,
          name: 'Vet',
          kind: CategoryKind.expense,
          parentId: top,
        );
        return (top, vet);
      }

      await pets(a.db, a.profileId);
      await syncA.syncNow();
      final (top, vet) = await pets(b.db, b.profileId);
      // A same-name category at another level is not a twin.
      await categories(
        b.db,
      ).create(profileId: b.profileId, name: 'Vet', kind: CategoryKind.expense);

      final look = await migration(b.db).look();
      final plan = await migration(b.db).plan(look, b.profileId);
      final petsMatch = plan.offered.singleWhere((m) => m.localId == top);
      final vetMatch = plan.offered.singleWhere((m) => m.localId == vet);
      expect(petsMatch.name, 'Pets');
      expect(vetMatch.parentLocalId, top);
      expect(plan.matches.where((m) => m.name == 'Vet'), hasLength(1));

      // Vet ticked without Pets: both stay this device's own.
      await builder().fillFromCloud(look, user);
      final summary = await builder().addLocal(plan, chosen: {vet});
      expect(summary.combinedCategories, plan.automatic.length);
      final names = [
        for (final r in await rows(target, 'categories'))
          if (r['deleted_at'] == null) r['name'],
      ];
      expect(names.where((n) => n == 'Pets'), hasLength(2));
      expect(names.where((n) => n == 'Vet'), hasLength(3));
    });

    test(
      'an account with a debt record on either side is not offered',
      () async {
        Future<String> loan(CentsyDatabase db, String profile, String name) =>
            AccountRepository(db, clock: sampleClock, ids: ids()).create(
              profileId: profile,
              name: name,
              kind: AccountKind.loan,
              currency: Currencies.php,
            );
        Future<void> debt(CentsyDatabase db, String profile, String account) =>
            DebtRepository(db, clock: sampleClock, ids: ids()).create(
              profileId: profile,
              accountId: account,
              direction: DebtDirection.iOwe,
              counterparty: 'Bank',
            );

        final carA = await loan(a.db, a.profileId, 'Car loan');
        await debt(a.db, a.profileId, carA);
        await loan(a.db, a.profileId, 'Pag-IBIG');
        await loan(a.db, a.profileId, 'Tuition');
        await syncA.syncNow();
        await loan(b.db, b.profileId, 'Car loan');
        final pagibig = await loan(b.db, b.profileId, 'Pag-IBIG');
        await debt(b.db, b.profileId, pagibig);
        await loan(b.db, b.profileId, 'Tuition');

        final plan = await migration(
          b.db,
        ).plan(await migration(b.db).look(), b.profileId);
        final offered = plan.offered.map((m) => m.name);
        expect(offered, contains('Tuition'));
        expect(offered, isNot(contains('Car loan')));
        expect(offered, isNot(contains('Pag-IBIG')));
      },
    );
  });

  group('merge both', () {
    test('a combined account adds up both balances; the rest is copied '
        "beside the account's and uploads; A gets all of it", () async {
      final look = await migration(b.db).look();
      final plan = await migration(b.db).plan(look, b.profileId);
      final cash = plan.offered.singleWhere((m) => m.name == 'Cash');
      final aCash = await balance(a.db, cash.cloudId);
      final bCash = await balance(b.db, cash.localId);
      expect(bCash, isNot(0));

      final pulled = await builder().fillFromCloud(look, user);
      expect(pulled.failed, 0);
      final summary = await builder().addLocal(plan, chosen: {cash.localId});
      expect(summary.combinedAccounts, 1);
      expect(summary.combinedCategories, plan.automatic.length);
      expect(summary.copied['transactions'], await count(b.db, 'transactions'));

      // One profile, the account's; this device's Cash is not kept.
      expect((await rows(target, 'profiles')).map((r) => r['id']), [
        a.profileId,
      ]);
      expect(
        await count(target, 'accounts'),
        await count(a.db, 'accounts') + await count(b.db, 'accounts') - 1,
      );
      expect(
        await count(target, 'categories'),
        await count(a.db, 'categories'),
      );
      expect(
        await count(target, 'transactions'),
        await count(a.db, 'transactions') + await count(b.db, 'transactions'),
      );
      expect(await balance(target, cash.cloudId), aCash + bCash);
      expect(
        await target
            .customSelect(
              'SELECT 1 FROM accounts WHERE id = ?',
              variables: [Variable(cash.localId)],
            )
            .get(),
        isEmpty,
      );
      // Every other account keeps its balance.
      for (final id in b.accountIds.values.where((i) => i != cash.localId)) {
        expect(await balance(target, id), await balance(b.db, id));
      }
      final everyBudget = await rows(target, 'budgets');
      expect(everyBudget.map((r) => r['profile_id']).toSet(), {a.profileId});

      // Uploaded on the next sync, nothing refused or held.
      final up = await sync(target).syncNow();
      expect(up.pushed.rejected, 0);
      expect(up.pushed.conflicts, 0);
      expect(up.pushed.applied, greaterThan(b.transactionIds.length));
      expect(await target.select(target.syncOutboxTable).get(), isEmpty);

      await syncA.syncNow();
      for (final t in [
        'accounts',
        'categories',
        'transactions',
        'ledger_entries',
        'budgets',
        'budget_lines',
      ]) {
        expect(await rows(a.db, t), await rows(target, t), reason: t);
      }
      expect(await balance(a.db, cash.cloudId), aCash + bCash);
    });

    test("the account's settings win, this device's fill the gaps, and "
        'device settings stay this device’s', () async {
      final sa = SettingsRepository(a.db, clock: sampleClock);
      await sa.write(
        SettingKeys.dateFormat,
        'dayFirst',
        scope: SettingScope.profile,
      );
      await syncA.syncNow();
      final sb = SettingsRepository(b.db, clock: sampleClock);
      await sb.write(
        SettingKeys.dateFormat,
        'iso',
        scope: SettingScope.profile,
      );
      await sb.write('test.only_here', 'yes', scope: SettingScope.profile);
      await sb.write(SettingKeys.theme, 'dark');
      await sb.write(SettingKeys.onboardingComplete, 'true');

      final look = await migration(b.db).look();
      await builder().fillFromCloud(look, user);
      await builder().addLocal(await migration(b.db).plan(look, b.profileId));
      expect(await setting(target, SettingKeys.dateFormat), 'dayFirst');
      expect(await setting(target, 'test.only_here'), 'yes');
      expect(await setting(target, SettingKeys.theme), 'dark');
      expect(await setting(target, SettingKeys.onboardingComplete), 'true');
    });

    test(
      'an exchange rate the account has for the same day is not copied',
      () async {
        Future<void> rate(CentsyDatabase db, String profile, String quote) =>
            ExchangeRateRepository(db, clock: sampleClock, ids: ids()).save(
              profile,
              ExchangeRate.parse(Currencies.usd, Currencies.php, quote),
              asOf: sampleToday,
              today: sampleToday,
            );
        await rate(a.db, a.profileId, '58.10');
        await syncA.syncNow();
        await rate(b.db, b.profileId, '57.90');

        final look = await migration(b.db).look();
        await builder().fillFromCloud(look, user);
        final summary = await builder().addLocal(
          await migration(b.db).plan(look, b.profileId),
        );
        expect(summary.skippedRates, 1);
        expect(summary.copied['exchange_rates'], 0);
        expect(await count(target, 'exchange_rates'), 1);
      },
    );
  });

  test('use cloud data: only the account\'s records, with this device\'s '
      'id and device settings', () async {
    final deviceB = await store(b.db).deviceId();
    await SettingsRepository(
      b.db,
      clock: sampleClock,
    ).write(SettingKeys.theme, 'dark');

    await builder().fillFromCloud(await migration(b.db).look(), user);
    for (final t in [
      'profiles',
      'accounts',
      'categories',
      'transactions',
      'ledger_entries',
      'budgets',
    ]) {
      expect(await rows(target, t), await rows(a.db, t), reason: t);
    }
    expect(await store(target).deviceId(), deviceB);
    expect(await store(target).linkedUser(), user);
    expect(await setting(target, SettingKeys.theme), 'dark');
    expect(await target.select(target.syncOutboxTable).get(), isEmpty);
    expect((await sync(target).syncNow()).pushed.applied, 0);
  });

  group('on files', () {
    late Directory dir;
    late File dbFile;
    late FakeKeyStore keys;
    late CentsyDatabase db;
    late SeededApp here;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('centsy_migration_');
      dbFile = File(p.join(dir.path, 'centsy.db'));
      keys = FakeKeyStore();
      db = await CentsyDatabase.open(dbFile, keys);
      here = await SeededApp.create(into: db);
    });

    tearDown(() async {
      await db.close();
      dir.deleteSync(recursive: true);
    });

    File pending() => BackupService.pendingRestoreFile(dbFile);
    Directory work() => Directory(p.join(dir.path, 'migration-work'));

    test('merge both is built beside this database, marked ready, and '
        "swapped in on the next open, keeping this device's under "
        'backups/', () async {
      final service = migration(db, file: dbFile, keys: keys);
      final look = await service.look();
      final plan = await service.plan(look, here.profileId);
      final mine = await count(db, 'transactions');
      final staged = await service.stageMerge(look, plan);
      expect(staged.merge, isNotNull);
      expect(staged.pulled.failed, 0);
      expect(
        (await rows(db, 'profiles')).map((r) => r['id']),
        [here.profileId],
        reason: 'this device is not touched',
      );

      await service.commit(staged);
      expect(pending().existsSync(), isTrue);
      expect(work().existsSync(), isFalse);

      await db.close();
      expect(BackupService.applyPendingRestore(dbFile), isTrue);
      db = await CentsyDatabase.open(dbFile, keys);
      expect((await rows(db, 'profiles')).map((r) => r['id']), [a.profileId]);
      expect(
        await count(db, 'transactions'),
        await count(a.db, 'transactions') + mine,
      );
      expect(await store(db).linkedUser(), user);
      final replaced = Directory(p.join(dir.path, 'backups'))
          .listSync()
          .map((f) => p.basename(f.path))
          .where((n) => n.startsWith('centsy.replaced.'));
      expect(replaced, isNotEmpty);
    });

    test('use cloud data is built and checked the same way', () async {
      final service = migration(db, file: dbFile, keys: keys);
      final staged = await service.stageCloudCopy(await service.look());
      expect(staged.merge, isNull);
      await service.commit(staged);
      await db.close();
      BackupService.applyPendingRestore(dbFile);
      db = await CentsyDatabase.open(dbFile, keys);
      expect(await rows(db, 'transactions'), await rows(a.db, 'transactions'));
    });

    test('a failed data check here blocks the merge; nothing is left '
        'behind', () async {
      await db.customStatement(
        'UPDATE ledger_entries SET amount_minor = amount_minor + 1 '
        'WHERE rowid = (SELECT MIN(rowid) FROM ledger_entries)',
      );
      final service = migration(db, file: dbFile, keys: keys);
      final look = await service.look();
      await expectLater(
        service.stageMerge(look, await service.plan(look, here.profileId)),
        throwsA(isA<MigrationBlockedException>()),
      );
      expect(work().existsSync(), isFalse);
      expect(pending().existsSync(), isFalse);
    });

    test('discarding throws the staged database away', () async {
      final service = migration(db, file: dbFile, keys: keys);
      await service.stageCloudCopy(await service.look());
      expect(work().existsSync(), isTrue);
      service.discard();
      expect(work().existsSync(), isFalse);
      expect(pending().existsSync(), isFalse);
    });

    test(
      'signed out, or linked to another account, nothing is built',
      () async {
        await expectLater(
          migration(db, file: dbFile, keys: keys, signedIn: null).look(),
          throwsA(
            isA<SyncFailure>().having(
              (f) => f.problem,
              'problem',
              SyncProblem.signedOut,
            ),
          ),
        );
        final look = await migration(db, file: dbFile, keys: keys).look();
        await store(db).link(otherUser);
        await expectLater(
          migration(db, file: dbFile, keys: keys).stageCloudCopy(look),
          throwsA(
            isA<SyncFailure>().having(
              (f) => f.problem,
              'problem',
              SyncProblem.otherAccount,
            ),
          ),
        );
        expect(work().existsSync(), isFalse);
      },
    );
  });
}
