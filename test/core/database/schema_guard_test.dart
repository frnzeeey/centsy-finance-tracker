import 'dart:convert';
import 'dart:io';

import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/database_exceptions.dart';
import 'package:centsy_finance_tracker/core/database/database_key_store.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:centsy_finance_tracker/core/database/schema_guard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../../support/fake_key_store.dart';

void main() {
  late Directory dir;
  late File file;
  final key = generateDatabaseKey();

  setUp(() {
    dir = Directory.systemTemp.createTempSync('centsy_guard_test_');
    file = File(p.join(dir.path, 'centsy.db'));
  });
  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Best-effort on Windows.
    }
  });

  /// Creates an encrypted file at [userVersion] with one marker row.
  void seed(int userVersion) {
    final db = sqlite3.open(file.path);
    configureEncryptedConnection(db, key);
    db
      ..execute('CREATE TABLE marker (v TEXT)')
      ..execute("INSERT INTO marker VALUES ('CENTSY-GUARD-MARKER')")
      ..userVersion = userVersion
      ..execute('PRAGMA wal_checkpoint(TRUNCATE)')
      ..close();
  }

  File? guard(int appVersion, {DateTime? at}) {
    final db = sqlite3.open(file.path);
    try {
      configureEncryptedConnection(db, key);
      return guardSchemaVersion(
        db,
        databasePath: file.path,
        appSchemaVersion: appVersion,
        now: () => at ?? DateTime.utc(2026, 11, 21),
      );
    } finally {
      db.close();
    }
  }

  test('new file and same version: no backup', () {
    seed(0);
    expect(guard(1), isNull);
    file.deleteSync();
    seed(2);
    expect(guard(2), isNull);
    expect(Directory(p.join(dir.path, 'backups')).existsSync(), isFalse);
  });

  test('newer file than app: refused, file untouched', () {
    seed(3);
    final before = file.readAsBytesSync();
    expect(() => guard(2), throwsA(isA<DatabaseNewerThanAppException>()));
    expect(file.readAsBytesSync(), before);
  });

  test('older file: encrypted, readable, complete backup before migrating', () {
    seed(1);
    final backup = guard(2)!;
    expect(backup.existsSync(), isTrue);
    expect(p.basename(backup.path), startsWith('centsy.pre-v2-from-v1.'));

    final bytes = backup.readAsBytesSync();
    expect(
      latin1.decode(bytes.sublist(0, 16)),
      isNot('SQLite format 3\u0000'),
      reason: 'backup must not be plaintext',
    );
    expect(latin1.decode(bytes).contains('CENTSY-GUARD-MARKER'), isFalse);

    final copy = sqlite3.open(backup.path);
    addTearDown(copy.close);
    configureEncryptedConnection(copy, key);
    expect(
      copy.select('SELECT v FROM marker').single['v'],
      'CENTSY-GUARD-MARKER',
    );
    expect(copy.userVersion, 1);

    // Wrong key cannot read the backup.
    final wrong = sqlite3.open(backup.path);
    addTearDown(wrong.close);
    expect(
      () => configureEncryptedConnection(wrong, generateDatabaseKey()),
      throwsA(isA<DatabaseKeyMismatchException>()),
    );
  });

  test('keeps only the newest $preMigrationBackupsToKeep backups', () {
    for (var day = 1; day <= 5; day++) {
      file.existsSync() ? file.deleteSync() : null;
      seed(1);
      guard(2, at: DateTime.utc(2026, 11, day));
    }
    final names = Directory(
      p.join(dir.path, 'backups'),
    ).listSync().map((f) => p.basename(f.path)).toList()..sort();
    expect(names, hasLength(preMigrationBackupsToKeep));
    expect(names.first, contains('2026-11-03'));
    expect(names.last, contains('2026-11-05'));
  });

  group('CentsyDatabase.open (encrypted file, end to end)', () {
    test('wrong key fails at open with the typed exception', () async {
      final db = await CentsyDatabase.open(file, FakeKeyStore(key: key));
      await db.close();
      await expectLater(
        CentsyDatabase.open(file, FakeKeyStore(key: generateDatabaseKey())),
        throwsA(isA<DatabaseKeyMismatchException>()),
      );
    });

    test('create, close, reopen without making a backup', () async {
      final store = FakeKeyStore();
      var db = await CentsyDatabase.open(file, store);
      await db.customStatement(
        'INSERT INTO profiles (id, created_at, updated_at, base_currency) '
        "VALUES ('00000000-0000-7000-8000-000000000001', 1, 1, 'PHP')",
      );
      await db.close();

      db = await CentsyDatabase.open(file, store);
      addTearDown(db.close);
      expect(await db.select(db.profileTable).get(), hasLength(1));
      expect(Directory(p.join(dir.path, 'backups')).existsSync(), isFalse);
      final v = await db.customSelect('PRAGMA user_version').getSingle();
      expect(v.data.values.first, CentsyDatabase.latestSchemaVersion);
    });

    test('a database from a newer app version is refused', () async {
      final store = FakeKeyStore(key: key);
      seed(CentsyDatabase.latestSchemaVersion + 1);
      final before = file.readAsBytesSync();
      await expectLater(
        CentsyDatabase.open(file, store),
        throwsA(isA<DatabaseNewerThanAppException>()),
      );
      expect(file.readAsBytesSync(), before);
    });
  });
}
