@Tags(['cloud'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/auth/application/account_deletion_providers.dart';
import 'package:centsy_finance_tracker/features/auth/application/account_deletion_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/account_deletion_api.dart';
import 'package:centsy_finance_tracker/features/auth/data/gotrue_auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/session_store.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/application/cloud_backup_providers.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_api.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_key_store.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_service.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_api.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../support/ledger_harness.dart';
import 'cloud_support.dart';

/// Account deletion (M5.7, ADR-052) through the local Supabase with real
/// sign-in tokens: the backups go through Storage, `delete_account()`
/// refuses while one remains and then deletes the account and its sync
/// data, the device forgets it, and nothing of another account changes.
/// The function's rules themselves: supabase/tests/account_deletion_test.sql.
///
/// Run as `test/cloud/auth_live_test.dart` says.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final cloud = Cloud.fromEnvironment();

  setUpAll(Cloud.useRealNetwork);

  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('centsy_del_live_'));
  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Best-effort on Windows.
    }
  });

  /// A signed-in user whose kept sign-in the test can read.
  Future<(GoTrueAuthService, MemorySessionStore)> signIn(String tag) async {
    final email = Cloud.newEmail(tag);
    final store = MemorySessionStore();
    final auth = GoTrueAuthService(
      cloud.config!,
      store,
      clock: const SystemClock(),
    );
    addTearDown(auth.dispose);
    await auth.sendCode(email);
    await auth.verifyCode(email, await cloud.codeSentTo(email));
    return (auth, store);
  }

  SupabaseCloudBackupApi backupsFor(GoTrueAuthService auth) {
    final api = SupabaseCloudBackupApi(
      cloud.config!,
      () => cloudBackupToken(auth),
      () => auth.account?.userId,
    );
    addTearDown(api.close);
    return api;
  }

  SupabaseAccountDeletionApi deletionFor(GoTrueAuthService auth) {
    final api = SupabaseAccountDeletionApi(
      cloud.config!,
      () => accountDeletionToken(auth),
    );
    addTearDown(api.close);
    return api;
  }

  Future<void> upload(CloudBackupApi api, int day) => api.upload(
    CloudBackupNames.forTime(DateTime.utc(2026, 11, day, 9)),
    File(p.join(dir.path, 'b$day'))..writeAsBytesSync([1, 2, 3]),
  );

  test('deletes the backups, the account and its sync data, forgets it on '
      'the device and leaves other accounts alone', () async {
    final (ana, anaSession) = await signIn('m57-ana');
    final (ben, _) = await signIn('m57-ben');
    final anaId = ana.account!.userId;

    // Ana syncs a ledger and has two backups; Ben syncs and has one.
    final a = await LedgerHarness.create();
    addTearDown(a.close);
    final store = SyncStore(a.db, clock: a.clock, ids: a.ids);
    final anaSyncApi = SupabaseSyncApi(cloud.config!, ana.accessToken);
    addTearDown(anaSyncApi.close);
    final sync = SyncService(
      store,
      anaSyncApi,
      currentUserId: () => ana.account?.userId,
    );
    await sync.turnOn(a.profile);
    expect((await anaSyncApi.pull(since: 0)).records, isNotEmpty);
    final anaBackups = backupsFor(ana);
    await upload(anaBackups, 26);
    await upload(anaBackups, 27);

    final b = await LedgerHarness.create();
    addTearDown(b.close);
    final benSyncApi = SupabaseSyncApi(cloud.config!, ben.accessToken);
    addTearDown(benSyncApi.close);
    await SyncService(
      SyncStore(b.db, clock: b.clock, ids: b.ids),
      benSyncApi,
      currentUserId: () => ben.account?.userId,
    ).turnOn(b.profile);
    final benBackups = backupsFor(ben);
    await upload(benBackups, 25);
    final benRecords = (await benSyncApi.pull(since: 0)).records.length;

    // What a second device of Ana's would still hold afterwards.
    final staleToken = await ana.accessToken();
    final staleRefresh = anaSession.session!.refreshToken;

    // The server refuses while a backup remains.
    await expectLater(
      deletionFor(ana).deleteAccount(),
      throwsA(
        isA<AccountDeletionFailure>().having(
          (f) => f.problem,
          'problem',
          AccountDeletionProblem.backupsRemain,
        ),
      ),
    );
    expect(await anaBackups.list(), hasLength(2));

    final keys = MemoryCloudBackupKeyStore();
    await keys.write((userId: anaId, passphrase: 'correct horse'));
    await AccountDeletionService(
      auth: ana,
      api: deletionFor(ana),
      backups: anaBackups,
      sync: sync,
      keys: keys,
    ).deleteAccount();

    // On the device: signed out, unlinked, passphrase forgotten.
    expect(ana.account, isNull);
    expect(anaSession.session, isNull);
    expect(await store.linkedUser(), isNull);
    expect(await store.syncedProfileId(), isNull);
    expect(await keys.read(), isNull);

    // On the server: a token that outlives the account finds nothing and
    // can add nothing, and the sign-in cannot be renewed.
    final pull = await cloud.rpc('sync_pull', {
      'since': 0,
      'page_size': 1000,
    }, token: staleToken);
    expect(pull.statusCode, 200);
    expect((jsonDecode(pull.body) as Map<String, Object?>)['changes'], isEmpty);
    final again = await cloud.rpc('delete_account', {}, token: staleToken);
    expect(jsonDecode(again.body), {'deleted': false});
    final staleBackups = SupabaseCloudBackupApi(
      cloud.config!,
      () async => staleToken,
      () => anaId,
    );
    addTearDown(staleBackups.close);
    expect(await staleBackups.list(), isEmpty);
    await expectLater(
      upload(staleBackups, 28),
      throwsA(isA<CloudBackupFailure>()),
    );
    final refresh = await http.post(
      Uri.parse('${cloud.config!.authUrl}/token?grant_type=refresh_token'),
      headers: {
        'apikey': cloud.config!.anonKey,
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'refresh_token': staleRefresh}),
    );
    expect(refresh.statusCode, isNot(200));

    // Ben is untouched.
    expect(await benBackups.list(), hasLength(1));
    expect((await benSyncApi.pull(since: 0)).records, hasLength(benRecords));

    // Ana's ledger can sync with a new account as a first upload.
    final (ana2, _) = await signIn('m57-ana-again');
    final ana2SyncApi = SupabaseSyncApi(cloud.config!, ana2.accessToken);
    addTearDown(ana2SyncApi.close);
    await SyncService(
      store,
      ana2SyncApi,
      currentUserId: () => ana2.account?.userId,
    ).turnOn(a.profile);
    expect(await store.linkedUser(), ana2.account!.userId);
    expect((await store.counts()).pending, 0);
  }, skip: cloud.skip);

  test('signed out, the function cannot be called', () async {
    final response = await cloud.rpc('delete_account', {});
    expect(response.statusCode, anyOf(401, 403));
  }, skip: cloud.skip);
}
