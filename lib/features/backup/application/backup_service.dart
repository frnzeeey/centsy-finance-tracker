import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:centsy_engine/centsy_engine.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;

import '../../../app/app_info.dart' as app_info;
import '../../../core/database/centsy_database.dart';
import '../../../core/database/database_exceptions.dart';
import '../../../core/database/database_key_store.dart';
import '../../../core/database/encrypted_database.dart';
import '../../../core/database/schema_fingerprint.dart';
import '../../ledger/application/ledger_integrity_service.dart';
import '../data/backup_database_ops.dart';
import '../data/backup_exceptions.dart';
import '../data/backup_format.dart';

/// A backup that was written and read back.
typedef BackupResult = ({File file, BackupManifest manifest});

/// Local backup and restore (SECURITY_REQUIREMENTS §4, ADR-033).
///
/// * [create] writes a `.centsy` file from the open database.
/// * [stage] checks a backup completely and prepares its database next to
///   the current one without touching it; [commit] marks it ready.
/// * [applyPendingRestore], called before the database is opened, swaps
///   the ready copy in and keeps the replaced file under `backups/`.
///
/// So the current database is only replaced by a copy that has passed
/// every check, and a crash at any step leaves either the old database or
/// the complete new one. Nothing is ever deleted: the replaced file is
/// kept (the newest [replacedToKeep]).
class BackupService {
  BackupService({
    required this.databaseFile,
    required this.keyStore,
    this.clock = const SystemClock(),
    this.appVersion = app_info.appVersion,
    this.kdfIterations = BackupEncryption.defaultKdfIterations,
  });

  /// The app's database file (`centsy.db`); its folder holds the working
  /// folders below.
  final File databaseFile;
  final DatabaseKeyStore keyStore;
  final Clock clock;
  final String appVersion;

  /// For new encrypted backups. Tests lower it to stay fast.
  final int kdfIterations;

  /// Shortest passphrase accepted for a new backup.
  static const minPassphraseLength = 8;

  /// Replaced databases kept under `backups/` after restores.
  static const replacedToKeep = 3;

  Directory get _dir => databaseFile.parent;
  Directory get _workDir => Directory(p.join(_dir.path, 'backup-work'));
  Directory get _restoreDir => Directory(p.join(_dir.path, 'restore'));

  /// The validated database waiting to replace [databaseFile].
  static File pendingRestoreFile(File databaseFile) => File(
    p.join(
      databaseFile.parent.path,
      '${p.basenameWithoutExtension(databaseFile.path)}.restore-ready.db',
    ),
  );

  // ---------------------------------------------------------------- create

  /// Writes a backup of [db] to [destination] (replacing it).
  ///
  /// Runs the full data check first and throws
  /// [BackupLedgerIssuesException] if it finds problems, unless
  /// [allowLedgerIssues]. With a [passphrase] (at least
  /// [minPassphraseLength] characters) the database inside is encrypted;
  /// without one it is plain SQLite (the user chose that explicitly).
  /// The written file is read back and checked before this returns.
  Future<BackupResult> create(
    CentsyDatabase db,
    File destination, {
    String? passphrase,
    bool allowLedgerIssues = false,
  }) async {
    if (passphrase != null && passphrase.length < minPassphraseLength) {
      throw ArgumentError.value('(hidden)', 'passphrase', 'too short');
    }
    final report = await LedgerIntegrityService(db).check();
    if (!report.isHealthy && !allowLedgerIssues) {
      throw BackupLedgerIssuesException(report);
    }
    final key = await keyStore.readKey();
    if (key == null) throw DatabaseKeyMissingException(databaseFile.path);

    final work = _fresh(_workDir);
    try {
      final snapshot = File(p.join(work.path, BackupFormat.databaseEntry));
      await db.customStatement('VACUUM INTO ?', [snapshot.path]);
      final tables = [for (final t in db.allTables) t.actualTableName];
      final iterations = kdfIterations;
      final sealed = await Isolate.run(
        () => sealSnapshot(
          snapshot.path,
          deviceKey: key,
          tables: tables,
          passphrase: passphrase,
          kdfIterations: iterations,
        ),
      );
      final manifest = BackupManifest(
        appVersion: appVersion,
        schemaVersion: sealed.schemaVersion,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          clock.nowMillis(),
          isUtc: true,
        ),
        counts: sealed.counts,
        databaseBytes: snapshot.lengthSync(),
        databaseSha256: await _sha256(snapshot),
        encryption: passphrase == null
            ? null
            : BackupEncryption(kdfIterations: iterations),
      );

      // Written beside the destination, then renamed: a half-written file
      // never has the backup's name.
      final partial = File('${destination.path}.partial');
      final zip = ZipFileEncoder()..create(partial.path);
      try {
        zip.addArchiveFile(
          ArchiveFile.string(
            BackupFormat.manifestEntry,
            manifest.toJsonString(),
          ),
        );
        // An encrypted database does not compress.
        await zip.addFile(
          snapshot,
          BackupFormat.databaseEntry,
          passphrase == null ? 6 : ZipFileEncoder.store,
        );
      } finally {
        await zip.close();
      }
      if (destination.existsSync()) destination.deleteSync();
      await partial.rename(destination.path);

      final checked = await verify(destination, passphrase: passphrase);
      return (file: destination, manifest: checked);
    } finally {
      _remove(work);
    }
  }

  // ----------------------------------------------------------------- read

  /// Reads and validates [backup]'s manifest without extracting anything:
  /// enough to show what it holds and whether it needs a passphrase.
  Future<BackupManifest> readManifest(File backup) async {
    final (manifest, _) = _open(backup, (_, _) => null);
    return manifest;
  }

  /// Fully checks [backup]: manifest, size and hash of its database, and
  /// that [passphrase] opens it and SQLite finds it intact.
  Future<BackupManifest> verify(File backup, {String? passphrase}) async {
    final work = _fresh(Directory(p.join(_workDir.path, 'verify')));
    try {
      final (manifest, file) = await _extract(backup, work, passphrase);
      await Isolate.run(() {
        final db = openBackupDatabase(
          file.path,
          encryption: manifest.encryption,
          passphrase: passphrase,
        );
        try {
          if (!passesCheck(db, 'PRAGMA integrity_check')) {
            throw const BackupDamagedException('integrity check failed');
          }
        } finally {
          db.close();
        }
      });
      return manifest;
    } finally {
      _remove(work);
    }
  }

  // -------------------------------------------------------------- restore

  /// Checks [backup] completely and prepares its database to replace the
  /// current one, which is not touched. Steps: manifest → size and hash →
  /// passphrase → SQLite integrity, version and row counts → re-encrypted
  /// with the device key → opened by the app (older backups migrate
  /// forward here) → structure equal to this app's → data check.
  ///
  /// Throws a [BackupException] on any failure. A passed backup is
  /// returned with its data check report (problems are reported, not
  /// refused: it may be the user's only copy); [commit] or [discard] it.
  Future<StagedRestore> stage(File backup, {String? passphrase}) async {
    final dir = _fresh(_restoreDir);
    try {
      final (manifest, file) = await _extract(backup, dir, passphrase);
      final existing = await keyStore.readKey();
      final key = existing ?? generateDatabaseKey();
      const appSchema = CentsyDatabase.latestSchemaVersion;
      await Isolate.run(
        () => prepareStagedDatabase(
          file.path,
          manifest: manifest,
          passphrase: passphrase,
          targetKey: key,
          appSchemaVersion: appSchema,
        ),
      );

      final CentsyDatabase db;
      try {
        db = await CentsyDatabase.open(file, _FixedKeyStore(key));
      } on DatabaseOpenException catch (e) {
        throw BackupDamagedException('could not be opened: ${e.message}');
      }
      final IntegrityReport report;
      try {
        if (!await _sameStructure(db)) {
          throw const BackupDamagedException('structure is not Centsy\'s');
        }
        report = await LedgerIntegrityService(db).check();
      } finally {
        await db.close();
      }
      // Pre-migration copies of the staged file are not needed.
      _remove(Directory(p.join(dir.path, 'backups')));
      return StagedRestore._(
        file,
        manifest,
        report,
        existing == null ? key : null,
      );
    } catch (_) {
      _remove(dir);
      rethrow;
    }
  }

  /// Marks [staged] ready: [applyPendingRestore] swaps it in the next time
  /// the database is opened. Close the database first, then reopen it.
  ///
  /// When the device had no key (data locked after a system reset), the
  /// key the copy was encrypted with is saved first and read back.
  Future<void> commit(StagedRestore staged) async {
    final key = staged._newKey;
    if (key != null) {
      if (await keyStore.readKey() != null) {
        throw StateError('a key was saved since the backup was checked');
      }
      await keyStore.writeKey(key);
      if (await keyStore.readKey() != key) {
        throw const DatabaseKeyPersistenceException();
      }
    }
    await staged.file.rename(pendingRestoreFile(databaseFile).path);
    _remove(_restoreDir);
  }

  /// Drops a staged restore the user did not confirm.
  void discard(StagedRestore staged) => _remove(_restoreDir);

  /// Swaps a ready restored database in before [databaseFile] is opened.
  /// The current file and its `-wal`/`-shm`/`-journal` companions move
  /// together to `backups/<name>.replaced.<time>.db` (nothing is deleted;
  /// the newest [replacedToKeep] are kept). Returns whether it swapped.
  static bool applyPendingRestore(
    File databaseFile, {
    Clock clock = const SystemClock(),
  }) {
    final ready = pendingRestoreFile(databaseFile);
    if (!ready.existsSync()) return false;
    final base = p.basenameWithoutExtension(databaseFile.path);
    final backups = Directory(p.join(databaseFile.parent.path, 'backups'))
      ..createSync(recursive: true);
    final stamp = DateTime.fromMillisecondsSinceEpoch(
      clock.nowMillis(),
      isUtc: true,
    ).toIso8601String().replaceAll(RegExp('[:.]'), '-');
    for (final suffix in const ['', '-wal', '-shm', '-journal']) {
      final f = File('${databaseFile.path}$suffix');
      if (f.existsSync()) {
        f.renameSync(p.join(backups.path, '$base.replaced.$stamp.db$suffix'));
      }
    }
    ready.renameSync(databaseFile.path);
    _pruneReplaced(backups, base);
    return true;
  }

  static void _pruneReplaced(Directory backups, String base) {
    final prefix = '$base.replaced.';
    final stamps = {
      for (final f in backups.listSync().whereType<File>())
        if (p.basename(f.path).startsWith(prefix))
          p.basename(f.path).substring(prefix.length).split('.db').first,
    }.toList()..sort((a, b) => b.compareTo(a)); // ISO stamps sort by time
    for (final old in stamps.skip(replacedToKeep)) {
      for (final suffix in const ['', '-wal', '-shm', '-journal']) {
        final f = File(p.join(backups.path, '$prefix$old.db$suffix'));
        if (f.existsSync()) f.deleteSync();
      }
    }
  }

  // -------------------------------------------------------------- helpers

  /// Opens the ZIP, validates the manifest and hands both to [use].
  (BackupManifest, T) _open<T>(
    File backup,
    T Function(Archive, BackupManifest) use,
  ) {
    if (!backup.existsSync()) {
      throw const BackupNotRecognizedException('file not found');
    }
    if (backup.lengthSync() > BackupFormat.maxBackupBytes) {
      throw const BackupTooLargeException();
    }
    final input = InputFileStream(backup.path);
    try {
      final Archive archive;
      try {
        archive = ZipDecoder().decodeStream(input, verify: true);
      } on Exception {
        throw const BackupNotRecognizedException('not a ZIP file');
      }
      final entry = archive.find(BackupFormat.manifestEntry);
      if (entry == null || !entry.isFile) {
        throw const BackupNotRecognizedException('no manifest');
      }
      if (entry.size > BackupFormat.maxManifestBytes) {
        throw const BackupTooLargeException();
      }
      final String text;
      try {
        text = utf8.decode(entry.content);
      } on Exception {
        throw const BackupNotRecognizedException('manifest unreadable');
      }
      final manifest = BackupManifest.parse(
        text,
        appSchemaVersion: CentsyDatabase.latestSchemaVersion,
      );
      return (manifest, use(archive, manifest));
    } finally {
      input.closeSync();
    }
  }

  /// Extracts the database of [backup] into [dir] and checks its size and
  /// hash. Fails early when a passphrase is needed and missing.
  Future<(BackupManifest, File)> _extract(
    File backup,
    Directory dir,
    String? passphrase,
  ) async {
    final file = File(p.join(dir.path, BackupFormat.databaseEntry));
    final (manifest, _) = _open(backup, (archive, manifest) {
      final entry = archive.find(BackupFormat.databaseEntry);
      if (entry == null || !entry.isFile) {
        throw const BackupNotRecognizedException('no database');
      }
      if (entry.size > BackupFormat.maxDatabaseBytes) {
        throw const BackupTooLargeException();
      }
      // Checked before extracting: a ZIP claiming another size is not
      // decompressed at all.
      if (entry.size != manifest.databaseBytes) {
        throw const BackupDamagedException('database size differs');
      }
      if (manifest.isEncrypted && (passphrase == null || passphrase.isEmpty)) {
        throw const BackupPassphraseRequiredException();
      }
      final out = OutputFileStream(file.path);
      try {
        entry.writeContent(out);
      } on Exception {
        throw const BackupDamagedException('database entry unreadable');
      } finally {
        out.closeSync();
      }
    });
    if (file.lengthSync() != manifest.databaseBytes ||
        await _sha256(file) != manifest.databaseSha256) {
      throw const BackupDamagedException('database does not match manifest');
    }
    return (manifest, file);
  }

  /// Whether [db] has exactly this app's tables, indexes, triggers and
  /// views (nothing extra: a crafted file cannot add its own triggers).
  static Future<bool> _sameStructure(CentsyDatabase db) async {
    final fresh = CentsyDatabase(
      DatabaseConnection(NativeDatabase.memory(setup: configureConnection)),
    );
    try {
      final want = await schemaFingerprint(fresh);
      final got = await schemaFingerprint(db);
      return want.length == got.length &&
          want.entries.every((e) => got[e.key] == e.value);
    } finally {
      await fresh.close();
    }
  }

  static Future<String> _sha256(File file) async =>
      (await sha256.bind(file.openRead()).first).toString();

  static Directory _fresh(Directory dir) {
    _remove(dir);
    return dir..createSync(recursive: true);
  }

  static void _remove(Directory dir) {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}

/// A backup that passed every check, prepared beside the current database.
final class StagedRestore {
  StagedRestore._(this.file, this.manifest, this.integrity, this._newKey);

  final File file;
  final BackupManifest manifest;

  /// The data check of the restored data (after any migration).
  final IntegrityReport integrity;

  /// Set when the device had no key: saved by [BackupService.commit].
  final String? _newKey;
}

class _FixedKeyStore implements DatabaseKeyStore {
  _FixedKeyStore(this._key);
  final String _key;
  @override
  Future<String?> readKey() async => _key;
  @override
  Future<void> writeKey(String hexKey) =>
      throw StateError('the staged key is fixed');
}
