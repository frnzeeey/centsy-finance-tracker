import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/auth/application/account_deletion_providers.dart';
import 'package:centsy_finance_tracker/features/auth/application/account_deletion_service.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/account_deletion_api.dart';
import 'package:centsy_finance_tracker/features/auth/data/backend_config.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_api.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_key_store.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_service.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_api.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_digest.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/fake_account_deletion_api.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_cloud_backup_api.dart';
import '../../support/fake_sync_server.dart';
import '../../support/ledger_harness.dart';

const user = 'user-1'; // FakeAuthService's account
const otherUser = 'user-2';
const ana = SignedInAccount(userId: user, email: 'ana@mail.ph');

/// Account deletion (M5.7, ADR-052): the HTTP call to
/// `public.delete_account()`, unlinking sync on a real ledger, and the
/// whole deletion against the server's rules in memory. The real server:
/// supabase/tests/account_deletion_test.sql and
/// test/cloud/account_deletion_live_test.dart.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('SupabaseAccountDeletionApi', () {
    final config = BackendConfig.parse(
      url: 'http://127.0.0.1:54321',
      anonKey: 'anon-key',
      allowLocalHttp: true,
    )!;

    SupabaseAccountDeletionApi api(
      Future<http.Response> Function(http.Request) handler, {
      Future<String> Function()? token,
    }) => SupabaseAccountDeletionApi(
      config,
      token ?? () async => 'user-token',
      client: MockClient(handler),
    );

    Matcher fails(AccountDeletionProblem p) => throwsA(
      isA<AccountDeletionFailure>().having((f) => f.problem, 'problem', p),
    );

    http.Response error(int status, String code) =>
        http.Response(jsonEncode({'code': code, 'message': 'x'}), status);

    test('calls delete_account with the user token only', () async {
      late http.Request sent;
      final deleted = await api((r) async {
        sent = r;
        return http.Response('{"deleted": true}', 200);
      }).deleteAccount();
      expect(deleted, isTrue);
      expect(sent.method, 'POST');
      expect(sent.url.toString(), '${config.url}/rest/v1/rpc/delete_account');
      expect(sent.headers['Authorization'], 'Bearer user-token');
      expect(sent.headers['apikey'], 'anon-key');
      expect(sent.body, '{}');
    });

    test('an account already gone answers false', () async {
      expect(
        await api(
          (_) async => http.Response('{"deleted": false}', 200),
        ).deleteAccount(),
        isFalse,
      );
    });

    test('each failure is named', () async {
      await expectLater(
        api((_) async => error(400, '55000')).deleteAccount(),
        fails(AccountDeletionProblem.backupsRemain),
      );
      await expectLater(
        api((_) async => error(500, '55000')).deleteAccount(),
        fails(AccountDeletionProblem.backupsRemain),
      );
      await expectLater(
        api((_) async => error(401, 'PGRST301')).deleteAccount(),
        fails(AccountDeletionProblem.signedOut),
      );
      await expectLater(
        api((_) async => error(403, '28000')).deleteAccount(),
        fails(AccountDeletionProblem.signedOut),
      );
      await expectLater(
        api((_) async => error(400, '28000')).deleteAccount(),
        fails(AccountDeletionProblem.signedOut),
      );
      await expectLater(
        api((_) async => error(500, 'XX000')).deleteAccount(),
        fails(AccountDeletionProblem.server),
      );
      await expectLater(
        api((_) async => http.Response('<html>', 502)).deleteAccount(),
        fails(AccountDeletionProblem.server),
      );
      await expectLater(
        api((_) async => http.Response('not json', 200)).deleteAccount(),
        fails(AccountDeletionProblem.server),
      );
      await expectLater(
        api((_) async => http.Response('{"x": 1}', 200)).deleteAccount(),
        fails(AccountDeletionProblem.server),
      );
    });

    test('no connection is offline', () async {
      await expectLater(
        api((_) async => throw const SocketException('down')).deleteAccount(),
        fails(AccountDeletionProblem.offline),
      );
      await expectLater(
        api((_) async => throw http.ClientException('reset')).deleteAccount(),
        fails(AccountDeletionProblem.offline),
      );
      final slow = SupabaseAccountDeletionApi(
        config,
        () async => 't',
        client: MockClient((_) => Completer<http.Response>().future),
        timeout: const Duration(milliseconds: 10),
      );
      await expectLater(
        slow.deleteAccount(),
        fails(AccountDeletionProblem.offline),
      );
    });

    test('a token that cannot be had stops before calling', () async {
      var called = false;
      Future<http.Response> handler(http.Request _) async {
        called = true;
        return http.Response('{"deleted": true}', 200);
      }

      await expectLater(
        api(handler, token: () async => throw StateError('x')).deleteAccount(),
        fails(AccountDeletionProblem.signedOut),
      );
      await expectLater(
        api(
          handler,
          token: () async => throw const AccountDeletionFailure(
            AccountDeletionProblem.offline,
          ),
        ).deleteAccount(),
        fails(AccountDeletionProblem.offline),
      );
      expect(called, isFalse);
    });

    test('token failures read as deletion problems', () async {
      Future<void> expectToken(AuthProblem from, AccountDeletionProblem to) =>
          expectLater(accountDeletionToken(_FailingAuth(from)), fails(to));
      await expectToken(AuthProblem.offline, AccountDeletionProblem.offline);
      await expectToken(
        AuthProblem.sessionEnded,
        AccountDeletionProblem.signedOut,
      );
      await expectToken(AuthProblem.server, AccountDeletionProblem.server);
      expect(await accountDeletionToken(FakeAuthService()), 'access-token');
    });

    test('failures say what went wrong, never more', () {
      expect(
        const AccountDeletionFailure(AccountDeletionProblem.server).toString(),
        'AccountDeletionFailure(server)',
      );
      expect(
        const AccountDeletionFailure(
          AccountDeletionProblem.offline,
          'timed out',
        ).toString(),
        'AccountDeletionFailure(offline: timed out)',
      );
    });
  });

  group('on a ledger', () {
    late LedgerHarness a;
    late FakeSyncServer syncServer;
    late SyncStore store;
    late SyncService sync;
    late FakeCloudBackupApi backups;
    late MemoryCloudBackupKeyStore keys;
    late FakeAuthService auth;
    late FakeAccountDeletionApi server;
    late AccountDeletionService service;

    setUp(() async {
      a = await LedgerHarness.create();
      syncServer = FakeSyncServer();
      store = SyncStore(a.db, clock: a.clock, ids: a.ids);
      auth = FakeAuthService(account: ana);
      sync = SyncService(
        store,
        syncServer.api(user),
        currentUserId: () => auth.account?.userId,
      );
      backups = FakeCloudBackupApi();
      keys = MemoryCloudBackupKeyStore();
      server = FakeAccountDeletionApi(
        userId: user,
        backups: backups,
        sync: syncServer,
      );
      service = AccountDeletionService(
        auth: auth,
        api: server,
        backups: backups,
        sync: sync,
        keys: keys,
      );
    });

    tearDown(() async {
      auth.dispose();
      await a.close();
    });

    Future<int> count(String sql) async =>
        (await a.db.customSelect(sql).getSingle()).read<int>('n');

    /// What the user sees of their data: every transaction and posting,
    /// and the sum of all postings.
    Future<List<int>> ledger() async => [
      await count('SELECT COUNT(*) AS n FROM transactions'),
      await count('SELECT COUNT(*) AS n FROM ledger_entries'),
      await count(
        'SELECT COALESCE(SUM(amount_minor), 0) AS n FROM ledger_entries',
      ),
      await count('SELECT COUNT(*) AS n FROM accounts'),
      await count('SELECT COUNT(*) AS n FROM categories'),
    ];

    /// Every trace of an account: server versions, queue, held items,
    /// agreed versions, profile links and sync state other than the
    /// device id and clock.
    Future<int> traces() async {
      var n = 0;
      for (final t in [
        'profiles',
        'accounts',
        'categories',
        'transactions',
        'budgets',
        'budget_lines',
        'savings_goals',
        'goal_allocations',
        'recurring_templates',
        'debts',
        'reconciliations',
        'exchange_rates',
        'attachments',
      ]) {
        n += await count(
          'SELECT COUNT(*) AS n FROM $t WHERE server_version IS NOT NULL',
        );
      }
      n += await count('SELECT COUNT(*) AS n FROM sync_outbox');
      n += await count('SELECT COUNT(*) AS n FROM sync_conflicts');
      n += await count('SELECT COUNT(*) AS n FROM sync_base');
      n += await count(
        'SELECT COUNT(*) AS n FROM profiles '
        'WHERE remote_user_id IS NOT NULL OR cloud_enabled = 1',
      );
      n += await count(
        'SELECT COUNT(*) AS n FROM sync_state '
        "WHERE \"key\" NOT IN ('device_id', 'hlc')",
      );
      return n;
    }

    /// An expense, sync on and done, a held conflict and a change still
    /// queued: every kind of trace there is.
    Future<void> syncSome() async {
      await a.service.record(
        a.profile,
        ExpenseDraft(
          accountId: a.acct['cash']!,
          lines: [CategoryLine(a.cat['groceries']!, php(25000))],
          occurredOn: day,
          payee: 'Market',
        ),
      );
      await sync.turnOn(a.profile);
      await a.service.record(
        a.profile,
        ExpenseDraft(
          accountId: a.acct['cash']!,
          lines: [CategoryLine(a.cat['groceries']!, php(1000))],
          occurredOn: day,
        ),
      );
      await a.db.customStatement(
        'INSERT INTO sync_conflicts (id, entity, entity_id, kind, '
        "detected_at) VALUES ('${a.ids.newId()}', 'transaction', "
        "'${a.ids.newId()}', 'rejected', 1)",
      );
    }

    void addBackups(int n) {
      for (var i = 0; i < n; i++) {
        backups.files[CloudBackupNames.forTime(
          DateTime.utc(2026, 11, 20 + i, 9),
        )] = Uint8List(
          3,
        );
      }
    }

    test('unlinking forgets every trace of the account and keeps the data, '
        'so sync turns on with another', () async {
      await syncSome();
      final device = await store.deviceId();
      final data = await ledger();
      expect(await traces(), greaterThan(10));
      expect(await store.linkedUser(), user);

      expect(await sync.unlink(), isTrue);
      expect(await traces(), 0);
      expect(await ledger(), data);
      expect(await store.deviceId(), device);
      expect(await store.linkedUser(), isNull);
      expect(await store.syncedProfileId(), isNull);
      expect(await sync.unlink(), isFalse, reason: 'nothing left to unlink');

      // Another account takes everything as a first upload.
      final other = SyncService(
        store,
        syncServer.api(otherUser),
        currentUserId: () => otherUser,
      );
      await other.turnOn(a.profile);
      expect(await store.linkedUser(), otherUser);
      expect(
        syncServer.lastVersion(otherUser),
        syncServer.lastVersion(user) + 1,
        reason: 'everything, the expense still queued for the first too',
      );
      expect(await store.counts().then((c) => c.pending), 0);
    });

    test('unlinking only from the given account', () async {
      await syncSome();
      expect(await sync.unlink(onlyFrom: otherUser), isFalse);
      expect(await store.linkedUser(), user);
      expect(await sync.unlink(onlyFrom: user), isTrue);
      expect(await store.linkedUser(), isNull);
    });

    test('unlinking waits for a running sync', () async {
      await syncSome();
      final gate = Completer<void>();
      final gated = SyncService(
        store,
        _GatedApi(syncServer.api(user), gate.future),
        currentUserId: () => user,
      );
      final running = gated.syncNow();
      var unlinked = false;
      final unlinking = gated.unlink().then((_) => unlinked = true);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(unlinked, isFalse);
      gate.complete();
      await running;
      await unlinking;
      expect(await traces(), 0, reason: 'its answers landed before');
    });

    test('a failed sync does not stop unlinking', () async {
      await syncSome();
      final gate = Completer<void>();
      final gated = SyncService(
        store,
        _GatedApi(syncServer.api(user), gate.future),
        currentUserId: () => user,
      );
      final running = gated.syncNow();
      final unlinking = gated.unlink();
      syncServer.offline = true;
      gate.complete();
      await expectLater(running, throwsA(isA<SyncFailure>()));
      expect(await unlinking, isTrue);
      expect(await traces(), 0);
    });

    test('deleting removes the backups, the account and its sync data, '
        'then forgets the account here and keeps the data', () async {
      await syncSome();
      addBackups(3);
      await keys.write((userId: user, passphrase: 'correct horse'));
      final data = await ledger();

      await service.deleteAccount();

      expect(backups.files, isEmpty);
      expect(server.deleted, isTrue);
      expect(syncServer.hasUser(user), isFalse);
      expect(await traces(), 0);
      expect(await ledger(), data);
      expect(await keys.read(), isNull);
      expect(auth.account, isNull);
      expect(auth.signOuts, 1);
    });

    test('with nothing in the account it still deletes it', () async {
      await service.deleteAccount();
      expect(server.deleted, isTrue);
      expect(auth.account, isNull);
    });

    test('a backup arriving meanwhile is deleted too', () async {
      addBackups(2);
      var landed = false;
      server.beforeCall = () {
        if (landed) return;
        landed = true;
        backups.files[CloudBackupNames.forTime(DateTime.utc(2026, 11, 28))] =
            Uint8List(3);
      };
      await service.deleteAccount();
      expect(server.calls, 2);
      expect(backups.deletes, 2);
      expect(backups.files, isEmpty);
      expect(server.deleted, isTrue);
    });

    test('a file that cannot be deleted stops it after a few tries, and '
        'nothing here changes', () async {
      await syncSome();
      addBackups(1);
      backups.addStray('notes.txt');
      await keys.write((userId: user, passphrase: 'correct horse'));
      final before = await traces();

      await expectLater(
        service.deleteAccount(),
        throwsA(
          isA<AccountDeletionFailure>().having(
            (f) => f.problem,
            'problem',
            AccountDeletionProblem.backupsRemain,
          ),
        ),
      );
      expect(server.calls, AccountDeletionService.attempts);
      expect(server.deleted, isFalse);
      expect(await traces(), before);
      expect(await store.linkedUser(), user);
      expect(await keys.read(), isNotNull);
      expect(auth.account, ana);
    });

    test('offline: nothing is deleted and nothing here changes', () async {
      await syncSome();
      addBackups(2);
      backups.offline = true;
      await expectLater(
        service.deleteAccount(),
        throwsA(
          isA<AccountDeletionFailure>().having(
            (f) => f.problem,
            'problem',
            AccountDeletionProblem.offline,
          ),
        ),
      );
      expect(backups.files, hasLength(2));
      expect(server.calls, 0);
      expect(await store.linkedUser(), user);
      expect(auth.account, ana);
    });

    test('backup failures read as deletion problems', () async {
      backups.failDelete = true;
      addBackups(1);
      await expectLater(
        service.deleteAccount(),
        throwsA(
          isA<AccountDeletionFailure>().having(
            (f) => f.problem,
            'problem',
            AccountDeletionProblem.server,
          ),
        ),
      );
      expect(server.calls, 0);
    });

    test('the server failing leaves the account and this device', () async {
      server.offline = true;
      await expectLater(
        service.deleteAccount(),
        throwsA(isA<AccountDeletionFailure>()),
      );
      expect(server.calls, 1, reason: 'only a backup refusal is retried');
      expect(auth.account, ana);
    });

    test('signed out, nothing is asked', () async {
      await auth.signOut();
      await expectLater(
        service.deleteAccount(),
        throwsA(
          isA<AccountDeletionFailure>().having(
            (f) => f.problem,
            'problem',
            AccountDeletionProblem.signedOut,
          ),
        ),
      );
      expect(server.calls, 0);
    });

    test(
      'a lost answer: asked again, the gone account is forgotten here',
      () async {
        await syncSome();
        server.loseNextAnswer = true;
        await expectLater(
          service.deleteAccount(),
          throwsA(isA<AccountDeletionFailure>()),
        );
        expect(server.deleted, isTrue);
        expect(await store.linkedUser(), user, reason: 'not known yet');

        await service.deleteAccount();
        expect(await store.linkedUser(), isNull);
        expect(auth.account, isNull);
      },
    );

    test("another account's sync link and passphrase are kept", () async {
      final linkedElsewhere = SyncService(
        store,
        syncServer.api(otherUser),
        currentUserId: () => otherUser,
      );
      await linkedElsewhere.turnOn(a.profile);
      await keys.write((userId: otherUser, passphrase: 'correct horse'));

      await service.deleteAccount();

      expect(server.deleted, isTrue);
      expect(await store.linkedUser(), otherUser);
      expect(await keys.read(), isNotNull);
      expect(auth.account, isNull);
    });

    test(
      'a local step that fails does not keep the device signed in',
      () async {
        await syncSome();
        final broken = AccountDeletionService(
          auth: auth,
          api: server,
          backups: backups,
          sync: sync,
          keys: _BrokenKeyStore(),
        );
        await a.db.customStatement('DROP TABLE sync_base');
        await broken.deleteAccount();
        expect(server.deleted, isTrue);
        expect(auth.account, isNull);
      },
    );
  });
}

/// Holds every call until [gate] completes.
final class _GatedApi implements SyncApi {
  _GatedApi(this._inner, this._gate);

  final SyncApi _inner;
  final Future<void> _gate;

  @override
  Future<List<PushResult>> push({
    required String deviceId,
    required int schemaVersion,
    required List<Map<String, Object?>> changes,
  }) async {
    await _gate;
    return _inner.push(
      deviceId: deviceId,
      schemaVersion: schemaVersion,
      changes: changes,
    );
  }

  @override
  Future<PullPage> pull({required int since, int pageSize = 500}) async {
    await _gate;
    return _inner.pull(since: since, pageSize: pageSize);
  }

  @override
  Future<SyncDigest> digest({List<(String, String)> exclude = const []}) async {
    await _gate;
    return _inner.digest(exclude: exclude);
  }
}

final class _FailingAuth implements AuthService {
  _FailingAuth(this.problem);
  final AuthProblem problem;

  @override
  Future<String> accessToken() async => throw AuthFailure(problem);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _BrokenKeyStore implements CloudBackupKeyStore {
  @override
  Future<CloudBackupKey?> read() async => throw StateError('locked');

  @override
  Future<void> write(CloudBackupKey key) async {}

  @override
  Future<void> clear() async {}
}
