import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_integrity_service.dart';
import 'package:centsy_finance_tracker/features/recurring/data/recurring_repository.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:centsy_finance_tracker/features/sync/application/guest_migration_service.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_service.dart';
import 'package:centsy_finance_tracker/features/sync/data/migration_builder.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_api.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../support/fake_key_store.dart';
import '../../support/fake_sync_server.dart';
import '../../support/ledger_harness.dart';

/// The Phase 5 acceptance matrix (CLOUD_SYNC_ARCHITECTURE §10, M5.8a):
/// each row as two devices ("android" and "windows": the sync code is the
/// same on both) on one account, writing through the app's own services,
/// against the server's rules in memory (FakeSyncServer). Every scenario
/// ends with both devices holding exactly the same synced data, nothing
/// queued, nothing held and a clean full data check, unless it says
/// otherwise. The same rows through the local Supabase are in
/// test/cloud/sync_matrix_live_test.dart.
///
/// Every agreement also checks each device's integrity digest against the
/// server's (M5.8b). Offline longer than tombstone retention ends in a
/// full resync (ADR-054).
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late FakeSyncServer server;
  final opened = <_Device>[];

  setUp(() => server = FakeSyncServer());

  tearDown(() async {
    for (final d in opened) {
      await d.close();
    }
    opened.clear();
  });

  _Device track(_Device d) {
    opened.add(d);
    return d;
  }

  /// A device with its own seeded ledger, its clock at [millis].
  Future<_Device> device(
    String name, {
    int millis = _base,
    CentsyDatabase? into,
  }) async => track(
    _Device(
      name,
      await LedgerHarness.create(into: into, millis: millis),
      server,
    ),
  );

  /// A device that starts empty and takes the account's data.
  Future<_Device> join(
    String name, {
    int millis = _base + 5000,
    CentsyDatabase? into,
  }) async {
    final db =
        into ??
        CentsyDatabase(NativeDatabase.memory(setup: configureConnection));
    final clock = FixedClock(millis);
    final store = SyncStore(
      db,
      clock: clock,
      ids: UuidV7Generator(clock: clock),
    );
    await store.link(_user);
    final first = await SyncService(
      store,
      server.api(_user),
      currentUserId: () => _user,
    ).syncNow();
    expect(first.pulled.failed, 0);
    return track(_Device(name, await LedgerHarness.attach(db, clock), server));
  }

  /// What two devices must agree on: every synced row except the local
  /// edit counter, and the profile-scope settings. A deletion carries no
  /// data (ADR-045), so of a deleted record the devices agree that it is
  /// deleted, not on what it last held: each keeps its own last version
  /// (restoring it sends the whole record again).
  Future<Map<String, List<Map<String, Object?>>>> shared(
    CentsyDatabase db,
  ) async => {
    for (final t in _syncedTables)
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
    'app_settings': [
      for (final r
          in await db
              .customSelect(
                "SELECT * FROM app_settings WHERE scope = 'profile' "
                'ORDER BY key',
              )
              .get())
        r.data,
    ],
  };

  Future<void> expectSame(_Device x, _Device y) async {
    expect(await shared(y.db), await shared(x.db));
    for (final d in [x, y]) {
      expect(await d.outbox(), 0, reason: '${d.name}: nothing queued');
      expect(
        await d.store.openIssues(),
        isEmpty,
        reason: '${d.name}: nothing held',
      );
      final check = await LedgerIntegrityService(d.db).check();
      expect(check.isHealthy, isTrue, reason: '${d.name}: data check');
      // And it holds what the server holds (CLOUD_SYNC §8, M5.8b).
      expect(
        (await d.service.checkNow()).integrity,
        IntegrityResult.ok,
        reason: '${d.name}: same digest as the server',
      );
    }
  }

  /// Both sync, twice each in turn, then must agree.
  Future<void> converge(_Device first, _Device second) async {
    for (var round = 0; round < 2; round++) {
      await first.sync();
      await second.sync();
    }
    await expectSame(first, second);
  }

  Matcher failsWith(SyncProblem problem) =>
      throwsA(isA<SyncFailure>().having((f) => f.problem, 'problem', problem));

  /// An edit stamped by [d]'s own clock, never behind the record's own
  /// stamp, as the app's repositories do.
  Future<void> edit(_Device d, String table, String id, String set) =>
      d.db.customStatement(
        'UPDATE $table SET $set, updated_at = max(updated_at, ?) '
        'WHERE id = ?',
        [d.h.clock.nowMillis(), id],
      );

  Future<Map<String, Object?>> row(_Device d, String table, String id) async =>
      (await d.db
              .customSelect(
                'SELECT * FROM $table WHERE id = ?',
                variables: [Variable(id)],
              )
              .getSingle())
          .data;

  Future<String> expense(_Device d, int minor, {String payee = 'Market'}) =>
      d.h.service.record(
        d.profile,
        ExpenseDraft(
          accountId: d.h.acct['cash']!,
          lines: [CategoryLine(d.h.cat['food']!, php(minor))],
          occurredOn: day,
          payee: payee,
        ),
      );

  Future<void> editExpense(
    _Device d,
    String id,
    int minor, {
    String payee = 'Market',
  }) => d.h.service.edit(
    d.profile,
    id,
    ExpenseDraft(
      accountId: d.h.acct['cash']!,
      lines: [CategoryLine(d.h.cat['food']!, php(minor))],
      occurredOn: day,
      payee: payee,
    ),
  );

  // -------------------------------------------------------------- rows

  group('Android → Windows', () {
    test('everything entered on Android reaches Windows exactly; later '
        'edits, deletions and new records follow', () async {
      final android = await device('android');
      final ids = await _enterEverything(android.h);
      await android.service.turnOn(android.profile);
      final windows = await join('windows');
      await expectSame(android, windows);

      final h = android.h;
      h.clock.advance(const Duration(minutes: 5));
      await h.service.edit(
        h.profile,
        ids['income']!,
        IncomeDraft(
          accountId: h.acct['bpi']!,
          lines: [CategoryLine(h.cat['salary']!, php(5200000))],
          occurredOn: day,
        ),
      );
      await h.service.delete(h.profile, ids['refund']!);
      await h.service.record(
        h.profile,
        TransferDraft(
          fromAccountId: h.acct['bpi']!,
          toAccountId: h.acct['gcash']!,
          amount: php(100000),
          occurredOn: day,
        ),
      );
      await edit(android, 'accounts', h.acct['cash']!, "name = 'Wallet'");
      await h.budgets.setLimit(
        profileId: h.profile,
        categoryId: h.cat['food']!,
        limit: php(900000),
        today: day,
      );
      await h.settings.write('date_style', 'us', scope: SettingScope.profile);
      await android.sync();

      final pulled = await windows.sync();
      expect(pulled.pulled.failed, 0);
      expect(pulled.pushed.applied, 0, reason: 'nothing comes back');
      await expectSame(android, windows);
      expect(await windows.h.ledger('gcash'), 100000);
      expect(await windows.h.ledger('bpi'), await android.h.ledger('bpi'));
    });
  });

  group('Windows → Android', () {
    test('what Windows enters, including a new account and category, '
        'reaches Android exactly', () async {
      final android = await device('android');
      await expense(android, 25000);
      await android.service.turnOn(android.profile);
      final windows = await join('windows');
      final h = windows.h;

      h.clock.advance(const Duration(hours: 1));
      final savings = await h.accountsRepo.create(
        profileId: h.profile,
        name: 'savings',
        kind: AccountKind.bank,
        currency: Currencies.php,
      );
      final pets = await h.addCategory(
        h.profile,
        'pets',
        CategoryKind.expense,
        parentId: h.cat['shopping'],
      );
      await h.service.record(
        h.profile,
        IncomeDraft(
          accountId: savings,
          lines: [CategoryLine(h.cat['salary']!, php(1000000))],
          occurredOn: day,
        ),
      );
      await h.service.record(
        h.profile,
        ExpenseDraft(
          accountId: savings,
          lines: [CategoryLine(pets, php(75000))],
          occurredOn: day,
        ),
      );
      await h.service.record(
        h.profile,
        TransferDraft(
          fromAccountId: savings,
          toAccountId: h.acct['cash']!,
          amount: php(50000),
          occurredOn: day,
        ),
      );
      await h.settings.write('date_style', 'iso', scope: SettingScope.profile);
      final up = await windows.sync();
      expect(up.pushed.rejected, 0);

      final down = await android.sync();
      expect(down.pulled.failed, 0);
      await expectSame(android, windows);
      expect(
        (await android.h.repo.ledgerBalance(
          savings,
          Currencies.php,
        )).minorUnits,
        1000000 - 75000 - 50000,
      );
      expect(await android.h.ledger('cash'), -25000 + 50000);
    });
  });

  group('the same transaction edited on both at once', () {
    late _Device android;
    late _Device windows;
    late String id;

    setUp(() async {
      android = await device('android');
      id = await expense(android, 25000);
      await android.service.turnOn(android.profile);
      windows = await join('windows');
    });

    /// Both edit before either syncs; Android syncs first, so Windows
    /// holds the conflict, both versions kept, and does not resend it.
    Future<SyncConflictRow> bothEdit() async {
      android.h.clock.advance(const Duration(minutes: 1));
      windows.h.clock.advance(const Duration(minutes: 2));
      await editExpense(android, id, 30000, payee: 'Android');
      await editExpense(windows, id, 40000, payee: 'Windows');
      expect((await android.sync()).pushed.applied, 1);
      final r = await windows.sync();
      expect(r.pushed.conflicts, 1);
      final issue = (await windows.store.openIssues()).single;
      expect(issue.entityId, id);
      expect(issue.remotePayload, contains('Android'));
      expect(issue.localPayload, contains('Windows'));
      final pushes = server.pushCalls;
      await windows.sync();
      expect(server.pushCalls, pushes, reason: 'held, not resent');
      expect(await windows.h.ledger('cash'), -40000, reason: 'kept here');
      expect(await android.h.ledger('cash'), -30000);
      return issue;
    }

    test('keep mine: Windows\'s version on both', () async {
      final issue = await bothEdit();
      await windows.store.resolve(issue.id, SyncChoice.keepMine);
      await converge(windows, android);
      expect(await android.h.ledger('cash'), -40000);
      expect((await row(android, 'transactions', id))['payee'], 'Windows');
    });

    test('keep theirs: Android\'s version on both', () async {
      final issue = await bothEdit();
      await windows.store.resolve(issue.id, SyncChoice.keepTheirs);
      await converge(windows, android);
      expect(await windows.h.ledger('cash'), -30000);
      expect((await row(windows, 'transactions', id))['payee'], 'Android');
    });

    test('keep both: both versions on both, as two transactions', () async {
      final issue = await bothEdit();
      final copy = await windows.store.resolve(issue.id, SyncChoice.keepBoth);
      await converge(windows, android);
      expect(await android.h.ledger('cash'), -70000);
      expect((await row(android, 'transactions', copy!))['payee'], 'Windows');
      expect(await android.h.count('transactions', 'deleted_at IS NULL'), 2);
    });
  });

  group('offline edits on both, then reconnect', () {
    test('everything from both arrives, changes to different fields of a '
        'record combine, and both end the same', () async {
      final android = await device('android');
      final first = await expense(android, 25000);
      await android.service.turnOn(android.profile);
      final windows = await join('windows');
      final shopping = android.h.cat['shopping']!;

      server.offline = true;
      for (var i = 1; i <= 5; i++) {
        android.h.clock.advance(const Duration(hours: 3));
        await expense(android, 1000 * i, payee: 'Android $i');
      }
      await edit(android, 'categories', shopping, "name = 'Shops'");
      for (var i = 1; i <= 3; i++) {
        windows.h.clock.advance(const Duration(hours: 5));
        await windows.h.service.record(
          windows.profile,
          IncomeDraft(
            accountId: windows.h.acct['bpi']!,
            lines: [CategoryLine(windows.h.cat['salary']!, php(100000 * i))],
            occurredOn: day,
          ),
        );
      }
      await windows.h.service.delete(windows.profile, first);
      windows.h.clock.advance(const Duration(minutes: 1));
      await edit(windows, 'categories', shopping, 'color = 255');
      await windows.h.budgets.setLimit(
        profileId: windows.profile,
        categoryId: windows.h.cat['food']!,
        limit: php(500000),
        today: day,
      );

      await expectLater(android.sync(), failsWith(SyncProblem.offline));
      await expectLater(windows.sync(), failsWith(SyncProblem.offline));
      expect(await android.outbox(), 6, reason: 'nothing lost');
      expect(await windows.outbox(), 6);

      server.offline = false;
      await converge(windows, android);
      final category = await row(android, 'categories', shopping);
      expect((category['name'], category['color']), ('Shops', 255));
      expect(await android.h.count('transactions', 'deleted_at IS NULL'), 8);
      expect(await android.h.ledger('cash'), -15000);
      expect(await android.h.ledger('bpi'), 600000);
    });
  });

  group('deleted on one, edited on the other', () {
    late _Device android;
    late _Device windows;
    late String id;

    setUp(() async {
      android = await device('android');
      id = await expense(android, 25000);
      await android.service.turnOn(android.profile);
      windows = await join('windows');
      android.h.clock.advance(const Duration(minutes: 1));
      windows.h.clock.advance(const Duration(minutes: 2));
    });

    Future<SyncConflictRow> androidDeletesFirst() async {
      await android.h.service.delete(android.profile, id);
      await editExpense(windows, id, 40000, payee: 'Windows');
      await android.sync();
      expect((await windows.sync()).pushed.conflicts, 1);
      final issue = (await windows.store.openIssues()).single;
      expect(issue.remoteDeleted, isTrue);
      return issue;
    }

    test('Android deleted first: keep mine brings Windows\'s edit back on '
        'both', () async {
      final issue = await androidDeletesFirst();
      await windows.store.resolve(issue.id, SyncChoice.keepMine);
      await converge(windows, android);
      expect((await row(android, 'transactions', id))['deleted_at'], isNull);
      expect(await android.h.ledger('cash'), -40000);
    });

    test('Android deleted first: keep theirs deletes it on both', () async {
      final issue = await androidDeletesFirst();
      await windows.store.resolve(issue.id, SyncChoice.keepTheirs);
      await converge(windows, android);
      expect((await row(windows, 'transactions', id))['deleted_at'], isNotNull);
      expect(await windows.h.ledger('cash'), 0);
    });

    test('Windows edited first: Android\'s deletion is held; keep theirs '
        'brings the edit back on Android', () async {
      await editExpense(windows, id, 40000, payee: 'Windows');
      await windows.sync();
      await android.h.service.delete(android.profile, id);
      expect((await android.sync()).pushed.conflicts, 1);
      final issue = (await android.store.openIssues()).single;
      expect(issue.localPayload, isNull, reason: 'deleted here');
      await android.store.resolve(issue.id, SyncChoice.keepTheirs);
      await converge(android, windows);
      expect((await row(android, 'transactions', id))['deleted_at'], isNull);
      expect(await android.h.ledger('cash'), -40000);
    });
  });

  group('a push interrupted part-way (the app killed mid-batch)', () {
    late Directory dir;
    late File file;
    late FakeKeyStore keys;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('centsy_matrix_');
      file = File(p.join(dir.path, 'centsy.db'));
      keys = FakeKeyStore();
    });

    tearDown(() async {
      for (final d in opened) {
        await d.close();
      }
      opened.clear();
      dir.deleteSync(recursive: true);
    });

    /// Android on its encrypted file, opened again as after a restart.
    Future<_Device> reopen(_Device killed) async {
      await killed.close();
      opened.remove(killed);
      final db = await CentsyDatabase.open(file, keys);
      final clock = FixedClock(killed.h.clock.millis + 60000);
      return track(
        _Device('android', await LedgerHarness.attach(db, clock), server),
      );
    }

    /// Android on a file with 230 expenses: turning sync on sends two
    /// batches (at most 200 changes each).
    Future<_Device> bigAndroid() async {
      final android = await device(
        'android',
        into: await CentsyDatabase.open(file, keys),
      );
      for (var i = 1; i <= 230; i++) {
        await expense(android, 100 * i, payee: 'Shop $i');
      }
      return android;
    }

    test('killed after the server applied the second batch: the next start '
        'sends the same changes again, which are applied once', () async {
      var android = await bigAndroid();
      server.loseAnswerOfPush = server.pushCalls + 2;
      await expectLater(
        android.service.turnOn(android.profile),
        failsWith(SyncProblem.offline),
      );
      final sent = server.changeIds(_user).toList();
      expect(sent.length, greaterThan(230));
      final versions = server.lastVersion(_user);
      expect(versions, sent.length, reason: 'both batches were applied');

      android = await reopen(android);
      await android.sync();
      final again = server.changeIds(_user).sublist(sent.length);
      expect(
        again.take(sent.length - 200),
        sent.skip(200),
        reason: 'the second batch, resent as it was',
      );
      expect(server.lastVersion(_user), versions, reason: 'applied once');

      final windows = await join('windows');
      await expectSame(android, windows);
      expect(await windows.h.count('transactions'), 230);
    });

    test('migration idempotency (TESTING_STRATEGY §5): the first upload of '
        "this device's data killed at every step, then run again, ends with "
        "the device's digest equal to the server's and every change applied "
        'once', () async {
      // Each step of turning sync on: looking at the account, each batch
      // (its answer lost, or never arriving), the pull, and the check.
      final kills = <String, void Function()>{
        'looking at the account': () => server.dropPull = server.pullCalls + 1,
        'batch 1 answer lost': () =>
            server.loseAnswerOfPush = server.pushCalls + 1,
        'batch 1 never arrived': () => server.dropPush = server.pushCalls + 1,
        'batch 2 answer lost': () =>
            server.loseAnswerOfPush = server.pushCalls + 2,
        'batch 2 never arrived': () => server.dropPush = server.pushCalls + 2,
        'the pull': () => server.dropPull = server.pullCalls + 2,
        'the check': () => server.dropDigest = server.digestCalls + 1,
      };
      var n = 0;
      for (final MapEntry(key: step, value: kill) in kills.entries) {
        server = FakeSyncServer();
        file = File(p.join(dir.path, 'migration ${n++}.db'));
        var android = await device(
          'android',
          into: await CentsyDatabase.open(file, keys),
        );
        for (var i = 1; i <= 205; i++) {
          await expense(android, 100 * i, payee: 'Shop $i');
        }
        kill();
        await expectLater(
          android.service.turnOn(android.profile),
          failsWith(SyncProblem.offline),
          reason: step,
        );
        android = await reopen(android);
        if (await android.store.syncedProfileId() == null) {
          await android.service.turnOn(android.profile);
        } else {
          await android.sync();
        }
        final checked = await android.service.checkNow();
        expect(checked.integrity, IntegrityResult.ok, reason: step);
        expect(await android.outbox(), 0, reason: step);
        final records = server.lastVersion(_user);
        final local = await android.store.localDigest();
        final synced = local.digest.entities.values.fold(
          0,
          (n, part) => n + part.count,
        );
        expect(records, synced, reason: '$step: each applied once');
        await android.close();
        opened.remove(android);
      }
    });

    test('killed before the second batch reached the server: it is sent on '
        'the next start', () async {
      var android = await bigAndroid();
      server.dropPush = server.pushCalls + 2;
      await expectLater(
        android.service.turnOn(android.profile),
        failsWith(SyncProblem.offline),
      );
      expect(server.lastVersion(_user), 200);

      android = await reopen(android);
      await android.sync();
      final ids = server.changeIds(_user);
      expect(ids.toSet().length, ids.length, reason: 'nothing sent twice');

      final windows = await join('windows');
      await expectSame(android, windows);
      expect(await windows.h.count('transactions'), 230);
    });

    test('killed while pulling the pages: nothing of that pull is written; '
        'the next sync gets it all', () async {
      final android = await device('android');
      await _enterEverything(android.h);
      await android.service.turnOn(android.profile);

      final db = await CentsyDatabase.open(file, keys);
      final clock = FixedClock(_base + 5000);
      final store = SyncStore(
        db,
        clock: clock,
        ids: UuidV7Generator(clock: clock),
      );
      await store.link(_user);
      server.dropPull = server.pullCalls + 3;
      await expectLater(
        SyncService(
          store,
          server.api(_user),
          currentUserId: () => _user,
          pageSize: 7,
        ).syncNow(),
        failsWith(SyncProblem.offline),
      );
      await db.close();

      final again = await CentsyDatabase.open(file, keys);
      final store2 = SyncStore(
        again,
        clock: clock,
        ids: UuidV7Generator(clock: clock),
      );
      expect(await again.select(again.transactionTable).get(), isEmpty);
      expect(await store2.pullCursor(), 0);
      final r = await SyncService(
        store2,
        server.api(_user),
        currentUserId: () => _user,
        pageSize: 7,
      ).syncNow();
      expect(r.pulled.failed, 0);
      final windows = track(
        _Device('windows', await LedgerHarness.attach(again, clock), server),
      );
      await expectSame(android, windows);
    });
  });

  group('the same batch sent twice', () {
    test('a batch whose answer was lost is sent again unchanged and '
        'answered as a duplicate: no version is spent twice, and an edit '
        'made meanwhile goes next', () async {
      final android = await device('android');
      final ids = await _enterEverything(android.h);
      await android.service.turnOn(android.profile);
      final windows = await join('windows');

      android.h.clock.advance(const Duration(minutes: 1));
      await edit(android, 'transactions', ids['expense']!, "memo = 'one'");
      await edit(android, 'categories', ids['sub']!, "name = 'treats'");
      await edit(android, 'accounts', android.h.acct['gcash']!, 'color = 1');
      server.loseAnswerOfPush = server.pushCalls + 1;
      await expectLater(android.sync(), failsWith(SyncProblem.offline));
      final lost = server.changeIds(_user).toList();
      final versions = server.lastVersion(_user);

      android.h.clock.advance(const Duration(minutes: 1));
      await edit(android, 'transactions', ids['expense']!, "memo = 'two'");
      final r = await android.sync();
      expect(r.pushed.conflicts, 0);
      final next = server.changeIds(_user).sublist(lost.length);
      expect(next.take(3), lost.skip(lost.length - 3), reason: 'resent as is');
      expect(
        server.lastVersion(_user),
        versions + 1,
        reason: 'only the later edit takes a new version',
      );

      await converge(android, windows);
      expect(
        (await row(windows, 'transactions', ids['expense']!))['memo'],
        'two',
      );
    });

    test('sent again after the server forgot its answers (30 days later): '
        'its own changes come back as the server copy and settle by '
        'themselves', () async {
      final android = await device('android');
      final id = await expense(android, 25000);
      await android.service.turnOn(android.profile);
      final windows = await join('windows');

      android.h.clock.advance(const Duration(minutes: 1));
      await editExpense(android, id, 31000, payee: 'Edited');
      await edit(
        android,
        'categories',
        android.h.cat['food']!,
        "name = 'Meals'",
      );
      server.loseAnswerOfPush = server.pushCalls + 1;
      await expectLater(android.sync(), failsWith(SyncProblem.offline));
      final versions = server.lastVersion(_user);
      server.forgetAnswers(_user);

      await android.sync();
      expect(server.lastVersion(_user), versions);
      expect(
        await android.store.settledAutomatically(0),
        isEmpty,
        reason: 'not a conflict, so not in the sync log',
      );
      await converge(android, windows);
      expect(await windows.h.ledger('cash'), -31000);
      expect(
        (await row(windows, 'categories', android.h.cat['food']!))['name'],
        'Meals',
      );
    });

    test('sent again after the server forgot its answers, with a newer '
        'edit made meanwhile: the newer edit goes on top, nothing '
        'held', () async {
      final android = await device('android');
      final id = await expense(android, 25000);
      await android.service.turnOn(android.profile);
      final windows = await join('windows');

      android.h.clock.advance(const Duration(minutes: 1));
      await editExpense(android, id, 31000, payee: 'Edited');
      server.loseAnswerOfPush = server.pushCalls + 1;
      await expectLater(android.sync(), failsWith(SyncProblem.offline));
      server.forgetAnswers(_user);
      android.h.clock.advance(const Duration(minutes: 1));
      await editExpense(android, id, 32000, payee: 'Newer');

      final r = await android.sync();
      expect(r.pushed.conflicts, 1, reason: 'the resend, settled');
      await converge(android, windows);
      expect(await windows.h.ledger('cash'), -32000);
      expect((await row(windows, 'transactions', id))['payee'], 'Newer');
    });
  });

  group('guest migration', () {
    test('fresh: nothing is queued before sync is on; an empty account gets '
        'everything as the first upload and a second device gets it '
        'all', () async {
      final android = await device('android');
      await _enterEverything(android.h);
      expect(await android.outbox(), 0, reason: 'guest data is not queued');
      final first = await android.service.turnOn(android.profile);
      expect(first.pushed.rejected, 0);
      expect(server.lastVersion(_user), first.pushed.applied);
      final windows = await join('windows');
      await expectSame(android, windows);
    });

    Future<(_Device, _Device, GuestMigrationService, CloudLook)>
    accountWithOtherData() async {
      final android = await device('android');
      await expense(android, 4200);
      await android.service.turnOn(android.profile);

      // Windows used Centsy as a guest: the same starter names, other ids.
      final windows = await device('windows', millis: _base + 3600000);
      await expense(windows, 1000, payee: 'Windows');
      await expectLater(
        windows.service.turnOn(windows.profile),
        failsWith(SyncProblem.cloudHasOtherData),
      );
      final migration = GuestMigrationService(
        db: windows.db,
        api: server.api(_user),
        currentUserId: () => _user,
        databaseFile: File('unused.db'),
        keyStore: FakeKeyStore(),
        clock: windows.h.clock,
        ids: windows.h.ids,
      );
      return (android, windows, migration, await migration.look());
    }

    /// The database a choice builds (on the device it is staged beside
    /// the current one and swapped in on the next open; that is tested in
    /// guest_migration_test.dart).
    Future<(_Device, MigrationBuilder)> built(_Device windows) async {
      final target = CentsyDatabase(
        NativeDatabase.memory(setup: configureConnection),
      );
      final builder = MigrationBuilder(
        source: windows.db,
        target: target,
        clock: windows.h.clock,
        ids: windows.h.ids,
      );
      return (
        _Device(
          'windows (rebuilt)',
          LedgerHarness.unseeded(target, windows.h.clock),
          server,
        ),
        builder,
      );
    }

    test('existing cloud, merge both: both devices hold both devices\' '
        'data, the matching account combined', () async {
      final (android, windows, migration, look) = await accountWithOtherData();
      final plan = await migration.plan(look, windows.profile);
      final cash = plan.offered.singleWhere(
        (m) => m.localId == windows.h.acct['cash'],
      );
      final (merged, builder) = await built(windows);
      track(merged);
      expect((await builder.fillFromCloud(look, _user)).failed, 0);
      await builder.addLocal(plan, chosen: {cash.localId});
      await merged.attachNames();

      await converge(merged, android);
      expect(await android.h.ledger('cash'), -4200 - 1000);
      expect(await android.h.count('transactions'), 2);
    });

    test("existing cloud, use your account's data: Windows holds exactly "
        "the account's data", () async {
      final (android, windows, migration, look) = await accountWithOtherData();
      final deviceId = await windows.store.deviceId();
      final (copy, builder) = await built(windows);
      track(copy);
      expect((await builder.fillFromCloud(look, _user)).failed, 0);
      await copy.attachNames();
      await converge(copy, android);
      expect(await copy.h.ledger('cash'), -4200);
      expect(await copy.h.count('transactions', "payee = 'Windows'"), 0);
      expect(await copy.store.deviceId(), deviceId, reason: 'same device');
    });
  });

  group('reinstall and recovery', () {
    test('reinstalled: the new install takes the account\'s data and syncs '
        'both ways again; only what was never synced is gone', () async {
      final android = await device('android');
      await _enterEverything(android.h);
      await android.service.turnOn(android.profile);
      var windows = await join('windows');
      final oldDevice = await windows.store.deviceId();
      final kept = await expense(windows, 5000, payee: 'Synced');
      await windows.sync();
      await android.sync();
      await expense(windows, 7000, payee: 'Never synced');

      // Uninstalled: the database is gone. The new install starts as a
      // guest, then signs in to the same account.
      await windows.close();
      opened.remove(windows);
      final fresh = await device('windows', millis: _base + 86400000);
      await expectLater(
        fresh.service.turnOn(fresh.profile),
        failsWith(SyncProblem.cloudHasOtherData),
      );
      final look = await GuestMigrationService(
        db: fresh.db,
        api: server.api(_user),
        currentUserId: () => _user,
        databaseFile: File('unused.db'),
        keyStore: FakeKeyStore(),
        clock: fresh.h.clock,
        ids: fresh.h.ids,
      ).look();
      final target = CentsyDatabase(
        NativeDatabase.memory(setup: configureConnection),
      );
      await MigrationBuilder(
        source: fresh.db,
        target: target,
        clock: fresh.h.clock,
        ids: fresh.h.ids,
      ).fillFromCloud(look, _user);
      windows = track(
        _Device(
          'windows',
          await LedgerHarness.attach(target, fresh.h.clock),
          server,
        ),
      );
      expect(await windows.store.deviceId(), isNot(oldDevice));
      await expectSame(android, windows);
      expect((await row(windows, 'transactions', kept))['payee'], 'Synced');
      expect(
        await windows.h.count('transactions', "payee = 'Never synced'"),
        0,
      );

      windows.h.clock.advance(const Duration(minutes: 1));
      await edit(windows, 'transactions', kept, "memo = 'after reinstall'");
      await converge(windows, android);
      expect(
        (await row(android, 'transactions', kept))['memo'],
        'after reinstall',
      );
    });

    test('restored from an older backup of itself: the device catches up '
        'with the account, and changes the backup still had queued settle '
        'against what the server already has', () async {
      final dir = Directory.systemTemp.createTempSync('centsy_matrix_');
      addTearDown(() async {
        for (final d in opened) {
          await d.close();
        }
        opened.clear();
        dir.deleteSync(recursive: true);
      });
      final file = File(p.join(dir.path, 'centsy.db'));
      final backup = File(p.join(dir.path, 'backup.db'));
      final keys = FakeKeyStore();

      final android = await device('android');
      final id = await expense(android, 25000);
      await android.service.turnOn(android.profile);
      var windows = await join(
        'windows',
        into: await CentsyDatabase.open(file, keys),
      );
      Future<_Device> reopen() async {
        final clock = FixedClock(windows.h.clock.millis + 60000);
        await windows.close();
        opened.remove(windows);
        return track(
          _Device(
            'windows',
            await LedgerHarness.attach(
              await CentsyDatabase.open(file, keys),
              clock,
            ),
            server,
          ),
        );
      }

      // An edit queued, then the backup is taken.
      windows.h.clock.advance(const Duration(minutes: 1));
      await editExpense(windows, id, 26000, payee: 'Queued');
      await edit(windows, 'categories', windows.h.cat['food']!, 'color = 7');
      await windows.close();
      file.copySync(backup.path);
      windows = await reopen();

      // Life goes on: the queued edit is sent, both devices add more.
      await windows.sync();
      android.h.clock.advance(const Duration(hours: 1));
      await edit(
        android,
        'categories',
        android.h.cat['shopping']!,
        "name = 'Shops'",
      );
      final later = await expense(android, 9000, payee: 'Later');
      await android.sync();
      await windows.sync();
      final mine = await expense(windows, 3000, payee: 'Mine');
      await windows.sync();

      // Restored: the backup replaces the file.
      await windows.close();
      backup.copySync(file.path);
      windows = await reopen();
      expect(await windows.h.count('transactions'), 1);

      await converge(windows, android);
      expect((await row(windows, 'transactions', later))['payee'], 'Later');
      expect((await row(windows, 'transactions', mine))['payee'], 'Mine');
      expect((await row(android, 'transactions', id))['payee'], 'Queued');
      expect(await android.h.ledger('cash'), -26000 - 9000 - 3000);
    });
  });

  group('clock skew of ±2 days', () {
    late _Device android;
    late _Device windows;
    late String id;
    late String goal;
    late String allocation;

    // Android's clock runs 2 days ahead, Windows's 2 days behind.
    setUp(() async {
      android = await device('android', millis: _base + _twoDays);
      final h = android.h;
      id = await expense(android, 25000);
      await h.settings.write('date_style', 'iso', scope: SettingScope.profile);
      await h.budgets.setLimit(
        profileId: h.profile,
        categoryId: h.cat['food']!,
        limit: php(800000),
        today: day,
      );
      goal = await h.goals.create(
        profileId: h.profile,
        name: 'Trip',
        target: php(3000000),
        mode: GoalMode.allocations,
      );
      allocation = await h.goals.allocate(
        profileId: h.profile,
        goalId: goal,
        amount: php(100000),
        on: day,
      );
      await android.service.turnOn(android.profile);
      windows = await join('windows', millis: _base - _twoDays);
    });

    test('what the device ahead made can be changed, deleted and restored '
        'on the device behind, whose clock reads before it was made', () async {
      final h = windows.h;
      await h.budgets.setLimit(
        profileId: h.profile,
        categoryId: h.cat['food']!,
        limit: php(900000),
        today: day,
      );
      await h.goals.update(
        profileId: h.profile,
        id: goal,
        name: 'Japan',
        target: php(4000000),
      );
      await h.goals.removeAllocation(h.profile, allocation);
      await h.goals.delete(h.profile, goal);
      await h.goals.restore(h.profile, goal);
      await h.profiles.setBaseCurrency(h.profile, Currencies.usd);
      await editExpense(windows, id, 26000);
      await h.budgets.removeLimit(
        profileId: h.profile,
        categoryId: h.cat['food']!,
      );
      expect((await windows.sync()).pushed.rejected, 0);
      await converge(android, windows);
      expect((await row(android, 'savings_goals', goal))['name'], 'Japan');
      expect(
        (await row(android, 'goal_allocations', allocation))['deleted_at'],
        isNotNull,
      );
      expect(
        (await row(android, 'profiles', android.profile))['base_currency'],
        'USD',
      );
      expect(await android.h.ledger('cash'), -26000);
    });

    test('edits made one after another always end with the newest, '
        'whichever device\'s clock is behind', () async {
      final food = android.h.cat['food']!;
      await edit(android, 'categories', food, "name = 'Meals'");
      await android.h.settings.write(
        'date_style',
        'us',
        scope: SettingScope.profile,
      );
      await android.sync();
      await windows.sync();

      // Later in real time, but stamped 4 days earlier than Android's.
      windows.h.clock.advance(const Duration(hours: 1));
      await edit(windows, 'categories', food, "name = 'Dining'");
      await edit(
        windows,
        'accounts',
        windows.h.acct['cash']!,
        "name = 'Purse'",
      );
      await windows.h.settings.write(
        'date_style',
        'eu',
        scope: SettingScope.profile,
      );
      await windows.sync();
      await converge(android, windows);
      expect((await row(android, 'categories', food))['name'], 'Dining');
      expect(
        (await row(android, 'accounts', android.h.acct['cash']!))['name'],
        'Purse',
      );
      expect(await android.h.settings.read('date_style'), 'eu');
    });

    test('a transaction edited on both is held whatever the clocks say; '
        'nothing is overwritten', () async {
      windows.h.clock.advance(const Duration(hours: 1));
      await editExpense(windows, id, 40000, payee: 'Windows');
      await editExpense(android, id, 30000, payee: 'Android');
      await windows.sync();
      expect((await android.sync()).pushed.conflicts, 1);
      final issue = (await android.store.openIssues()).single;
      expect(await android.h.ledger('cash'), -30000);
      expect(await windows.h.ledger('cash'), -40000);
      await android.store.resolve(issue.id, SyncChoice.keepTheirs);
      await converge(android, windows);
      expect(await android.h.ledger('cash'), -40000);
    });

    test('a category renamed on both at once settles by the clock stamps, '
        'the same on both devices', () async {
      final food = android.h.cat['food']!;
      windows.h.clock.advance(const Duration(hours: 1));
      await edit(windows, 'categories', food, "name = 'Dining'");
      await edit(android, 'categories', food, "name = 'Meals'");
      await windows.sync();
      await converge(android, windows);
      // The device ahead stamps later, so its edit wins even though
      // Windows's was made later in real time (CLOUD_SYNC §4: stamps
      // order edits that did not see each other).
      expect((await row(windows, 'categories', food))['name'], 'Meals');
    });

    test('a deletion from the device ahead, undone on the device behind, '
        'stays undone on both', () async {
      await android.h.service.delete(android.profile, id);
      await android.sync();
      await windows.sync();
      expect((await row(windows, 'transactions', id))['deleted_at'], isNotNull);

      windows.h.clock.advance(const Duration(minutes: 1));
      await windows.h.service.restore(windows.profile, id);
      await windows.sync();
      await converge(android, windows);
      expect((await row(android, 'transactions', id))['deleted_at'], isNull);
      expect(await android.h.ledger('cash'), -25000);
    });
  });

  group('offline longer than tombstone retention', () {
    late _Device android;
    late _Device windows;
    late Map<String, String> ids;

    /// Windows is away (having changed the income with [awayEdit]) while
    /// Android deletes the refund and the income; 180 days pass and the
    /// server drops their tombstones; Android adds an expense.
    Future<void> away({bool awayEdit = false}) async {
      android = await device('android');
      ids = await _enterEverything(android.h);
      await android.service.turnOn(android.profile);
      windows = await join('windows');
      if (awayEdit) {
        await edit(windows, 'transactions', ids['income']!, "memo = 'away'");
      }
      await android.h.service.delete(android.profile, ids['refund']!);
      await android.h.service.delete(android.profile, ids['income']!);
      await android.sync();
      server.pruneTombstones(_user, through: server.lastVersion(_user));
      await expense(android, 1200, payee: 'After');
      await android.sync();
    }

    test('the device resyncs in full by itself: what was deleted elsewhere '
        'is deleted here (not sent back), what is new arrives, and both '
        'agree', () async {
      await away();
      final report = await windows.sync();
      expect(report.resync, isNotNull);
      expect(report.resync!.deleted, 2);
      expect(report.resync!.held, 0);
      expect(report.integrity, IntegrityResult.ok);
      expect(await windows.store.resyncRequired(), isFalse);
      final refund = await row(windows, 'transactions', ids['refund']!);
      expect(refund['deleted_at'], isNotNull);
      expect(refund['server_version'], isNull);
      expect(server.record(_user, 'transaction', ids['refund']!), isNull);
      await converge(android, windows);
      expect(await windows.h.ledger('cash'), await android.h.ledger('cash'));
      expect(await windows.h.ledger('bpi'), await android.h.ledger('bpi'));
    });

    test('a transaction changed on the device away and deleted elsewhere is '
        'held as such; keep theirs deletes it on both', () async {
      await away(awayEdit: true);
      final report = await windows.sync();
      expect(report.resync!.held, 1);
      final [held] = await windows.store.openIssues();
      expect(held.entityId, ids['income']);
      expect(held.remoteDeleted, isTrue);
      expect(held.remoteVersion, isNull);
      expect(SyncStore.choicesFor(held), {
        SyncChoice.keepMine,
        SyncChoice.keepTheirs,
        SyncChoice.keepBoth,
      });
      await windows.store.resolve(held.id, SyncChoice.keepTheirs);
      await converge(android, windows);
      final income = await row(windows, 'transactions', ids['income']!);
      expect(income['deleted_at'], isNotNull);
      expect(server.record(_user, 'transaction', ids['income']!), isNull);
    });

    test('keep mine sends it back as new: live again on both', () async {
      await away(awayEdit: true);
      await windows.sync();
      final [held] = await windows.store.openIssues();
      await windows.store.resolve(held.id, SyncChoice.keepMine);
      await converge(android, windows);
      final income = await row(android, 'transactions', ids['income']!);
      expect(income['deleted_at'], isNull);
      expect(income['memo'], 'away');
      expect(await android.h.ledger('bpi'), await windows.h.ledger('bpi'));
    });

    test('a full resync cut while pulling writes nothing and stays '
        'required; the next sync makes it', () async {
      await away();
      final before = await shared(windows.db);
      // The incremental pull answers resync; the full pull is cut.
      server.dropPull = server.pullCalls + 2;
      await expectLater(windows.sync(), failsWith(SyncProblem.offline));
      expect(await windows.store.resyncRequired(), isTrue);
      expect(await shared(windows.db), before);

      final report = await windows.sync();
      expect(report.resync, isNotNull, reason: 'made first, before pushing');
      expect(await windows.store.resyncRequired(), isFalse);
      await converge(android, windows);
    });
  });

  group('the server restored to an older state', () {
    test('a device ahead of it resyncs in full and sends again what the '
        'server lost, deleting nothing; a device whose cursor the server '
        'has reached again is repaired by its integrity check', () async {
      final android = await device('android');
      final ids = await _enterEverything(android.h);
      await android.service.turnOn(android.profile);
      final windows = await join('windows');
      final backup = server.snapshot(_user);

      final lost = await expense(android, 3000, payee: 'Lost');
      await android.sync();
      await windows.sync();
      windows.h.clock.advance(const Duration(minutes: 1));
      await edit(windows, 'categories', ids['sub']!, "name = 'Treats'");
      await windows.sync();
      await android.sync();

      server.restore(_user, backup);
      expect(server.record(_user, 'transaction', lost), isNull);
      final report = await android.sync();
      expect(report.resync, isNotNull);
      expect(report.resync!.deleted, 0);
      expect(report.resync!.resent, greaterThanOrEqualTo(2));

      // Android's sends brought the server's counter back to Windows's
      // cursor: the server cannot tell Windows its versions were reused.
      expect(await windows.store.pullCursor(), server.lastVersion(_user));
      expect((await windows.sync()).resync, isNull);
      final check = await windows.service.checkNow();
      expect(check.integrity, IntegrityResult.repaired);
      expect(
        (await windows.store.integrityStatus())!.entities,
        containsAll(['category', 'transaction']),
      );
      await converge(android, windows);
      expect(server.record(_user, 'transaction', lost), isNotNull);
      expect((await row(android, 'categories', ids['sub']!))['name'], 'Treats');
    });
  });
}

const _user = '0190aaaa-0000-7000-8000-000000000001';
const _base = 1763700000000;
const _twoDays = 2 * Duration.millisecondsPerDay;

const _syncedTables = [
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

/// One device: its ledger (written through the app's services), its sync
/// store and its sync service on [_user].
final class _Device {
  _Device(this.name, this.h, FakeSyncServer server)
    : store = SyncStore(h.db, clock: h.clock, ids: h.ids) {
    service = SyncService(
      store,
      server.api(_user),
      currentUserId: () => _user,
      pageSize: 50,
    );
  }

  final String name;
  final LedgerHarness h;
  final SyncStore store;
  late final SyncService service;
  var _closed = false;

  CentsyDatabase get db => h.db;
  String get profile => h.profile;

  Future<SyncReport> sync() => service.syncNow();

  Future<int> outbox() async =>
      (await db.select(db.syncOutboxTable).get()).length;

  /// Reads the profile, accounts and categories again (after a build).
  Future<void> attachNames() => h.reload();

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await h.close();
  }
}

/// One of every synced kind (as sync_test.dart).
Future<Map<String, String>> _enterEverything(LedgerHarness a) async {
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
  await a.goals.allocate(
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
  await a.settings.write('date_style', 'iso', scope: SettingScope.profile);
  await a.settings.write('theme', 'dark'); // device scope: never synced
  return ids;
}
