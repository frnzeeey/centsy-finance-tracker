import 'dart:io';
import 'dart:isolate';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart';

import 'database_exceptions.dart';
import 'database_key_store.dart';
import 'schema_guard.dart';

/// Configures a freshly opened raw connection: applies the encryption key,
/// verifies it, and sets the pragmas every Centsy connection requires.
///
/// Runs on the database isolate, so it must only capture sendable values.
/// Throws a [DatabaseOpenException] subtype on failure.
void configureEncryptedConnection(Database db, String hexKey) {
  if (!isValidDatabaseKey(hexKey)) {
    // Never echo the key itself.
    throw const DatabaseKeyMismatchException();
  }

  // Plain SQLite ignores unknown pragmas and returns no rows, so an empty
  // result means encryption is unavailable. Refuse rather than write
  // plaintext.
  final cipher = db.select('PRAGMA cipher');
  if (cipher.isEmpty) throw const DatabaseEncryptionUnavailableException();

  db.execute("PRAGMA hexkey = '$hexKey'");

  // The key is only checked when a page is read. Touch the schema to fail
  // fast on a wrong key.
  try {
    db.select('SELECT count(*) FROM sqlite_master');
  } on SqliteException {
    throw const DatabaseKeyMismatchException();
  }

  configureConnection(db);
}

/// Pragmas every Centsy connection requires, encrypted or not (tests use
/// in-memory databases with only this).
void configureConnection(Database db) {
  db.execute('PRAGMA foreign_keys = ON');
  db.execute('PRAGMA journal_mode = WAL');
  db.execute('PRAGMA synchronous = NORMAL');
  // 8 MB page cache (default 2 MB): keeps the balance indexes decrypted in
  // memory between dashboard loads (M2.4 benchmark). Grows only as used.
  db.execute('PRAGMA cache_size = -8192');
}

/// Resolves the key for [file] following Centsy's no-data-loss rules:
///
/// * key present: use it (a mismatch surfaces when the DB is opened);
/// * key absent, file absent: first run, so generate, persist, and verify
///   the key reads back before any database is created;
/// * key absent, file present: throw [DatabaseKeyMissingException] and
///   leave the file untouched.
Future<String> resolveDatabaseKey(File file, DatabaseKeyStore keyStore) async {
  final existing = await keyStore.readKey();
  if (existing != null) return existing;

  if (file.existsSync()) throw DatabaseKeyMissingException(file.path);

  final key = generateDatabaseKey();
  await keyStore.writeKey(key);
  final readBack = await keyStore.readKey();
  if (readBack != key) throw const DatabaseKeyPersistenceException();
  return key;
}

/// Opens the encrypted database at [file] (on a background isolate unless
/// [background] is false).
///
/// Before Drift touches the file, a preflight on a short-lived isolate
/// verifies the key and, when [appSchemaVersion] is given, runs
/// [guardSchemaVersion] (refuse newer files; back up older ones before they
/// migrate). Preflight failures throw their typed [DatabaseOpenException]
/// directly from this function.
Future<QueryExecutor> openEncryptedDatabase(
  File file,
  DatabaseKeyStore keyStore, {
  int? appSchemaVersion,
  bool background = true,
}) async {
  final key = await resolveDatabaseKey(file, keyStore);
  final path = file.path;

  if (file.existsSync()) {
    await Isolate.run(() {
      final db = sqlite3.open(path);
      try {
        configureEncryptedConnection(db, key);
        if (appSchemaVersion != null) {
          guardSchemaVersion(
            db,
            databasePath: path,
            appSchemaVersion: appSchemaVersion,
          );
        }
      } finally {
        db.close();
      }
    });
  }

  // Still configured per connection (pragmas, and a second line of defence
  // against a missing cipher or wrong key).
  void setup(Database db) => configureEncryptedConnection(db, key);
  return background
      ? NativeDatabase.createInBackground(file, setup: setup)
      : NativeDatabase(file, setup: setup);
}
