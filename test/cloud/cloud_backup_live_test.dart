@Tags(['cloud'])
library;

import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/auth/data/gotrue_auth_service.dart';
import 'package:centsy_finance_tracker/features/backup/application/backup_service.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/application/cloud_backup_providers.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/application/cloud_backup_service.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_api.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_key_store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../support/app_harness.dart';
import '../support/fake_key_store.dart';
import '../support/sample_history.dart';
import 'cloud_support.dart';

/// Cloud backup (M5.6a, ADR-051) through the local Supabase's Storage API
/// with real sign-in tokens: each user only reaches their own folder, the
/// server's limits hold, and a backup made on one device restores on
/// another. The policies themselves are tested in the database:
/// `supabase/tests/cloud_backup_test.sql`.
///
/// Run as `test/cloud/auth_live_test.dart` says.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final cloud = Cloud.fromEnvironment();

  setUpAll(Cloud.useRealNetwork);

  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('centsy_cb_live_'));
  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Best-effort on Windows.
    }
  });

  SupabaseCloudBackupApi apiFor(GoTrueAuthService auth) =>
      SupabaseCloudBackupApi(
        cloud.config!,
        () => cloudBackupToken(auth),
        () => auth.account?.userId,
      );

  Future<CloudBackupProblem?> problemOf(Future<void> Function() call) async {
    try {
      await call();
      return null;
    } on CloudBackupFailure catch (e) {
      return e.problem;
    }
  }

  test('each account reaches only its own backups', () async {
    final ana = await cloud.signIn(Cloud.newEmail('m56-ana'));
    final ben = await cloud.signIn(Cloud.newEmail('m56-ben'));
    final anaApi = apiFor(ana);
    final benApi = apiFor(ben);
    addTearDown(anaApi.close);
    addTearDown(benApi.close);

    final file = File(p.join(dir.path, 'b'))..writeAsBytesSync([1, 2, 3, 4]);
    final name = CloudBackupNames.forTime(DateTime.utc(2026, 11, 28, 9));
    await anaApi.upload(name, file);
    expect(await anaApi.list(), [
      CloudBackupEntry(
        name: name,
        createdAt: DateTime.utc(2026, 11, 28, 9),
        bytes: 4,
      ),
    ]);
    expect(
      await problemOf(() => anaApi.upload(name, file)),
      isNotNull,
      reason: 'an upload never replaces a backup',
    );

    // Ben sees nothing of Ana's and cannot read or delete it.
    expect(await benApi.list(), isEmpty);
    final out = File(p.join(dir.path, 'out'));
    expect(
      await problemOf(
        () => _rawDownload(cloud, ben, '${ana.account!.userId}/$name', out),
      ),
      isNotNull,
    );
    await _rawDelete(cloud, ben, '${ana.account!.userId}/$name');
    expect(await anaApi.list(), hasLength(1));

    await anaApi.download(name, out, maxBytes: 10);
    expect(out.readAsBytesSync(), [1, 2, 3, 4]);
    expect(
      await problemOf(() => anaApi.download(name, out, maxBytes: 3)),
      CloudBackupProblem.tooLarge,
    );
    expect(
      await problemOf(
        () => anaApi.download(
          CloudBackupNames.forTime(DateTime.utc(2020)),
          out,
          maxBytes: 10,
        ),
      ),
      anyOf(CloudBackupProblem.notFound, CloudBackupProblem.server),
    );

    await anaApi.delete([name]);
    expect(await anaApi.list(), isEmpty);
  }, skip: cloud.skip);

  test('the account space limits hold through Storage, and backup_quota '
      'says which (D-FI-8)', () async {
    final ana = await cloud.signIn(Cloud.newEmail('d-fi-8'));
    final api = apiFor(ana);
    addTearDown(api.close);
    String nameOn(int day) =>
        CloudBackupNames.forTime(DateTime.utc(2026, 12, day, 9));

    // Count: 5 small backups, then the 6th is refused as a full account.
    final small = File(p.join(dir.path, 's'))..writeAsBytesSync([1, 2, 3]);
    for (var d = 1; d <= CloudBackupApi.maxCount; d++) {
      await api.upload(nameOn(d), small);
    }
    expect(
      await problemOf(() => api.upload(nameOn(20), small)),
      CloudBackupProblem.full,
    );
    await api.delete([for (final e in await api.list()) e.name]);

    // Bytes: Storage's own sizes count. Two 50 MiB backups reach 100 MiB.
    final big = File(p.join(dir.path, 'b'))
      ..writeAsBytesSync(List.filled(CloudBackupApi.maxBytes, 7));
    await api.upload(nameOn(1), big);
    await api.upload(nameOn(2), big);
    expect(
      (await api.list()).fold(0, (sum, e) => sum + e.bytes),
      CloudBackupApi.maxAccountBytes,
    );
    expect(
      await problemOf(() => api.upload(nameOn(3), small)),
      CloudBackupProblem.full,
    );
    await api.delete([nameOn(1)]);
    await api.upload(nameOn(3), small);
    await api.delete([for (final e in await api.list()) e.name]);
    expect(await api.list(), isEmpty);
  }, skip: cloud.skip);

  test('backs up on one device and restores on another', () async {
    final ana = await cloud.signIn(Cloud.newEmail('m56-restore'));
    final api = apiFor(ana);
    addTearDown(api.close);
    final clock = FixedClock(
      DateTime.utc(2026, 11, 28, 9, 30, 15).millisecondsSinceEpoch,
    );

    // This device: sample data, cloud backup on.
    final file = File(p.join(dir.path, 'a', 'centsy.db'))..parent.createSync();
    final keys = FakeKeyStore();
    final db = await CentsyDatabase.open(file, keys);
    addTearDown(db.close);
    final app = await SeededApp.create(into: db);
    await seedSampleHistory(app);
    final here = CloudBackupService(
      backups: BackupService(
        databaseFile: file,
        keyStore: keys,
        clock: clock,
        kdfIterations: 20000,
      ),
      api: api,
      keys: MemoryCloudBackupKeyStore(),
      currentUserId: () => ana.account?.userId,
      databaseFile: file,
      clock: clock,
    );
    await here.turnOn('correct horse');
    final result = await here.backUp(db);
    expect(await here.list(), [result.entry]);

    // A new install signed in to the same account.
    final otherFile = File(p.join(dir.path, 'b', 'centsy.db'))
      ..parent.createSync();
    final otherBackups = BackupService(
      databaseFile: otherFile,
      keyStore: FakeKeyStore(),
      clock: clock,
    );
    final there = CloudBackupService(
      backups: otherBackups,
      api: api,
      keys: MemoryCloudBackupKeyStore(),
      currentUserId: () => ana.account?.userId,
      databaseFile: otherFile,
      clock: clock,
    );
    final listed = await there.list();
    final staged = await there.stageRestore(
      listed.single,
      passphrase: 'correct horse',
    );
    expect(staged.integrity.isHealthy, isTrue);
    expect(
      staged.manifest.counts['transactions'],
      (await db
              .customSelect('SELECT COUNT(*) AS n FROM transactions')
              .getSingle())
          .read<int>('n'),
    );
    otherBackups.discard(staged);

    await api.delete([result.entry.name]);
  }, skip: cloud.skip);
}

/// A download by path, as a client could try for another user's file.
Future<void> _rawDownload(
  Cloud cloud,
  GoTrueAuthService auth,
  String path,
  File out,
) async {
  final api = SupabaseCloudBackupApi(
    cloud.config!,
    () => cloudBackupToken(auth),
    // The folder part of [path] stands in for the user id.
    () => p.posix.dirname(path),
  );
  try {
    await api.download(p.posix.basename(path), out, maxBytes: 1 << 20);
  } finally {
    api.close();
  }
}

/// A delete by path, likewise.
Future<void> _rawDelete(
  Cloud cloud,
  GoTrueAuthService auth,
  String path,
) async {
  final api = SupabaseCloudBackupApi(
    cloud.config!,
    () => cloudBackupToken(auth),
    () => p.posix.dirname(path),
  );
  try {
    await api.delete([p.posix.basename(path)]);
  } finally {
    api.close();
  }
}
