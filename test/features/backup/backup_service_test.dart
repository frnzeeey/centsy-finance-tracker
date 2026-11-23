import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/database_exceptions.dart';
import 'package:centsy_finance_tracker/core/database/database_key_store.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:centsy_finance_tracker/features/attachments/data/attachment_repository.dart';
import 'package:centsy_finance_tracker/features/backup/application/backup_service.dart';
import 'package:centsy_finance_tracker/features/backup/data/backup_exceptions.dart';
import 'package:centsy_finance_tracker/features/backup/data/backup_format.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_integrity_service.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../../drift/centsy/generated/schema.dart';
import '../../drift/centsy/migration_test.dart' show seedV1, v1Tables;
import '../../support/app_harness.dart';
import '../../support/fake_key_store.dart';
import '../../support/sample_history.dart';

/// Local backup and restore on real encrypted files (SECURITY_REQUIREMENTS
/// §4): round trips equal, and every bad, newer or tampered file is refused
/// before the current database is touched.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory dir;
  late File dbFile;
  late FakeKeyStore keys;
  late CentsyDatabase db;
  late SeededApp app;
  late BackupService service;
  final clock = FixedClock(1763800000000);

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('centsy_backup_');
    dbFile = File(p.join(dir.path, 'centsy.db'));
    keys = FakeKeyStore();
    db = await CentsyDatabase.open(dbFile, keys);
    app = await SeededApp.create(into: db);
    await seedSampleHistory(app);
    service = BackupService(
      databaseFile: dbFile,
      keyStore: keys,
      clock: clock,
      kdfIterations: 20000, // fast tests; production uses 600,000
    );
  });

  tearDown(() async {
    await db.close();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Best-effort on Windows.
    }
  });

  File out(String name) =>
      File(p.join(dir.path, 'out', name))..parent.createSync(recursive: true);

  /// Every row of every table, in a stable order.
  Future<Map<String, List<Map<String, Object?>>>> dump(CentsyDatabase d) async {
    final result = <String, List<Map<String, Object?>>>{};
    for (final t in d.allTables) {
      final rows = await d
          .customSelect('SELECT * FROM "${t.actualTableName}" ORDER BY rowid')
          .get();
      result[t.actualTableName] = [for (final r in rows) r.data];
    }
    return result;
  }

  Future<void> addExpense(CentsyDatabase d, int pesos) async {
    final food = (await (d.select(
      d.categoryTable,
    )..where((c) => c.name.equals('Food'))).getSingle()).id;
    await LedgerService(
      LedgerRepository(
        d,
        clock: clock,
        ids: UuidV7Generator(clock: clock),
      ),
    ).record(
      app.profileId,
      ExpenseDraft(
        accountId: app.accountIds['cash']!,
        lines: [CategoryLine(food, Money(pesos * 100, Currencies.php))],
        occurredOn: CalendarDate(2026, 11, 20),
      ),
    );
  }

  /// Closes the database, swaps the staged copy in and reopens.
  Future<CentsyDatabase> restoreAndReopen(StagedRestore staged) async {
    await db.close();
    await service.commit(staged);
    expect(BackupService.applyPendingRestore(dbFile, clock: clock), isTrue);
    return db = await CentsyDatabase.open(dbFile, keys);
  }

  group('round trip', () {
    test('plain: the restored database equals the backed-up one', () async {
      final before = await dump(db);
      final result = await service.create(db, out('plain.centsy'));
      final m = result.manifest;
      expect(m.formatVersion, 1);
      expect(m.schemaVersion, CentsyDatabase.latestSchemaVersion);
      expect(m.isEncrypted, isFalse);
      expect(m.appVersion, '0.1.0');
      expect(m.createdAt, DateTime.utc(2025, 11, 22, 8, 26, 40));
      expect(m.counts['transactions'], before['transactions']!.length);
      expect(m.counts.keys, containsAll(before.keys));

      // Changed after the backup; restoring brings back the backed-up state.
      await addExpense(db, 999);
      final staged = await service.stage(result.file);
      expect(staged.integrity.isHealthy, isTrue);
      expect(staged.manifest.databaseSha256, m.databaseSha256);
      final restored = await restoreAndReopen(staged);
      expect(await dump(restored), before);

      // The replaced database is kept, with the change, and still opens.
      final kept = Directory(p.join(dir.path, 'backups'))
          .listSync()
          .whereType<File>()
          .where((f) => p.basename(f.path).contains('.replaced.'))
          .where((f) => f.path.endsWith('.db'))
          .single;
      final old = sqlite3.open(kept.path);
      addTearDown(old.close);
      configureEncryptedConnection(old, keys.key!);
      expect(
        old.select('SELECT count(*) AS n FROM transactions').single['n'],
        before['transactions']!.length + 1,
      );
      // Working folders are gone.
      expect(Directory(p.join(dir.path, 'restore')).existsSync(), isFalse);
      expect(Directory(p.join(dir.path, 'backup-work')).existsSync(), isFalse);
    });

    test('with a passphrase: encrypted inside, needed to restore', () async {
      final before = await dump(db);
      final result = await service.create(
        db,
        out('secret.centsy'),
        passphrase: 'correct horse',
      );
      expect(result.manifest.encryption!.kdfIterations, 20000);
      final inner = _entry(result.file, BackupFormat.databaseEntry);
      expect(
        ascii.decode(inner.sublist(0, 15), allowInvalid: true),
        isNot('SQLite format 3'),
      );
      // Nothing readable inside: no payee, account or category name.
      expect(latin1.decode(inner).contains('BPI Savings'), isFalse);

      final manifest = await service.readManifest(result.file);
      expect(manifest.isEncrypted, isTrue);
      await expectLater(
        service.stage(result.file),
        throwsA(isA<BackupPassphraseRequiredException>()),
      );
      await expectLater(
        service.stage(result.file, passphrase: 'wrong horse'),
        throwsA(isA<BackupWrongPassphraseException>()),
      );
      await addExpense(db, 5);
      final staged = await service.stage(
        result.file,
        passphrase: 'correct horse',
      );
      expect(await dump(await restoreAndReopen(staged)), before);
    });

    test('attached files travel inside the backup, encrypted, and come back '
        'intact (M4.6a)', () async {
      final txn =
          await (db.select(db.transactionTable)
                ..where((t) => t.deletedAt.isNull())
                ..limit(1))
              .getSingle();
      final files = AttachmentRepository(
        db,
        clock: clock,
        ids: UuidV7Generator(clock: clock),
      );
      // A JPEG with a recognisable body.
      final photo = Uint8List.fromList([
        0xFF,
        0xD8,
        0xFF,
        ...utf8.encode('SECRET-RECEIPT-BODY' * 50),
      ]);
      final id = await files.add(
        app.profileId,
        txn.id,
        fileName: 'receipt.jpg',
        bytes: photo,
      );
      final result = await service.create(
        db,
        out('files.centsy'),
        passphrase: 'correct horse',
      );
      expect(result.manifest.counts['attachments'], 1);
      expect(result.manifest.counts['attachment_contents'], 1);
      final inner = _entry(result.file, BackupFormat.databaseEntry);
      expect(latin1.decode(inner).contains('SECRET-RECEIPT-BODY'), isFalse);

      await files.remove(app.profileId, id);
      final staged = await service.stage(
        result.file,
        passphrase: 'correct horse',
      );
      final restored = await restoreAndReopen(staged);
      final again = AttachmentRepository(
        restored,
        clock: clock,
        ids: UuidV7Generator(clock: clock),
      );
      expect(await again.read(app.profileId, id), photo);
    });

    test('without a passphrase the database inside is plain SQLite', () async {
      final result = await service.create(db, out('plain.centsy'));
      final inner = _entry(result.file, BackupFormat.databaseEntry);
      expect(ascii.decode(inner.sublist(0, 15)), 'SQLite format 3');
    });

    test('a short passphrase is refused', () async {
      await expectLater(
        service.create(db, out('x.centsy'), passphrase: 'short'),
        throwsArgumentError,
      );
    });

    test('an older backup (v1) migrates forward when restored', () async {
      final v1 = await _v1Backup(dir);
      final staged = await service.stage(v1);
      expect(staged.manifest.schemaVersion, 1);
      // The migration test's minimal v1 data has no system categories;
      // the check reports that and nothing else.
      expect(staged.integrity.kinds, {
        IntegrityIssueKind.missingSystemCategory,
      });
      final restored = await restoreAndReopen(staged);
      final version = await restored
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.data.values.first, CentsyDatabase.latestSchemaVersion);
      expect(await restored.select(restored.accountTable).get(), isNotEmpty);
      expect(await restored.select(restored.goalTable).get(), isEmpty);
    });
  });

  group('refused before anything changes', () {
    late File good;
    late List<int> dbBytesBefore;

    setUp(() async {
      good = (await service.create(db, out('good.centsy'))).file;
      dbBytesBefore = await _hash(dbFile);
    });

    Future<void> refused(File backup, Matcher error, {String? pass}) async {
      await expectLater(
        service.stage(backup, passphrase: pass),
        throwsA(error),
      );
      expect(Directory(p.join(dir.path, 'restore')).existsSync(), isFalse);
      expect(BackupService.pendingRestoreFile(dbFile).existsSync(), isFalse);
      expect(await _hash(dbFile), dbBytesBefore);
    }

    test('not a ZIP, missing file, no manifest, no database', () async {
      final junk = out('junk.centsy')..writeAsBytesSync(List.filled(500, 7));
      await refused(junk, isA<BackupNotRecognizedException>());
      await refused(out('nope.centsy'), isA<BackupNotRecognizedException>());
      await refused(
        _rewrite(good, out('a.centsy'), drop: BackupFormat.manifestEntry),
        isA<BackupNotRecognizedException>(),
      );
      await refused(
        _rewrite(good, out('b.centsy'), drop: BackupFormat.databaseEntry),
        isA<BackupNotRecognizedException>(),
      );
    });

    test('a malformed manifest', () async {
      for (final (i, edit) in <void Function(Map<String, dynamic>)>[
        (m) => m['format'] = 'other-app',
        (m) => m['formatVersion'] = 'one',
        (m) => m.remove('createdAt'),
        (m) => m['counts'] = {'x"; DROP TABLE accounts; --': 1},
        (m) => m['counts'] = {'accounts': -1},
        (m) => _section(m, 'database')['sha256'] = 'abc',
        (m) => _section(m, 'database')['file'] = '../../evil.db',
        (m) => m['encryption'] = {'cipher': 'rot13', 'kdf': 'none'},
        (m) => m['encryption'] = {
          'cipher': 'chacha20',
          'kdf': 'pbkdf2-sha256',
          'kdfIterations': 1,
        },
      ].indexed) {
        await refused(
          _rewrite(good, out('m$i.centsy'), manifest: edit),
          isA<BackupNotRecognizedException>(),
        );
      }
      final notJson = _rewrite(
        good,
        out('nj.centsy'),
        rawManifest: utf8.encode('{not json'),
      );
      await refused(notJson, isA<BackupNotRecognizedException>());
    });

    test('made by a newer Centsy (schema or format)', () async {
      await refused(
        _rewrite(
          good,
          out('s.centsy'),
          manifest: (m) => m['schemaVersion'] = 99,
        ),
        isA<BackupNewerThanAppException>().having(
          (e) => e.schemaVersion,
          'schemaVersion',
          99,
        ),
      );
      await refused(
        _rewrite(
          good,
          out('f.centsy'),
          manifest: (m) => m['formatVersion'] = 2,
        ),
        isA<BackupNewerThanAppException>(),
      );
    });

    test('a changed database: hash, size, counts', () async {
      // One byte changed, manifest left as it was.
      await refused(
        _rewrite(good, out('h.centsy'), database: _flipByte(5000)),
        isA<BackupDamagedException>(),
      );
      // Size claimed differently.
      await refused(
        _rewrite(
          good,
          out('z.centsy'),
          manifest: (m) => _bump(_section(m, 'database'), 'bytes'),
        ),
        isA<BackupDamagedException>(),
      );
      // Counts that do not match the rows.
      await refused(
        _rewrite(
          good,
          out('c.centsy'),
          manifest: (m) => _bump(_section(m, 'counts'), 'transactions'),
        ),
        isA<BackupDamagedException>(),
      );
      // A listed table that does not exist.
      await refused(
        _rewrite(
          good,
          out('t.centsy'),
          manifest: (m) => _section(m, 'counts')['ghosts'] = 0,
        ),
        isA<BackupDamagedException>(),
      );
    });

    test('damaged pages with a matching hash', () async {
      await refused(
        _rewrite(
          good,
          out('d.centsy'),
          database: _zeroRange(8192, 4096),
          rehash: true,
        ),
        isA<BackupDamagedException>(),
      );
    });

    test('a database with anything Centsy did not create', () async {
      Future<void> withExtra(String name, String sql) => refused(
        _rewrite(
          good,
          out('$name.centsy'),
          database: _editDatabase(dir, (raw) => raw.execute(sql)),
          rehash: true,
        ),
        isA<BackupDamagedException>(),
      );
      await withExtra(
        'trigger',
        'CREATE TRIGGER evil AFTER INSERT ON transactions '
            'BEGIN DELETE FROM accounts; END',
      );
      await withExtra('table', 'CREATE TABLE extra (x)');
      await withExtra('view', 'CREATE VIEW v AS SELECT 1');
      await withExtra('drop', 'DROP TRIGGER ledger_entries_currency_update');
    });

    test('a schema version that disagrees with the manifest', () async {
      await refused(
        _rewrite(
          good,
          out('v.centsy'),
          database: _editDatabase(dir, (raw) => raw.userVersion = 3),
          rehash: true,
        ),
        isA<BackupDamagedException>(),
      );
      await refused(
        _rewrite(
          good,
          out('newer.centsy'),
          database: _editDatabase(
            dir,
            (raw) => raw.userVersion = CentsyDatabase.latestSchemaVersion + 1,
          ),
          rehash: true,
        ),
        isA<BackupNewerThanAppException>(),
      );
    });

    test('a passphrase backup whose manifest says plain', () async {
      final secret = (await service.create(
        db,
        out('s.centsy'),
        passphrase: 'correct horse',
      )).file;
      await refused(
        _rewrite(
          secret,
          out('lie.centsy'),
          manifest: (m) => m['encryption'] = null,
        ),
        isA<BackupDamagedException>(),
      );
    });
  });

  group('the data check', () {
    test('problems stop a backup unless the user goes ahead', () async {
      final entry = await db
          .customSelect(
            'SELECT id FROM ledger_entries WHERE category_id IS NOT NULL '
            'LIMIT 1',
          )
          .getSingle();
      await db.customStatement(
        'UPDATE ledger_entries SET amount_minor = amount_minor + 1 '
        'WHERE id = ?',
        [entry.read<String>('id')],
      );
      await expectLater(
        service.create(db, out('x.centsy')),
        throwsA(isA<BackupLedgerIssuesException>()),
      );
      final result = await service.create(
        db,
        out('x.centsy'),
        allowLedgerIssues: true,
      );
      // Restoring it is allowed, with the problems reported.
      final staged = await service.stage(result.file);
      expect(staged.integrity.isHealthy, isFalse);
      service.discard(staged);
      expect(Directory(p.join(dir.path, 'restore')).existsSync(), isFalse);
    });
  });

  group('a device without its key (data locked)', () {
    test('restoring saves a new key and keeps the locked file', () async {
      final result = await service.create(db, out('k.centsy'));
      final before = await dump(db);
      await db.close();
      final lockedBytes = await _hash(dbFile);
      keys.key = null; // e.g. after a system reset

      final staged = await service.stage(result.file);
      expect(keys.key, isNull); // nothing saved before commit
      await service.commit(staged);
      expect(keys.key, isNotNull);
      expect(BackupService.applyPendingRestore(dbFile, clock: clock), isTrue);
      db = await CentsyDatabase.open(dbFile, keys);
      expect(await dump(db), before);
      final locked = Directory(p.join(dir.path, 'backups'))
          .listSync()
          .whereType<File>()
          .singleWhere(
            (f) =>
                f.path.endsWith('.db') &&
                p.basename(f.path).contains('.replaced.'),
          );
      expect(await _hash(locked), lockedBytes);
    });

    test('a key that cannot be saved stops the restore', () async {
      final result = await service.create(db, out('k.centsy'));
      await db.close();
      final failing = FakeKeyStore(persist: false);
      final s = BackupService(
        databaseFile: dbFile,
        keyStore: failing,
        kdfIterations: 20000,
      );
      final staged = await s.stage(result.file);
      await expectLater(
        s.commit(staged),
        throwsA(isA<DatabaseKeyPersistenceException>()),
      );
      expect(BackupService.pendingRestoreFile(dbFile).existsSync(), isFalse);
      db = await CentsyDatabase.open(dbFile, keys); // for tearDown
    });
  });

  group('applyPendingRestore', () {
    test('does nothing without a ready copy', () async {
      expect(BackupService.applyPendingRestore(dbFile), isFalse);
    });

    test('moves the -wal and -shm files with the replaced database and '
        'keeps the newest three', () async {
      await db.close();
      for (var i = 0; i < 5; i++) {
        File('${dbFile.path}-wal').writeAsStringSync('wal $i');
        BackupService.pendingRestoreFile(dbFile).writeAsStringSync('db $i');
        expect(
          BackupService.applyPendingRestore(
            dbFile,
            clock: FixedClock(1763800000000 + i * 60000),
          ),
          isTrue,
        );
      }
      expect(dbFile.readAsStringSync(), 'db 4');
      final kept =
          Directory(p.join(dir.path, 'backups'))
              .listSync()
              .map((f) => p.basename(f.path))
              .where((n) => n.contains('.replaced.'))
              .toList()
            ..sort();
      expect(kept, hasLength(6)); // 3 × (database + -wal)
      expect(kept.where((n) => n.endsWith('.db-wal')), hasLength(3));
      // The oldest kept is the third replacement (db 1 → replaced at i=2).
      final oldest = File(p.join(dir.path, 'backups', kept.first));
      expect(oldest.readAsStringSync(), 'db 1');
      db = await CentsyDatabase.open(
        File(p.join(dir.path, 'fresh.db')),
        FakeKeyStore(key: generateDatabaseKey()),
      );
    });
  });

  test('file names and the manifest round trip', () {
    expect(
      BackupFormat.fileName(DateTime(2026, 11, 22, 9, 5)),
      'centsy-backup-20261122-0905.centsy',
    );
    final m = BackupManifest(
      appVersion: '0.1.0',
      schemaVersion: 4,
      createdAt: DateTime.utc(2026, 11, 22),
      counts: const {'accounts': 3},
      databaseBytes: 4096,
      databaseSha256: 'a' * 64,
      encryption: const BackupEncryption(kdfIterations: 600000),
    );
    final back = BackupManifest.parse(m.toJsonString(), appSchemaVersion: 4);
    expect(back.counts, m.counts);
    expect(back.encryption, m.encryption);
    expect(back.encryption.hashCode, m.encryption.hashCode);
    expect(back.createdAt, m.createdAt);
    expect(back.databaseSha256, m.databaseSha256);
  });
}

// ------------------------------------------------------------------ helpers

Map<String, dynamic> _section(Map<String, dynamic> m, String key) =>
    m[key] as Map<String, dynamic>;

void _bump(Map<String, dynamic> m, String key) => m[key] = (m[key] as int) + 1;

Future<List<int>> _hash(File f) async =>
    (await sha256.bind(f.openRead()).first).bytes;

List<int> _entry(File backup, String name) =>
    ZipDecoder().decodeBytes(backup.readAsBytesSync()).find(name)!.content;

List<int> Function(List<int>) _flipByte(int at) =>
    (b) => List.of(b)..[at] ^= 0xFF;

List<int> Function(List<int>) _zeroRange(int start, int length) => (b) {
  final copy = List.of(b);
  for (var i = start; i < start + length && i < copy.length; i++) {
    copy[i] = 0x5A;
  }
  return copy;
};

/// Applies [edit] to a plain backup's database with SQLite.
List<int> Function(List<int>) _editDatabase(
  Directory dir,
  void Function(Database) edit,
) => (bytes) {
  final f = File(p.join(dir.path, 'edit-${bytes.hashCode}.db'))
    ..writeAsBytesSync(bytes);
  final raw = sqlite3.open(f.path);
  try {
    edit(raw);
  } finally {
    raw.close();
  }
  return f.readAsBytesSync();
};

/// Writes a copy of [src] to [dst], changing the manifest JSON, the
/// database bytes (with [rehash], the manifest's size and hash follow),
/// or dropping an entry.
File _rewrite(
  File src,
  File dst, {
  void Function(Map<String, dynamic>)? manifest,
  List<int>? rawManifest,
  List<int> Function(List<int>)? database,
  bool rehash = false,
  String? drop,
}) {
  final archive = ZipDecoder().decodeBytes(src.readAsBytesSync());
  var dbBytes = archive.find(BackupFormat.databaseEntry)!.content.toList();
  final json =
      jsonDecode(utf8.decode(archive.find(BackupFormat.manifestEntry)!.content))
          as Map<String, dynamic>;
  if (database != null) {
    dbBytes = database(dbBytes);
    if (rehash) {
      _section(json, 'database')
        ..['bytes'] = dbBytes.length
        ..['sha256'] = sha256.convert(dbBytes).toString();
    }
  }
  manifest?.call(json);
  final copy = Archive();
  if (drop != BackupFormat.manifestEntry) {
    copy.add(
      ArchiveFile.bytes(
        BackupFormat.manifestEntry,
        rawManifest ?? utf8.encode(jsonEncode(json)),
      ),
    );
  }
  if (drop != BackupFormat.databaseEntry) {
    copy.add(ArchiveFile.bytes(BackupFormat.databaseEntry, dbBytes));
  }
  dst.writeAsBytesSync(ZipEncoder().encodeBytes(copy));
  return dst;
}

/// A plain backup of a v1 database (built from the committed v1 schema and
/// the migration test's data), as an older Centsy would have written it.
Future<File> _v1Backup(Directory dir) async {
  final verifier = SchemaVerifier(GeneratedHelper());
  final v1Sql = (await verifier.schemaAt(1)).rawDatabase
      .select(
        'SELECT sql FROM sqlite_master WHERE sql IS NOT NULL AND name NOT '
        "LIKE 'sqlite_%' ORDER BY CASE type WHEN 'table' THEN 0 ELSE 1 END",
      )
      .map((r) => r['sql'] as String);
  final file = File(p.join(dir.path, 'v1.db'));
  final raw = sqlite3.open(file.path);
  v1Sql.forEach(raw.execute);
  seedV1(raw);
  raw.userVersion = 1;
  final counts = {
    for (final t in v1Tables)
      t: raw.select('SELECT count(*) AS n FROM "$t"').single['n'] as int,
  };
  raw.close();
  final bytes = file.readAsBytesSync();
  final manifest = BackupManifest(
    appVersion: '0.0.1',
    schemaVersion: 1,
    createdAt: DateTime.utc(2026, 11, 21),
    counts: counts,
    databaseBytes: bytes.length,
    databaseSha256: sha256.convert(bytes).toString(),
  );
  final zip = Archive()
    ..add(
      ArchiveFile.bytes(
        BackupFormat.manifestEntry,
        utf8.encode(manifest.toJsonString()),
      ),
    )
    ..add(ArchiveFile.bytes(BackupFormat.databaseEntry, bytes));
  return File(p.join(dir.path, 'v1.centsy'))
    ..writeAsBytesSync(ZipEncoder().encodeBytes(zip));
}
