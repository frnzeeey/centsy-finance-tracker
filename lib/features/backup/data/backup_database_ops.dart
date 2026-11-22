import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import '../../../core/database/encrypted_database.dart';
import 'backup_exceptions.dart';
import 'backup_format.dart';

/// Raw SQLite steps of backup and restore. Each takes and returns only
/// sendable values so it can run on a short-lived isolate, and closes every
/// connection it opens.

/// SQLite3MultipleCiphers' default PBKDF2 iterations for ChaCha20, which
/// the app's own database uses (it is opened without setting them).
const deviceKdfIterations = 64007;

/// What [sealSnapshot] found in the snapshot.
typedef SealedSnapshot = ({int schemaVersion, Map<String, int> counts});

/// Turns a `VACUUM INTO` snapshot at [path], encrypted with [deviceKey],
/// into the database of a backup: re-encrypted with [passphrase] (with
/// [kdfIterations]) or decrypted to plain SQLite when it is null. Checks it
/// first and reads it back afterwards (a backup that cannot be opened is
/// found now, not when it is needed: RISK_ASSESSMENT R-07).
SealedSnapshot sealSnapshot(
  String path, {
  required String deviceKey,
  required List<String> tables,
  String? passphrase,
  int kdfIterations = BackupEncryption.defaultKdfIterations,
}) {
  final SealedSnapshot sealed;
  final db = sqlite3.open(path);
  try {
    configureEncryptedConnection(db, deviceKey);
    // Snapshots are written in rollback-journal mode; re-keying needs it.
    db.execute('PRAGMA journal_mode = DELETE');
    if (!passesCheck(db, 'PRAGMA quick_check')) {
      throw const BackupDamagedException('snapshot failed its check');
    }
    sealed = (schemaVersion: db.userVersion, counts: _counts(db, tables));
    if (passphrase == null) {
      db.execute("PRAGMA rekey = ''");
    } else {
      db.execute('PRAGMA kdf_iter = $kdfIterations');
      db.execute("PRAGMA hexrekey = '${passphraseHex(passphrase)}'");
    }
  } finally {
    db.close();
  }

  final check = openBackupDatabase(
    path,
    encryption: passphrase == null
        ? null
        : BackupEncryption(kdfIterations: kdfIterations),
    passphrase: passphrase,
  );
  try {
    final again = _counts(check, tables);
    if (tables.any((t) => again[t] != sealed.counts[t])) {
      throw const BackupDamagedException('sealed copy differs');
    }
  } finally {
    check.close();
  }
  return sealed;
}

/// Opens a backup's database file. Throws
/// [BackupWrongPassphraseException] when [passphrase] does not open an
/// encrypted one, and [BackupDamagedException] when a plain one is not a
/// readable database.
Database openBackupDatabase(
  String path, {
  required BackupEncryption? encryption,
  required String? passphrase,
}) {
  final db = sqlite3.open(path);
  try {
    if (encryption != null) {
      db.execute('PRAGMA kdf_iter = ${encryption.kdfIterations}');
      db.execute("PRAGMA hexkey = '${passphraseHex(passphrase ?? '')}'");
    }
    // The key is only checked when a page is read.
    db.select('SELECT count(*) FROM sqlite_master');
    return db;
  } on SqliteException {
    db.close();
    if (encryption != null) throw const BackupWrongPassphraseException();
    throw const BackupDamagedException('not a readable database');
  }
}

/// Checks the database extracted from a backup at [path] and re-encrypts it
/// with [targetKey], the device key it will be opened with. Throws a
/// [BackupException] if its version, integrity or row counts disagree
/// with [manifest].
void prepareStagedDatabase(
  String path, {
  required BackupManifest manifest,
  required String? passphrase,
  required String targetKey,
  required int appSchemaVersion,
}) {
  final db = openBackupDatabase(
    path,
    encryption: manifest.encryption,
    passphrase: passphrase,
  );
  try {
    final version = db.userVersion;
    if (version > appSchemaVersion) {
      throw BackupNewerThanAppException(
        schemaVersion: version,
        formatVersion: manifest.formatVersion,
      );
    }
    if (version != manifest.schemaVersion) {
      throw const BackupDamagedException('schema version differs');
    }
    if (!passesCheck(db, 'PRAGMA integrity_check')) {
      throw const BackupDamagedException('integrity check failed');
    }
    final Map<String, int> counts;
    try {
      counts = _counts(db, manifest.counts.keys.toList());
    } on SqliteException {
      throw const BackupDamagedException('a listed table is missing');
    }
    for (final MapEntry(:key, :value) in manifest.counts.entries) {
      if (counts[key] != value) {
        throw const BackupDamagedException('row counts differ');
      }
    }
    try {
      db.execute('PRAGMA journal_mode = DELETE');
      // The device key is used with SQLite3MultipleCiphers' defaults.
      db.execute('PRAGMA kdf_iter = $deviceKdfIterations');
      db.execute("PRAGMA hexrekey = '$targetKey'");
    } on SqliteException {
      throw const BackupDamagedException('could not be re-encrypted');
    }
  } finally {
    db.close();
  }
}

/// [passphrase] as hex of its UTF-8 bytes, for `PRAGMA hexkey`/`hexrekey`
/// (the cipher still derives the key from it; hex only avoids quoting).
String passphraseHex(String passphrase) => [
  for (final b in utf8.encode(passphrase)) b.toRadixString(16).padLeft(2, '0'),
].join();

/// Whether SQLite's [pragma] check (`integrity_check`, `quick_check`)
/// reports `ok`. A file too damaged to check fails it.
bool passesCheck(Database db, String pragma) {
  try {
    final rows = db.select(pragma);
    return rows.length == 1 && rows.single.values.first == 'ok';
  } on SqliteException {
    return false;
  }
}

/// [tables] must be plain identifiers (BackupManifest checks names read
/// from a file).
Map<String, int> _counts(Database db, List<String> tables) => {
  for (final t in tables)
    t: db.select('SELECT count(*) AS n FROM "$t"').single['n'] as int,
};
