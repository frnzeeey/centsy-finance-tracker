import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/accounts/data/account_repository.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/backend_config.dart';
import 'package:centsy_finance_tracker/features/backup/application/backup_service.dart';
import 'package:centsy_finance_tracker/features/backup/data/backup_exceptions.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/application/cloud_backup_providers.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/application/cloud_backup_service.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_api.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_key_store.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_retention.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;

import '../../support/app_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_cloud_backup_api.dart';
import '../../support/fake_key_store.dart';
import '../../support/sample_history.dart';

/// Cloud backup, data layer (M5.6a, ADR-051): backup names, what is kept,
/// the Storage client against a stand-in HTTP server, and the service on
/// real encrypted files against FakeCloudBackupApi. The server's rules are
/// tested in `supabase/tests/cloud_backup_test.sql`, the whole path through
/// the local Supabase in `test/cloud/cloud_backup_live_test.dart`.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  CloudBackupEntry entry(DateTime at, [int bytes = 10]) => CloudBackupEntry(
    name: CloudBackupNames.forTime(at),
    createdAt: at,
    bytes: bytes,
  );

  group('names', () {
    test('UTC, to the second, sortable', () {
      final at = DateTime.utc(2026, 3, 4, 5, 6, 7);
      expect(
        CloudBackupNames.forTime(at),
        'centsy-backup-20260304-050607.centsy',
      );
      // A local time is written in UTC.
      expect(
        CloudBackupNames.forTime(at.toLocal()),
        'centsy-backup-20260304-050607.centsy',
      );
      expect(
        CloudBackupNames.parse('centsy-backup-20260304-050607.centsy'),
        at,
      );
    });

    test('anything else is not a cloud backup', () {
      for (final name in [
        'centsy-backup-20260304-0506.centsy', // a local backup's name
        'centsy-backup-20260304-050607.zip',
        'notes.txt',
        'centsy-backup-20261131-000000.centsy', // no 31 November
        'centsy-backup-20261128-250000.centsy',
        'x/centsy-backup-20260304-050607.centsy',
      ]) {
        expect(CloudBackupNames.parse(name), isNull, reason: name);
      }
    });
  });

  group('retention', () {
    List<String> kept(List<CloudBackupEntry> entries) {
      final gone = CloudBackupRetention.toDelete(entries).toSet();
      return [
        for (final e in entries)
          if (!gone.contains(e.name)) e.name.substring(14, 22),
      ];
    }

    test('2 daily, then the newest of 1 week (D-FI-8)', () {
      // One a day, 1 to 28 November 2026 (the 28th is a Saturday).
      final entries = [
        for (var d = 28; d >= 1; d--) entry(DateTime.utc(2026, 11, d, 9)),
      ];
      expect(kept(entries), [
        '20261128',
        '20261127',
        '20261126', // week of Mon 23: its newest left
      ]);
      // Monday to Thursday: the week's newest before the 2 days.
      final week = [
        for (var d = 26; d >= 23; d--) entry(DateTime.utc(2026, 11, d, 9)),
      ];
      expect(kept(week), ['20261126', '20261125', '20261124']);
    });

    test('a second backup the same day replaces the first', () {
      final entries = [
        entry(DateTime.utc(2026, 11, 28, 18)),
        entry(DateTime.utc(2026, 11, 28, 9)),
        entry(DateTime.utc(2026, 11, 27, 9)),
      ];
      expect(CloudBackupRetention.toDelete(entries), [entries[1].name]);
    });

    test('days are the ones that have a backup, not calendar days', () {
      // Weekly backups only: the 2 newest are the "daily" ones.
      final entries = [
        for (var w = 0; w < 12; w++)
          entry(DateTime.utc(2026, 11, 28).subtract(Duration(days: 7 * w))),
      ];
      final gone = CloudBackupRetention.toDelete(entries);
      expect(gone, [for (final e in entries.skip(3)) e.name]);
    });

    test('few backups: nothing goes; the order given does not matter', () {
      expect(CloudBackupRetention.toDelete(const []), isEmpty);
      final entries = [
        for (var d = 1; d <= 3; d++) entry(DateTime.utc(2026, 11, d)),
      ];
      expect(CloudBackupRetention.toDelete(entries), isEmpty);
      final many = [
        for (var d = 1; d <= 28; d++) entry(DateTime.utc(2026, 11, d, 9)),
      ];
      expect(
        CloudBackupRetention.toDelete(many).toSet(),
        CloudBackupRetention.toDelete(many.reversed.toList()).toSet(),
      );
      expect(
        CloudBackupRetention.toDelete(many),
        isNot(contains(many.last.name)),
        reason: 'the newest is always kept',
      );
    });
  });

  group('space (D-FI-8)', () {
    const mib = 1 << 20;
    final days = [for (var d = 28; d >= 20; d--) DateTime.utc(2026, 11, d, 9)];

    test('kept backups over the account\'s bytes go, oldest first, never '
        'the newest', () {
      final entries = [for (final at in days.take(3)) entry(at, 45 * mib)];
      // 135 MiB: the oldest goes, 90 MiB stays.
      expect(CloudBackupRetention.toDelete(entries), [entries[2].name]);
      final huge = [for (final at in days.take(3)) entry(at, 50 * mib + 1)];
      expect(CloudBackupRetention.toDelete(huge), [huge[2].name, huge[1].name]);
      final small = [for (final at in days.take(3)) entry(at, 30 * mib)];
      expect(CloudBackupRetention.toDelete(small), isEmpty);
    });

    test('before an upload: room for its bytes and below the count, '
        'never the newest', () {
      final three = [for (final at in days.take(3)) entry(at, 30 * mib)];
      expect(CloudBackupRetention.toMakeRoom(three, 10 * mib), isEmpty);
      expect(CloudBackupRetention.toMakeRoom(three, 30 * mib), [three[2].name]);
      expect(CloudBackupRetention.toMakeRoom(three, 40 * mib), [three[2].name]);
      expect(CloudBackupRetention.toMakeRoom(three, 50 * mib), [
        three[2].name,
        three[1].name,
      ]);
      // The order given does not matter.
      expect(
        CloudBackupRetention.toMakeRoom(three.reversed.toList(), 50 * mib),
        [three[2].name, three[1].name],
      );
      // Even a newest that leaves no room stays.
      final big = [entry(days[0], 60 * mib), entry(days[1], 10 * mib)];
      expect(CloudBackupRetention.toMakeRoom(big, 50 * mib), [big[1].name]);

      final many = [
        for (final at in days.take(CloudBackupApi.maxCount)) entry(at),
      ];
      expect(CloudBackupRetention.toMakeRoom(many, 10), [many.last.name]);
      expect(CloudBackupRetention.toMakeRoom(const [], 50 * mib), isEmpty);
    });
  });

  group('Storage client', () {
    final config = BackendConfig.parse(
      url: 'https://example.supabase.co',
      anonKey: 'anon',
    )!;
    const user = 'user-1';

    SupabaseCloudBackupApi api(
      MockClientHandler handler, {
      String? userId = user,
      Future<String> Function()? token,
    }) => SupabaseCloudBackupApi(
      config,
      token ?? () async => 'token-1',
      () => userId,
      client: MockClient(handler),
    );

    Future<CloudBackupProblem?> problemOf(Future<void> Function() call) async {
      try {
        await call();
        return null;
      } on CloudBackupFailure catch (e) {
        return e.problem;
      }
    }

    late Directory dir;
    setUp(() => dir = Directory.systemTemp.createTempSync('centsy_cb_'));
    tearDown(() => dir.deleteSync(recursive: true));

    test('lists the folder, newest first, leaving out other files', () async {
      late http.Request seen;
      final list = await api((r) async {
        seen = r;
        return http.Response(
          jsonEncode([
            {
              'name': 'centsy-backup-20261127-090000.centsy',
              'metadata': {'size': 100},
            },
            {
              'name': 'centsy-backup-20261128-090000.centsy',
              'metadata': {'size': 200},
            },
            {
              'name': 'notes.txt',
              'metadata': {'size': 3},
            },
            {'name': 'centsy-backup-20261126-090000.centsy', 'metadata': null},
            'junk',
          ]),
          200,
        );
      }).list();
      expect(seen.method, 'POST');
      expect(
        seen.url.toString(),
        'https://example.supabase.co/storage/v1/object/list/backups',
      );
      expect(seen.headers['apikey'], 'anon');
      expect(seen.headers['Authorization'], 'Bearer token-1');
      expect(jsonDecode(seen.body), containsPair('prefix', user));
      expect(list, [
        CloudBackupEntry(
          name: 'centsy-backup-20261128-090000.centsy',
          createdAt: DateTime.utc(2026, 11, 28, 9),
          bytes: 200,
        ),
        CloudBackupEntry(
          name: 'centsy-backup-20261127-090000.centsy',
          createdAt: DateTime.utc(2026, 11, 27, 9),
          bytes: 100,
        ),
      ]);
    });

    test('lists page by page', () async {
      final offsets = <int>[];
      final list = await api((r) async {
        final offset = (jsonDecode(r.body) as Map)['offset'] as int;
        offsets.add(offset);
        final count = offset == 0 ? 100 : 5;
        return http.Response(
          jsonEncode([
            for (var i = 0; i < count; i++)
              {
                'name': CloudBackupNames.forTime(
                  DateTime.utc(2026).add(Duration(hours: offset + i)),
                ),
                'metadata': {'size': 1},
              },
          ]),
          200,
        );
      }).list();
      expect(offsets, [0, 100]);
      expect(list, hasLength(105));
    });

    test('uploads into the folder without replacing', () async {
      late http.Request seen;
      final file = File(p.join(dir.path, 'b'))..writeAsBytesSync([1, 2, 3]);
      await api((r) async {
        seen = r;
        return http.Response('{"Key":"x"}', 200);
      }).upload('centsy-backup-20261128-090000.centsy', file);
      expect(
        seen.url.path,
        '/storage/v1/object/backups/user-1/centsy-backup-20261128-090000.centsy',
      );
      expect(seen.headers['Content-Type'], 'application/octet-stream');
      expect(seen.headers['x-upsert'], 'false');
      expect(seen.bodyBytes, [1, 2, 3]);
    });

    test('a refused upload is explained by backup_quota: the plan, a full '
        'account or a full server (M6.2, D-FI-8)', () async {
      final file = File(p.join(dir.path, 'b'))..writeAsBytesSync([1]);
      late http.Request asked;
      Future<CloudBackupProblem?> refusedWith(
        Future<http.Response> Function() quota,
      ) => problemOf(
        () => api((r) async {
          if (r.url.path == '/rest/v1/rpc/backup_quota') {
            asked = r;
            return quota();
          }
          return http.Response(
            '{"statusCode":"403","error":"Unauthorized",'
            '"message":"new row violates row-level security policy"}',
            400,
          );
        }).upload('centsy-backup-20261128-090000.centsy', file),
      );
      Future<http.Response> refusal(String? why) async =>
          http.Response(jsonEncode({'backups': 3, 'refusal': why}), 200);

      expect(
        await refusedWith(() => refusal('not_included')),
        CloudBackupProblem.notIncluded,
      );
      expect(asked.method, 'POST');
      expect(asked.headers['Authorization'], 'Bearer token-1');
      expect(
        await refusedWith(() => refusal('server_full')),
        CloudBackupProblem.serverFull,
      );
      expect(
        await refusedWith(() => refusal('count')),
        CloudBackupProblem.full,
      );
      expect(
        await refusedWith(() => refusal('bytes')),
        CloudBackupProblem.full,
      );
      // Unexplained, or the question failing: the account is taken as full.
      expect(await refusedWith(() => refusal(null)), CloudBackupProblem.full);
      expect(
        await refusedWith(() async => http.Response('not json', 200)),
        CloudBackupProblem.full,
      );
      expect(
        await refusedWith(() async => http.Response('[]', 200)),
        CloudBackupProblem.full,
      );
      expect(
        await refusedWith(() async => http.Response('oops', 500)),
        CloudBackupProblem.full,
      );
      // Losing the connection or the sign-in meanwhile says so.
      expect(
        await refusedWith(() async => throw http.ClientException('down')),
        CloudBackupProblem.offline,
      );
      expect(
        await refusedWith(() async => http.Response('', 401)),
        CloudBackupProblem.signedOut,
      );
    });

    test('downloads to a file, refusing more than allowed', () async {
      final out = File(p.join(dir.path, 'out.centsy'));
      late http.Request seen;
      await api((r) async {
        seen = r;
        return http.Response.bytes([7, 8, 9], 200);
      }).download('n.centsy', out, maxBytes: 3);
      expect(
        seen.url.path,
        '/storage/v1/object/authenticated/backups/user-1/n.centsy',
      );
      expect(out.readAsBytesSync(), [7, 8, 9]);

      out.deleteSync();
      expect(
        await problemOf(
          () => api(
            (r) async => http.Response.bytes([1, 2, 3, 4], 200),
          ).download('n.centsy', out, maxBytes: 3),
        ),
        CloudBackupProblem.tooLarge,
      );
      expect(dir.listSync(), isEmpty, reason: 'no partial file is left');
      expect(
        await problemOf(
          () => api(
            (r) async => http.Response(
              '{"statusCode":"404","message":"Object not found"}',
              400,
            ),
          ).download('n.centsy', out, maxBytes: 3),
        ),
        CloudBackupProblem.notFound,
      );
    });

    test('deletes with the folder in each name; nothing to delete sends '
        'nothing', () async {
      final seen = <http.Request>[];
      final client = api((r) async {
        seen.add(r);
        return http.Response('[]', 200);
      });
      await client.delete(const []);
      expect(seen, isEmpty);
      await client.delete(['a.centsy', 'b.centsy']);
      expect(seen.single.method, 'DELETE');
      expect(seen.single.url.path, '/storage/v1/object/backups');
      expect(jsonDecode(seen.single.body), {
        'prefixes': ['user-1/a.centsy', 'user-1/b.centsy'],
      });
    });

    test('failures become problems', () async {
      Future<CloudBackupProblem?> answer(int status, String body) =>
          problemOf(() => api((r) async => http.Response(body, status)).list());

      expect(
        await answer(
          400,
          '{"statusCode":"403","error":"Unauthorized",'
          '"message":"new row violates row-level security policy"}',
        ),
        CloudBackupProblem.full,
      );
      expect(
        await answer(400, '{"statusCode":"413","message":"Payload too large"}'),
        CloudBackupProblem.tooLarge,
      );
      expect(await answer(413, 'too big'), CloudBackupProblem.tooLarge);
      expect(await answer(401, ''), CloudBackupProblem.signedOut);
      expect(
        await answer(400, '{"statusCode":"400","message":"invalid JWT"}'),
        CloudBackupProblem.signedOut,
      );
      expect(await answer(404, 'gone'), CloudBackupProblem.notFound);
      expect(await answer(500, 'oops'), CloudBackupProblem.server);
      expect(await answer(200, 'not json'), CloudBackupProblem.server);
      expect(
        await problemOf(
          () => api((r) async => throw http.ClientException('down')).list(),
        ),
        CloudBackupProblem.offline,
      );
      expect(
        await problemOf(
          () => api((r) async => throw const SocketException('down')).list(),
        ),
        CloudBackupProblem.offline,
      );
      expect(
        await problemOf(
          () => SupabaseCloudBackupApi(
            config,
            () async => 't',
            () => user,
            client: MockClient(
              (r) => Future.delayed(
                const Duration(seconds: 1),
                () => http.Response('[]', 200),
              ),
            ),
            timeout: const Duration(milliseconds: 10),
          ).list(),
        ),
        CloudBackupProblem.offline,
      );
    });

    test('without a sign-in nothing is sent', () async {
      var calls = 0;
      Future<http.Response> count(http.Request r) async {
        calls++;
        return http.Response('[]', 200);
      }

      expect(
        await problemOf(() => api(count, userId: null).list()),
        CloudBackupProblem.signedOut,
      );
      expect(
        await problemOf(
          () => api(count, token: () async => throw StateError('no')).list(),
        ),
        CloudBackupProblem.signedOut,
      );
      expect(
        await problemOf(
          () => api(
            count,
            token: () async =>
                throw const CloudBackupFailure(CloudBackupProblem.offline),
          ).list(),
        ),
        CloudBackupProblem.offline,
      );
      expect(calls, 0);
    });

    test('an upload over the limit is refused before sending', () async {
      var calls = 0;
      final big = File(p.join(dir.path, 'big'));
      final raf = big.openSync(mode: FileMode.write)
        ..setPositionSync(CloudBackupApi.maxBytes)
        ..writeByteSync(0);
      raf.closeSync();
      expect(
        await problemOf(
          () => api((r) async {
            calls++;
            return http.Response('', 200);
          }).upload('centsy-backup-20261128-090000.centsy', big),
        ),
        CloudBackupProblem.tooLarge,
      );
      expect(calls, 0);
    });

    test('token failures become problems', () async {
      Future<CloudBackupProblem?> problemFor(AuthProblem p) =>
          problemOf(() => cloudBackupToken(_FailingAuth(p)));
      expect(await problemFor(AuthProblem.offline), CloudBackupProblem.offline);
      expect(
        await problemFor(AuthProblem.sessionEnded),
        CloudBackupProblem.signedOut,
      );
      expect(await problemFor(AuthProblem.server), CloudBackupProblem.server);
      expect(
        await cloudBackupToken(
          FakeAuthService(
            account: const SignedInAccount(userId: user, email: 'a@b.ph'),
          ),
        ),
        'access-token',
      );
    });
  });

  group('service', () {
    const passphrase = 'correct horse';
    late Directory dir;
    late File dbFile;
    late FakeKeyStore deviceKeys;
    late CentsyDatabase db;
    late SeededApp app;
    late FakeCloudBackupApi server;
    late MemoryCloudBackupKeyStore keys;
    late BackupService backups;
    late CloudBackupService service;
    String? user = 'user-1';
    final clock = FixedClock(
      DateTime.utc(2026, 11, 28, 9, 30, 15).millisecondsSinceEpoch,
    );

    CloudBackupService serviceFor(BackupService b, CloudBackupKeyStore k) =>
        CloudBackupService(
          backups: b,
          api: server,
          keys: k,
          currentUserId: () => user,
          databaseFile: b.databaseFile,
          clock: clock,
        );

    setUp(() async {
      user = 'user-1';
      dir = Directory.systemTemp.createTempSync('centsy_cloud_backup_');
      dbFile = File(p.join(dir.path, 'centsy.db'));
      deviceKeys = FakeKeyStore();
      db = await CentsyDatabase.open(dbFile, deviceKeys);
      app = await SeededApp.create(into: db);
      await seedSampleHistory(app);
      server = FakeCloudBackupApi();
      keys = MemoryCloudBackupKeyStore();
      backups = BackupService(
        databaseFile: dbFile,
        keyStore: deviceKeys,
        clock: clock,
        kdfIterations: 20000, // fast tests; production uses 600,000
      );
      service = serviceFor(backups, keys);
    });

    tearDown(() async {
      await db.close();
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // Best-effort on Windows.
      }
    });

    Future<Map<String, List<Map<String, Object?>>>> dump(
      CentsyDatabase d,
    ) async => {
      for (final t in d.allTables)
        t.actualTableName: [
          for (final r
              in await d
                  .customSelect(
                    'SELECT * FROM "${t.actualTableName}" ORDER BY rowid',
                  )
                  .get())
            r.data,
        ],
    };

    Future<CloudBackupProblem?> problemOf(Future<void> Function() call) async {
      try {
        await call();
        return null;
      } on CloudBackupFailure catch (e) {
        return e.problem;
      }
    }

    bool workLeft() =>
        Directory(p.join(dir.path, 'cloud-backup-work')).existsSync();

    test('off until a passphrase is kept for the signed-in account', () async {
      expect(await service.isOn(), isFalse);
      expect(
        await problemOf(() => service.backUp(db)),
        CloudBackupProblem.notSetUp,
      );
      expect(() => service.turnOn('short'), throwsArgumentError);
      await service.turnOn(passphrase);
      expect(await service.isOn(), isTrue);
      expect(keys.key, (userId: 'user-1', passphrase: passphrase));

      // Another account on this device does not use it.
      user = 'user-2';
      expect(await service.isOn(), isFalse);
      expect(
        await problemOf(() => service.backUp(db)),
        CloudBackupProblem.notSetUp,
      );
      user = null;
      expect(await service.isOn(), isFalse);
      expect(
        await problemOf(() => service.turnOn(passphrase)),
        CloudBackupProblem.signedOut,
      );
      expect(await problemOf(service.list), CloudBackupProblem.signedOut);
      expect(server.uploads, 0);

      user = 'user-1';
      await service.turnOff();
      expect(await service.isOn(), isFalse);
      expect(keys.key, isNull);
    });

    test('backs up encrypted and restores the same data', () async {
      await service.turnOn(passphrase);
      final before = await dump(db);
      final result = await service.backUp(db);
      expect(result.entry.name, 'centsy-backup-20261128-093015.centsy');
      expect(result.entry.createdAt, DateTime.utc(2026, 11, 28, 9, 30, 15));
      expect(result.pruned, 0);
      expect(server.files.keys, [result.entry.name]);
      expect(result.entry.bytes, server.files[result.entry.name]!.length);
      expect(workLeft(), isFalse);
      expect(await service.list(), [result.entry]);

      // Encrypted with the passphrase: not even the device key opens it.
      final copy = File(p.join(dir.path, 'copy.centsy'))
        ..writeAsBytesSync(server.files[result.entry.name]!);
      expect((await backups.readManifest(copy)).isEncrypted, isTrue);
      await expectLater(
        backups.verify(copy),
        throwsA(isA<BackupPassphraseRequiredException>()),
      );

      // Changed after the backup; the restore brings back the backed-up data.
      await AccountRepository(
        db,
        clock: clock,
        ids: UuidV7Generator(clock: clock),
      ).rename(app.profileId, app.accountIds.values.first, 'Changed');
      final staged = await service.stageRestore(result.entry);
      expect(staged.integrity.isHealthy, isTrue);
      expect(workLeft(), isFalse);
      await db.close();
      await backups.commit(staged);
      expect(BackupService.applyPendingRestore(dbFile, clock: clock), isTrue);
      db = await CentsyDatabase.open(dbFile, deviceKeys);
      expect(await dump(db), before);
    });

    test('the plan (M6.1): turning on and backing up need cloud backup; '
        'turning off, listing and restoring never do', () async {
      await service.turnOn(passphrase);
      final result = await service.backUp(db);
      final uploads = server.uploads;

      for (final plan in const [
        EntitlementService(enforcesLimits: true),
        EntitlementService(tier: Tier.lifetime, enforcesLimits: true),
      ]) {
        final free = CloudBackupService(
          backups: backups,
          api: server,
          keys: keys,
          currentUserId: () => user,
          databaseFile: dbFile,
          clock: clock,
          entitlements: plan,
        );
        expect(
          await problemOf(() => free.backUp(db)),
          CloudBackupProblem.notIncluded,
        );
        expect(
          await problemOf(() => free.turnOn(passphrase)),
          CloudBackupProblem.notIncluded,
        );
        expect(server.uploads, uploads, reason: 'nothing sent');
        expect(workLeft(), isFalse);
        // The user's own backups stay theirs.
        expect((await free.list()).single.name, result.entry.name);
        final staged = await free.stageRestore(result.entry);
        expect(staged.integrity.isHealthy, isTrue);
        backups.discard(staged);
        expect(await free.isOn(), isTrue);
      }
      final free = CloudBackupService(
        backups: backups,
        api: server,
        keys: keys,
        currentUserId: () => user,
        databaseFile: dbFile,
        entitlements: const EntitlementService(enforcesLimits: true),
      );
      await free.turnOff();
      expect(await service.isOn(), isFalse);

      // Pro: as before.
      final pro = CloudBackupService(
        backups: backups,
        api: server,
        keys: keys,
        currentUserId: () => user,
        databaseFile: dbFile,
        clock: FixedClock(clock.millis + 1000),
        entitlements: const EntitlementService(
          tier: Tier.pro,
          enforcesLimits: true,
        ),
      );
      await pro.turnOn(passphrase);
      await pro.backUp(db);
      expect(server.uploads, uploads + 1);
    });

    test('another device asks for the passphrase', () async {
      await service.turnOn(passphrase);
      final result = await service.backUp(db);

      // A new install: its own key, no passphrase kept.
      final other = Directory(p.join(dir.path, 'other'))..createSync();
      final otherBackups = BackupService(
        databaseFile: File(p.join(other.path, 'centsy.db')),
        keyStore: FakeKeyStore(),
        clock: clock,
      );
      final there = serviceFor(otherBackups, MemoryCloudBackupKeyStore());
      await expectLater(
        there.stageRestore(result.entry),
        throwsA(isA<BackupPassphraseRequiredException>()),
      );
      await expectLater(
        there.stageRestore(result.entry, passphrase: 'wrong passphrase'),
        throwsA(isA<BackupWrongPassphraseException>()),
      );
      final staged = await there.stageRestore(
        result.entry,
        passphrase: passphrase,
      );
      expect(staged.integrity.isHealthy, isTrue);
      otherBackups.discard(staged);
      expect(
        Directory(p.join(other.path, 'cloud-backup-work')).existsSync(),
        isFalse,
      );
    });

    test('keeps 2 daily and 1 weekly backup (D-FI-8)', () async {
      await service.turnOn(passphrase);
      // A backup a day for the 4 days before, and another device's file.
      for (var d = 24; d <= 27; d++) {
        server.files[CloudBackupNames.forTime(DateTime.utc(2026, 11, d, 8))] =
            Uint8List.fromList([1, 2, 3]);
      }
      server.addStray('notes.txt');
      final result = await service.backUp(db);
      expect(result.pruned, 5 - 3);
      expect(
        [
          for (final n in server.files.keys)
            if (n != 'notes.txt') n.substring(14, 22),
        ]..sort(),
        ['20261126', '20261127', '20261128'],
      );
      expect(server.files, contains('notes.txt'));
    });

    test('makes room before uploading when the account is full, keeping '
        'the newest (D-FI-8)', () async {
      await service.turnOn(passphrase);
      // 5 backups (as after failed deletes), the newest two of 50 MiB.
      for (var d = 23; d <= 27; d++) {
        server.files[CloudBackupNames.forTime(DateTime.utc(2026, 11, d, 8))] =
            Uint8List(d >= 26 ? 50 << 20 : 1);
      }
      final result = await service.backUp(db);
      final names = server.files.keys.toList()..sort();
      expect(names.map((n) => n.substring(14, 22)), ['20261127', '20261128']);
      expect(result.pruned, 4);
      expect(server.deletes, 1, reason: 'all before the upload');
    });

    test('a full server refuses; the backups in the account stay', () async {
      await service.turnOn(passphrase);
      final old = CloudBackupNames.forTime(DateTime.utc(2026, 11, 27, 8));
      server.files[old] = Uint8List.fromList([1, 2, 3]);
      server.serverFull = true;
      expect(
        await problemOf(() => service.backUp(db)),
        CloudBackupProblem.serverFull,
      );
      expect(server.files.keys, [old]);
      expect(workLeft(), isFalse);
    });

    test('a failed delete does not fail the backup', () async {
      await service.turnOn(passphrase);
      server.files[CloudBackupNames.forTime(DateTime.utc(2026, 11, 28, 8))] =
          Uint8List.fromList([1, 2, 3]);
      server.failDelete = true;
      final result = await service.backUp(db);
      expect(result.pruned, 0);
      expect(server.files, hasLength(2));
    });

    test('an upload that did not arrive whole fails', () async {
      await service.turnOn(passphrase);
      server.truncateListing = true;
      expect(
        await problemOf(() => service.backUp(db)),
        CloudBackupProblem.server,
      );
      expect(workLeft(), isFalse);
    });

    test('offline: nothing is kept on the device', () async {
      await service.turnOn(passphrase);
      server.offline = true;
      expect(
        await problemOf(() => service.backUp(db)),
        CloudBackupProblem.offline,
      );
      expect(workLeft(), isFalse);
      server.offline = false;
      final result = await service.backUp(db);
      server.offline = true;
      expect(
        await problemOf(() => service.stageRestore(result.entry)),
        CloudBackupProblem.offline,
      );
      expect(workLeft(), isFalse);
      expect(Directory(p.join(dir.path, 'restore')).existsSync(), isFalse);
    });

    test('the data check stops a backup unless allowed', () async {
      await service.turnOn(passphrase);
      // A category line one centavo off: the transaction no longer balances.
      await db.customStatement(
        'UPDATE ledger_entries SET amount_minor = amount_minor + 1 '
        'WHERE id = (SELECT id FROM ledger_entries '
        'WHERE category_id IS NOT NULL LIMIT 1)',
      );
      await expectLater(
        service.backUp(db),
        throwsA(isA<BackupLedgerIssuesException>()),
      );
      expect(server.uploads, 0);
      expect(workLeft(), isFalse);
      final result = await service.backUp(db, allowLedgerIssues: true);
      expect(server.files.keys, [result.entry.name]);
    });
  });
}

final class _FailingAuth implements AuthService {
  _FailingAuth(this.problem);
  final AuthProblem problem;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<String> accessToken() async => throw AuthFailure(problem);
}
