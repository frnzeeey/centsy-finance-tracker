import 'dart:convert';
import 'dart:io';

import 'package:centsy_finance_tracker/core/database/database_exceptions.dart';
import 'package:centsy_finance_tracker/core/database/database_key_store.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../../support/fake_key_store.dart';
import '../../support/spike_database.dart';

const plaintextMarker = 'CENTSY-PLAINTEXT-MARKER-7f3a';

void main() {
  late Directory dir;
  late File file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('centsy_db_test_');
    file = File(p.join(dir.path, 'centsy.db'));
  });

  tearDown(() {
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may briefly hold WAL handles; temp dir cleanup is best-effort.
    }
  });

  final keyA = generateDatabaseKey();
  final keyB = generateDatabaseKey();

  group('bundled SQLite build', () {
    test('is SQLite3MultipleCiphers with a cipher available', () {
      final db = sqlite3.openInMemory();
      addTearDown(db.close);
      final cipher = db.select('PRAGMA cipher');
      expect(cipher, isNotEmpty, reason: 'sqlite3mc hook not active');
      final version = db.select('SELECT sqlite3mc_version() AS v').first['v'];
      expect(version, isA<String>());
      // Recorded in the spike report.
      // ignore: avoid_print
      print(
        'sqlite3mc: $version, default cipher: ${cipher.first.values.first}, '
        'sqlite ${sqlite3.version.libVersion}',
      );
    });
  });

  group('configureEncryptedConnection', () {
    Database openRaw(String key) {
      final db = sqlite3.open(file.path);
      configureEncryptedConnection(db, key);
      return db;
    }

    test('data is not readable from the file bytes (main DB and WAL)', () {
      final db = openRaw(keyA);
      db.execute('CREATE TABLE t (v TEXT)');
      db.execute('INSERT INTO t VALUES (?)', [plaintextMarker]);

      // Before checkpoint the marker would be in the -wal file.
      final wal = File('${file.path}-wal');
      if (wal.existsSync()) {
        expect(
          latin1.decode(wal.readAsBytesSync()).contains(plaintextMarker),
          isFalse,
          reason: 'WAL leaks plaintext',
        );
      }
      db.execute('PRAGMA wal_checkpoint(TRUNCATE)');
      db.close();

      final bytes = file.readAsBytesSync();
      expect(bytes.length, greaterThan(0));
      expect(
        latin1.decode(bytes.sublist(0, 16)),
        isNot('SQLite format 3\u0000'),
        reason: 'header is plaintext SQLite',
      );
      expect(latin1.decode(bytes).contains(plaintextMarker), isFalse);
    });

    test('reopening with the right key reads data back', () {
      openRaw(keyA)
        ..execute('CREATE TABLE t (v TEXT)')
        ..execute('INSERT INTO t VALUES (?)', ['hello'])
        ..close();
      final db = openRaw(keyA);
      addTearDown(db.close);
      expect(db.select('SELECT v FROM t').single['v'], 'hello');
    });

    test('wrong key is rejected and the file is untouched', () {
      openRaw(keyA)
        ..execute('CREATE TABLE t (v TEXT)')
        ..close();
      final before = file.readAsBytesSync();
      expect(() => openRaw(keyB), throwsA(isA<DatabaseKeyMismatchException>()));
      expect(file.readAsBytesSync(), before);
    });

    test('opening without any key cannot read the data', () {
      openRaw(keyA)
        ..execute('CREATE TABLE t (v TEXT)')
        ..close();
      final db = sqlite3.open(file.path);
      addTearDown(db.close);
      expect(
        () => db.select('SELECT * FROM sqlite_master'),
        throwsA(isA<SqliteException>()),
      );
    });

    test('malformed key is rejected without touching SQL', () {
      final db = sqlite3.open(file.path);
      addTearDown(db.close);
      for (final bad in [
        '',
        'abc',
        "'; DROP TABLE x; --",
        keyA.toUpperCase(),
      ]) {
        expect(
          () => configureEncryptedConnection(db, bad),
          throwsA(isA<DatabaseKeyMismatchException>()),
          reason: bad,
        );
      }
    });

    test('foreign keys enforced and WAL enabled', () {
      final db = openRaw(keyA);
      addTearDown(db.close);
      expect(db.select('PRAGMA foreign_keys').single.values.first, 1);
      expect(db.select('PRAGMA journal_mode').single.values.first, 'wal');
      db.execute('CREATE TABLE a (id TEXT PRIMARY KEY)');
      db.execute('CREATE TABLE b (id TEXT, a_id TEXT REFERENCES a(id))');
      expect(
        () => db.execute("INSERT INTO b VALUES ('1', 'missing')"),
        throwsA(isA<SqliteException>()),
      );
    });
  });

  group('resolveDatabaseKey (no-data-loss rules)', () {
    test('first run generates, persists and returns a valid key', () async {
      final store = FakeKeyStore();
      final key = await resolveDatabaseKey(file, store);
      expect(isValidDatabaseKey(key), isTrue);
      expect(store.key, key);
      expect(store.writes, 1);
    });

    test('existing key is reused without writing', () async {
      final store = FakeKeyStore(key: keyA);
      expect(await resolveDatabaseKey(file, store), keyA);
      expect(store.writes, 0);
    });

    test(
      'file exists but key missing -> refuses and leaves file intact',
      () async {
        file.writeAsBytesSync([1, 2, 3, 4]);
        final store = FakeKeyStore();
        await expectLater(
          resolveDatabaseKey(file, store),
          throwsA(isA<DatabaseKeyMissingException>()),
        );
        expect(file.readAsBytesSync(), [1, 2, 3, 4]);
        expect(store.writes, 0, reason: 'must not overwrite with a new key');
      },
    );

    test(
      'keystore that drops writes -> refuses before creating a DB',
      () async {
        final store = FakeKeyStore(persist: false);
        await expectLater(
          resolveDatabaseKey(file, store),
          throwsA(isA<DatabaseKeyPersistenceException>()),
        );
        expect(file.existsSync(), isFalse);
      },
    );

    test('generated keys are 256-bit hex and distinct', () {
      final keys = {for (var i = 0; i < 200; i++) generateDatabaseKey()};
      expect(keys.length, 200);
      expect(keys.every(isValidDatabaseKey), isTrue);
    });
  });

  group('drift on the encrypted connection', () {
    Future<SpikeDatabase> open(FakeKeyStore store) async => SpikeDatabase(
      await openEncryptedDatabase(file, store, background: false),
    );

    test('write, close, reopen, read; transactions roll back', () async {
      final store = FakeKeyStore();
      var db = await open(store);
      await db
          .into(db.spikeAccounts)
          .insert(SpikeAccountsCompanion.insert(id: 'a1', name: 'Cash'));
      await db.batch((b) {
        b.insertAll(db.spikeEntries, [
          SpikeEntriesCompanion.insert(
            id: 'e1',
            accountId: 'a1',
            amountMinor: 15075,
          ),
          SpikeEntriesCompanion.insert(
            id: 'e2',
            accountId: 'a1',
            amountMinor: -5000,
          ),
        ]);
      });

      // A failing write inside a transaction must leave no partial rows.
      await expectLater(
        db.transaction(() async {
          await db
              .into(db.spikeEntries)
              .insert(
                SpikeEntriesCompanion.insert(
                  id: 'e3',
                  accountId: 'a1',
                  amountMinor: 1,
                ),
              );
          // FK violation aborts the whole transaction.
          await db
              .into(db.spikeEntries)
              .insert(
                SpikeEntriesCompanion.insert(
                  id: 'e4',
                  accountId: 'nope',
                  amountMinor: 1,
                ),
              );
        }),
        throwsA(anything),
      );
      expect(await db.balance('a1'), 10075);
      await db.close();

      db = await open(store);
      addTearDown(db.close);
      expect(await db.balance('a1'), 10075);
      expect(await db.select(db.spikeEntries).get(), hasLength(2));
    });

    test('wrong key fails at open with DatabaseKeyMismatchException', () async {
      final db1 = await open(FakeKeyStore(key: keyA));
      await db1
          .into(db1.spikeAccounts)
          .insert(SpikeAccountsCompanion.insert(id: 'a1', name: 'Cash'));
      await db1.close();
      final before = file.readAsBytesSync();

      await expectLater(
        open(FakeKeyStore(key: keyB)),
        throwsA(isA<DatabaseKeyMismatchException>()),
      );
      expect(file.readAsBytesSync(), before);
    });

    test('integers keep full 64-bit precision', () async {
      final db = await open(FakeKeyStore());
      addTearDown(db.close);
      await db
          .into(db.spikeAccounts)
          .insert(SpikeAccountsCompanion.insert(id: 'a1', name: 'Big'));
      const big = 9223372036854775807;
      await db
          .into(db.spikeEntries)
          .insert(
            SpikeEntriesCompanion.insert(
              id: 'e1',
              accountId: 'a1',
              amountMinor: big,
            ),
          );
      final row = await db.select(db.spikeEntries).getSingle();
      expect(row.amountMinor, big);
    });
  });
}
