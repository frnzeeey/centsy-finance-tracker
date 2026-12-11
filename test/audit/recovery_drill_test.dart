import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/database_exceptions.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:centsy_finance_tracker/features/backup/application/backup_service.dart';
import 'package:centsy_finance_tracker/features/backup/data/backup_exceptions.dart';
import 'package:centsy_finance_tracker/features/backup/data/backup_format.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/application/cloud_backup_service.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_key_store.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_integrity_service.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_service.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../drift/centsy/generated/schema.dart';
import '../support/fake_cloud_backup_api.dart';
import '../support/fake_key_store.dart';
import '../support/fake_sync_server.dart';
import '../support/ledger_harness.dart';
import 'audit_check.dart';
import 'audit_personas.dart';
import 'audit_run.dart';

/// M7.4 backup and recovery drills (Phase 7, MASTER_ROADMAP): each drill
/// takes a person's two years of data (the M7.1 personas), loses it in one
/// way or another, recovers it the way a person would, and then runs the
/// whole M7.1 audit on what came back: every figure on screen must equal
/// the independent recomputation from what the person did. A drill that
/// cannot recover must refuse with its reason and leave the device as it
/// was.
///
/// * a local backup, plain or with a passphrase, restored on a new device,
///   over a device holding other data, and on a device whose key was lost;
/// * a backup from every earlier schema version (v1–v11), migrated forward
///   while it is restored;
/// * damaged, cut, mismatched, newer and wrong-passphrase files, and a
///   damaged database on the device itself;
/// * a cloud backup restored on another device;
/// * a synced device restored from an older backup of itself, then synced,
///   and another device joining after it.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  const passphrase = 'long walk home';
  final clock = FixedClock(
    DateTime.utc(2026, 11, 21, 9).millisecondsSinceEpoch,
  );

  late Directory root;
  final open = <CentsyDatabase>[];

  setUp(() => root = Directory.systemTemp.createTempSync('centsy_drill_'));

  tearDown(() async {
    for (final db in open) {
      await db.close();
    }
    open.clear();
    try {
      root.deleteSync(recursive: true);
    } on FileSystemException {
      // Best-effort on Windows.
    }
  });

  _Device device(String name) => _Device(
    Directory(p.join(root.path, name))..createSync(recursive: true),
    clock,
  );

  Future<CentsyDatabase> openOn(_Device d) async {
    final db = await CentsyDatabase.open(d.file, d.keys);
    open.add(db);
    return db;
  }

  Future<void> close(CentsyDatabase db) async {
    open.remove(db);
    await db.close();
  }

  /// [persona]'s two years on [d]'s encrypted file, automatic bills
  /// recorded up to the audit day (as the app does on start), so a backup
  /// taken now holds everything the book expects.
  Future<AuditRun> person(Persona persona, _Device d) async {
    final r = await AuditRun.start(
      seed: 7,
      today: auditToday,
      into: await openOn(d),
    );
    await persona(r);
    await r.runRecurring();
    return r;
  }

  /// Swaps [staged] in on [d] (closing [current] first, when the device
  /// has its database open) and opens the restored database.
  Future<CentsyDatabase> restore(
    _Device d,
    StagedRestore staged, {
    CentsyDatabase? current,
  }) async {
    if (current != null) await close(current);
    await d.backups.commit(staged);
    expect(BackupService.applyPendingRestore(d.file, clock: clock), isTrue);
    return openOn(d);
  }

  /// The M7.1 audit of [r]'s book against [db].
  Future<AuditCheck> audit(AuditRun r, CentsyDatabase db) async {
    final check = AuditCheck(r.on(db));
    await check.run();
    return check;
  }

  void expectEveryFigure(AuditCheck check) {
    expect(check.differences.take(40).toList(), isEmpty);
    expect(check.checked, greaterThan(1000));
  }

  // -------------------------------------------------------------- local

  group('a local backup', () {
    for (final MapEntry(key: name, value: persona) in personas.entries) {
      test('$name: plain and with a passphrase, restored on a new device '
          'and over a device holding other data, every figure equal', () async {
        final a = device('a');
        final r = await person(persona, a);
        final plain = await a.backups.create(r.h.db, a.out('plain.centsy'));
        final locked = await a.backups.create(
          r.h.db,
          a.out('locked.centsy'),
          passphrase: passphrase,
        );
        expect(plain.manifest.isEncrypted, isFalse);
        expect(locked.manifest.isEncrypted, isTrue);
        expect(locked.manifest.counts, plain.manifest.counts);

        // A new install: no database, no key yet.
        final b = device('b');
        final toNew = await b.backups.stage(
          locked.file,
          passphrase: passphrase,
        );
        expect(toNew.integrity.isHealthy, isTrue);
        expectEveryFigure(await audit(r, await restore(b, toNew)));

        // A device with its own, different data: replaced, and kept.
        final c = device('c');
        final other = await LedgerHarness.create(into: await openOn(c));
        final toUsed = await c.backups.stage(plain.file);
        final restored = await restore(c, toUsed, current: other.db);
        expectEveryFigure(await audit(r, restored));
        expect(
          Directory(
            p.join(c.dir.path, 'backups'),
          ).listSync().map((f) => p.basename(f.path)),
          contains(startsWith('centsy.replaced.')),
        );
      }, timeout: const Timeout(Duration(minutes: 5)));
    }

    test('the device lost its key (data locked after a system reset): the '
        'backup saves a new key and every figure comes back', () async {
      final a = device('a');
      final r = await person(student, a);
      final backup = await a.backups.create(
        r.h.db,
        a.out('locked.centsy'),
        passphrase: passphrase,
      );
      await close(r.h.db);

      a.keys = FakeKeyStore(); // the key is gone; the file is still there
      await expectLater(
        CentsyDatabase.open(a.file, a.keys),
        throwsA(isA<DatabaseKeyMissingException>()),
      );
      final staged = await a.backups.stage(backup.file, passphrase: passphrase);
      expectEveryFigure(await audit(r, await restore(a, staged)));
      expect(await a.keys.readKey(), isNotNull);
    }, timeout: const Timeout(Duration(minutes: 5)));
  });

  // ------------------------------------------------------ schema versions

  group('a backup made by every earlier version of Centsy', () {
    // What arrived in which schema version. A backup from before it has
    // none of that data, so only those figures may differ; every other
    // figure must equal the book.
    const introduced = <String, int>{
      'budget ': 2, // budgets (M3.4)
      'goal': 3, // savings goals (M3.5): "goals", "goal …"
      'recurring ': 4, // automatic templates (M3.6)
      'debt': 5, // debt details (M4.1): "debts", "debt …"
    };

    bool explained(String difference, int version) => introduced.entries.any(
      (e) => version < e.value && difference.startsWith(e.key),
    );

    // The person abroad needs exchange rates (schema v8) for every figure
    // in pesos, so their older backups are left out.
    final firstVersion = {'student': 1, 'household': 1, 'abroad': 8};

    for (final MapEntry(key: name, value: persona) in personas.entries) {
      test('$name: restored from v${firstVersion[name]}–'
          'v${CentsyDatabase.latestSchemaVersion - 1}, every row comes back '
          'and every figure the data allows equals the book', () async {
        final a = device('a');
        final r = await person(persona, a);
        final verifier = SchemaVerifier(GeneratedHelper());
        final seen = <String>{};
        for (final version in GeneratedHelper.versions) {
          if (version < firstVersion[name]! ||
              version == CentsyDatabase.latestSchemaVersion) {
            continue;
          }
          final d = device('v$version');
          final (backup, columns, rows) = await _backupAt(
            version,
            r.h.db,
            verifier,
            d.out('v$version.centsy'),
          );
          final staged = await d.backups.stage(backup);
          expect(staged.manifest.schemaVersion, version);
          final restored = await restore(d, staged);
          expect(
            await _rows(restored, columns),
            rows,
            reason: 'v$version: every row of the old file, column for column',
          );
          final check = await audit(r, restored);
          final unexplained = [
            for (final x in check.differences)
              if (!explained(x, version)) x,
          ];
          expect(unexplained.take(40).toList(), isEmpty, reason: 'v$version');
          expect(check.checked, greaterThan(1000));
          final kinds = check.differences.map((x) => x.split(' ').first);
          seen.addAll(kinds);
          // ignore: avoid_print
          print(
            'DRILL $name v$version: ${check.checked} figures checked, '
            '${check.differences.length} differences '
            '(${kinds.toSet().join(', ')})',
          );
          await close(restored);
        }
        // The allowance is used: older backups really lacked those figures.
        if (firstVersion[name] == 1) {
          expect(
            seen,
            containsAll(['budget', 'goals:', 'recurring', 'debts:']),
          );
        }
      }, timeout: const Timeout(Duration(minutes: 10)));
    }
  });

  // --------------------------------------------------------------- refused

  group('a file that cannot be restored', () {
    late _Device a;
    late AuditRun r;
    late BackupResult good;
    late Uint8List goodBytes;
    late List<int> before;

    setUp(() async {
      a = device('a');
      r = await person(student, a);
      good = await a.backups.create(
        r.h.db,
        a.out('good.centsy'),
        passphrase: passphrase,
      );
      goodBytes = good.file.readAsBytesSync();
      before = await _hash(a.file);
    });

    /// Restoring [file] on the device is refused with [error], and the
    /// device is exactly as it was: same file, nothing staged, and every
    /// figure still equal to the book.
    Future<void> refused(
      File file,
      Matcher error, {
      String? pass = passphrase,
    }) async {
      await expectLater(
        a.backups.stage(file, passphrase: pass),
        throwsA(error),
      );
      expect(Directory(p.join(a.dir.path, 'restore')).existsSync(), isFalse);
      expect(BackupService.pendingRestoreFile(a.file).existsSync(), isFalse);
      expect(await _hash(a.file), before);
    }

    File variant(String name, List<int> bytes) =>
        a.out(name)..writeAsBytesSync(bytes);

    test('each is refused with its reason; the device keeps every figure, '
        'and the right file and passphrase still restore', () async {
      // The passphrase.
      await refused(
        good.file,
        isA<BackupPassphraseRequiredException>(),
        pass: null,
      );
      await refused(
        good.file,
        isA<BackupWrongPassphraseException>(),
        pass: 'long walk hom',
      );
      await refused(
        good.file,
        isA<BackupWrongPassphraseException>(),
        pass: 'Long walk home',
      );
      await refused(
        good.file,
        isA<BackupWrongPassphraseException>(),
        pass: '$passphrase ',
      );

      // Not a backup any more: empty, cut short, or overwritten.
      await refused(
        variant('empty.centsy', []),
        isA<BackupNotRecognizedException>(),
      );
      for (final keep in [22, goodBytes.length ~/ 2, goodBytes.length - 1]) {
        await refused(
          variant('cut-$keep.centsy', goodBytes.sublist(0, keep)),
          isA<BackupNotRecognizedException>(),
        );
      }

      // The database inside changed: bytes flipped in the stored entry
      // (the ZIP's own check), and a database whose hash was made to match.
      final entry = _entries(good.file)[BackupFormat.databaseEntry]!;
      final offset = _indexOf(goodBytes, entry.sublist(4096, 4096 + 64));
      expect(offset, greaterThan(0), reason: 'the database is stored as is');
      final flipped = Uint8List.fromList(goodBytes);
      flipped[offset + 10] ^= 0xff;
      await refused(
        variant('flipped.centsy', flipped),
        anyOf(
          isA<BackupDamagedException>(),
          isA<BackupNotRecognizedException>(),
        ),
      );
      final pages = Uint8List.fromList(entry);
      for (var i = 8192; i < 8192 + 4096; i++) {
        pages[i] ^= 0x5a;
      }
      await refused(
        _zip(a.out('pages.centsy'), good.manifest, pages, rehash: true),
        // The pages no longer decrypt to a valid database: SQLite's check.
        isA<BackupDamagedException>().having(
          (e) => e.message,
          'message',
          'integrity check failed',
        ),
      );

      // Mismatched parts: another backup's database with this manifest,
      // and this database with a manifest from a smaller backup.
      final b = device('b');
      final otherData = await LedgerHarness.create(into: await openOn(b));
      final other = await b.backups.create(
        otherData.db,
        b.out('other.centsy'),
        passphrase: passphrase,
      );
      final otherEntry = _entries(other.file)[BackupFormat.databaseEntry]!;
      await refused(
        _zip(a.out('swapped.centsy'), good.manifest, otherEntry),
        isA<BackupDamagedException>(),
      );
      await refused(
        _zip(
          a.out('counts.centsy'),
          _manifest(good.manifest, counts: other.manifest.counts),
          entry,
          rehash: true,
        ),
        isA<BackupDamagedException>(),
      );

      // Made by a newer Centsy.
      await refused(
        _zip(
          a.out('newer.centsy'),
          _manifest(
            good.manifest,
            schemaVersion: CentsyDatabase.latestSchemaVersion + 1,
          ),
          entry,
        ),
        isA<BackupNewerThanAppException>(),
      );

      // After all that, the device still shows every figure, and the good
      // file restores on another device.
      expectEveryFigure(await audit(r, r.h.db));
      final c = device('c');
      final staged = await c.backups.stage(good.file, passphrase: passphrase);
      expectEveryFigure(await audit(r, await restore(c, staged)));
    }, timeout: const Timeout(Duration(minutes: 5)));

    test('the database on the device is damaged: the backup replaces it and '
        'every figure comes back', () async {
      await close(r.h.db);
      final bytes = a.file.readAsBytesSync();
      for (var i = bytes.length ~/ 3; i < bytes.length ~/ 3 + 16384; i++) {
        bytes[i] ^= 0x5a;
      }
      a.file.writeAsBytesSync(bytes);
      expect(await _damaged(a), isTrue, reason: 'the damage is noticed');

      final staged = await a.backups.stage(good.file, passphrase: passphrase);
      expectEveryFigure(await audit(r, await restore(a, staged)));
    }, timeout: const Timeout(Duration(minutes: 5)));
  });

  // ----------------------------------------------------------------- cloud

  test('a cloud backup restored on another device: every figure equal; '
      'a wrong passphrase is refused', () async {
    final server = FakeCloudBackupApi();
    CloudBackupService cloud(_Device d, CloudBackupKeyStore keys) =>
        CloudBackupService(
          backups: d.backups,
          api: server,
          keys: keys,
          currentUserId: () => 'user-1',
          databaseFile: d.file,
          clock: clock,
        );

    final a = device('a');
    final r = await person(household, a);
    final here = cloud(a, MemoryCloudBackupKeyStore());
    await here.turnOn(passphrase);
    final uploaded = await here.backUp(r.h.db);

    final b = device('b');
    final there = cloud(b, MemoryCloudBackupKeyStore());
    final entries = await there.list();
    expect(entries, [uploaded.entry]);
    await expectLater(
      there.stageRestore(entries.single, passphrase: 'short walk home'),
      throwsA(isA<BackupWrongPassphraseException>()),
    );
    expect(BackupService.pendingRestoreFile(b.file).existsSync(), isFalse);
    final staged = await there.stageRestore(
      entries.single,
      passphrase: passphrase,
    );
    expect(staged.integrity.isHealthy, isTrue);
    expectEveryFigure(await audit(r, await restore(b, staged)));
  }, timeout: const Timeout(Duration(minutes: 5)));

  // ------------------------------------------------------------------ sync

  test('a synced device restored from an older backup of itself: syncing '
      'brings back what came after the backup, every figure equal; a device '
      'joining afterwards shows the same', () async {
    const user = 'user-1';
    final server = FakeSyncServer();
    SyncService syncOf(CentsyDatabase db, FixedClock c) => SyncService(
      SyncStore(
        db,
        clock: c,
        ids: UuidV7Generator(clock: c),
      ),
      server.api(user),
      currentUserId: () => user,
    );

    final a = device('a');
    final r = await person(student, a);
    final first = await syncOf(r.h.db, r.h.clock).turnOn(r.p);
    expect((first.pushed.conflicts, first.pushed.rejected), (0, 0));

    final backup = await a.backups.create(r.h.db, a.out('older.centsy'));

    // Life goes on after the backup, on this device, and is synced.
    final wallet = r.book.accounts.values.firstWhere((x) => !x.liability).id;
    final food = r.book.categories.values
        .firstWhere((c) => !c.income && c.parentId == null)
        .id;
    final kept = <String>[
      for (var i = 0; i < 12; i++)
        await r.expense(wallet, [(food, 1000 + 125 * i)], 20261110 + i % 10),
    ];
    await r.editExpense(kept[0], wallet, [(food, 99900)], 20261112);
    await r.delete(kept[1]);
    await r.delete(kept[2]);
    final salary = r.book.categories.values.firstWhere((c) => c.income).id;
    await r.income(wallet, [(salary, 4200000)], 20261115);
    final after = await syncOf(r.h.db, r.h.clock).syncNow();
    expect((after.pushed.conflicts, after.pushed.rejected), (0, 0));

    // Restored: the device holds only what the backup had, until it syncs.
    final staged = await a.backups.stage(backup.file);
    final restored = await restore(a, staged, current: r.h.db);
    final behind = await audit(r, restored);
    expect(
      behind.differences,
      isNotEmpty,
      reason: 'the later edits are missing',
    );

    final caughtUp = await syncOf(
      restored,
      FixedClock(r.h.clock.millis),
    ).syncNow();
    expect(caughtUp.pulled.failed, 0);
    expectEveryFigure(await audit(r, restored));
    final store = SyncStore(
      restored,
      clock: clock,
      ids: UuidV7Generator(clock: clock),
    );
    expect(await store.openIssues(), isEmpty, reason: 'nothing held');
    expect(
      (await restored.select(restored.syncOutboxTable).get()),
      isEmpty,
      reason: 'nothing queued',
    );

    // Another device joins the account afterwards.
    final joined = CentsyDatabase(
      NativeDatabase.memory(setup: configureConnection),
    );
    open.add(joined);
    final joinClock = FixedClock(r.h.clock.millis + 60000);
    await SyncStore(
      joined,
      clock: joinClock,
      ids: UuidV7Generator(clock: joinClock),
    ).link(user);
    final pulled = await syncOf(joined, joinClock).syncNow();
    expect(pulled.pulled.failed, 0);
    expectEveryFigure(await audit(r, joined));
  }, timeout: const Timeout(Duration(minutes: 5)));
}

/// One device's folder: its database file, key store and backup service.
final class _Device {
  _Device(this.dir, this.clock) : keys = FakeKeyStore();

  final Directory dir;
  final FixedClock clock;
  FakeKeyStore keys;

  File get file => File(p.join(dir.path, 'centsy.db'));

  BackupService get backups => BackupService(
    databaseFile: file,
    keyStore: keys,
    clock: clock,
    kdfIterations: 20000, // fast drills; production uses 600,000
  );

  File out(String name) =>
      File(p.join(dir.path, 'out', name))..parent.createSync(recursive: true);
}

/// A backup as Centsy at schema [version] would have written it, holding
/// [source]'s data as far as that version could: every table that version
/// has, with the columns it has (later migrations only add tables and
/// nullable columns, so this is exactly what an older app held). Returns
/// the file, and each table's columns and rows as it holds them.
Future<
  (File, Map<String, List<String>>, Map<String, List<Map<String, Object?>>>)
>
_backupAt(
  int version,
  CentsyDatabase source,
  SchemaVerifier verifier,
  File out,
) async {
  final schema = (await verifier.schemaAt(version)).rawDatabase;
  final sql = schema
      .select(
        'SELECT sql FROM sqlite_master WHERE sql IS NOT NULL AND name NOT '
        "LIKE 'sqlite_%' ORDER BY CASE type WHEN 'table' THEN 0 ELSE 1 END",
      )
      .map((r) => r['sql'] as String)
      .toList();
  final file = File(p.join(out.parent.path, 'v$version.db'));
  final raw = sqlite3.open(file.path);
  final rows = <String, List<Map<String, Object?>>>{};
  final columnsOf = <String, List<String>>{};
  try {
    raw.execute('PRAGMA foreign_keys = ON');
    sql.forEach(raw.execute);
    final tables = {
      for (final r in raw.select(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT "
        "LIKE 'sqlite_%'",
      ))
        r['name'] as String,
    };
    raw.execute('BEGIN');
    // The app's table order puts what is referred to first.
    for (final t in source.allTables.map((t) => t.actualTableName)) {
      if (!tables.contains(t)) continue;
      final columns = [
        for (final c in raw.select('PRAGMA table_info("$t")'))
          c['name'] as String,
      ];
      final list = '"${columns.join('", "')}"';
      final data = await source
          .customSelect('SELECT $list FROM "$t" ORDER BY rowid')
          .get();
      final insert = raw.prepare(
        'INSERT INTO "$t" ($list) VALUES '
        '(${List.filled(columns.length, '?').join(', ')})',
      );
      try {
        for (final row in data) {
          insert.execute([for (final c in columns) row.data[c]]);
        }
      } finally {
        insert.close();
      }
      rows[t] = [for (final row in data) row.data];
      columnsOf[t] = columns;
    }
    raw.execute('COMMIT');
    raw.userVersion = version;
  } finally {
    raw.close();
  }
  final bytes = file.readAsBytesSync();
  file.deleteSync();
  final manifest = BackupManifest(
    appVersion: '0.$version.0',
    schemaVersion: version,
    createdAt: DateTime.utc(2026, 11, 21),
    counts: {
      for (final MapEntry(:key, :value) in rows.entries) key: value.length,
    },
    databaseBytes: bytes.length,
    databaseSha256: sha256.convert(bytes).toString(),
  );
  return (_zip(out, manifest, bytes), columnsOf, rows);
}

/// Every row of each table in [columns] of [db], in rowid order, with only
/// those columns (the ones the old file had).
Future<Map<String, List<Map<String, Object?>>>> _rows(
  CentsyDatabase db,
  Map<String, List<String>> columns,
) async => {
  for (final MapEntry(key: t, value: cols) in columns.entries)
    t: [
      for (final r
          in await db
              .customSelect(
                'SELECT "${cols.join('", "')}" FROM "$t" ORDER BY rowid',
              )
              .get())
        r.data,
    ],
};

/// A backup ZIP of [manifest] and [database]; with [rehash], the manifest
/// is made to describe [database] (size and hash) so only deeper checks
/// can refuse it.
File _zip(
  File out,
  BackupManifest manifest,
  List<int> database, {
  bool rehash = false,
}) {
  final m = rehash
      ? _manifest(
          manifest,
          databaseBytes: database.length,
          databaseSha256: sha256.convert(database).toString(),
        )
      : manifest;
  final zip = Archive()
    ..add(
      ArchiveFile.bytes(
        BackupFormat.manifestEntry,
        utf8.encode(m.toJsonString()),
      ),
    )
    ..add(ArchiveFile.bytes(BackupFormat.databaseEntry, database));
  return out..writeAsBytesSync(ZipEncoder().encodeBytes(zip));
}

BackupManifest _manifest(
  BackupManifest m, {
  int? schemaVersion,
  Map<String, int>? counts,
  int? databaseBytes,
  String? databaseSha256,
}) => BackupManifest(
  appVersion: m.appVersion,
  schemaVersion: schemaVersion ?? m.schemaVersion,
  createdAt: m.createdAt,
  counts: counts ?? m.counts,
  databaseBytes: databaseBytes ?? m.databaseBytes,
  databaseSha256: databaseSha256 ?? m.databaseSha256,
  encryption: m.encryption,
);

Map<String, Uint8List> _entries(File backup) => {
  for (final f in ZipDecoder().decodeBytes(backup.readAsBytesSync()))
    f.name: f.content,
};

int _indexOf(List<int> haystack, List<int> needle) {
  outer:
  for (var i = 0; i + needle.length <= haystack.length; i++) {
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) continue outer;
    }
    return i;
  }
  return -1;
}

Future<List<int>> _hash(File f) async =>
    (await sha256.bind(f.openRead()).first).bytes;

/// Whether the app notices [d]'s database is damaged: it refuses to open
/// it, or SQLite's check or the data check fails on it.
Future<bool> _damaged(_Device d) async {
  final CentsyDatabase db;
  try {
    db = await CentsyDatabase.open(d.file, d.keys);
  } on Object {
    return true;
  }
  try {
    final rows = await db.customSelect('PRAGMA integrity_check').get();
    if (rows.length != 1 || rows.single.data.values.first != 'ok') return true;
    return !(await LedgerIntegrityService(db).check()).isHealthy;
  } on Object {
    return true;
  } finally {
    await db.close();
  }
}
