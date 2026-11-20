import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'database_exceptions.dart';

/// How many pre-migration backups to keep per database.
const preMigrationBackupsToKeep = 3;

/// Runs on the raw connection after keying and before Drift migrates.
///
/// * File newer than the app ([DatabaseNewerThanAppException]): refuse.
///   Never downgrade or touch it.
/// * File older than the app: verify integrity, then write an encrypted
///   snapshot with `VACUUM INTO` next to the DB, under `backups/`, before any
///   migration runs. A failed integrity check refuses to migrate.
/// * New file (`user_version` 0) or same version: nothing to do.
///
/// Returns the backup file if one was written.
File? guardSchemaVersion(
  Database db, {
  required String databasePath,
  required int appSchemaVersion,
  DateTime Function() now = DateTime.now,
}) {
  final fileVersion = db.userVersion;
  if (fileVersion > appSchemaVersion) {
    throw DatabaseNewerThanAppException(fileVersion, appSchemaVersion);
  }
  if (fileVersion == 0 || fileVersion == appSchemaVersion) return null;

  final integrity = db.select('PRAGMA integrity_check');
  final ok = integrity.length == 1 && integrity.single.values.first == 'ok';
  if (!ok) throw const DatabaseCorruptException();

  final dir = Directory(p.join(p.dirname(databasePath), 'backups'))
    ..createSync(recursive: true);
  final stamp = now().toUtc().toIso8601String().replaceAll(RegExp('[:.]'), '-');
  final base = p.basenameWithoutExtension(databasePath);
  final backup = File(
    p.join(
      dir.path,
      '$base.pre-v$appSchemaVersion-from-v$fileVersion.$stamp.db',
    ),
  );
  // VACUUM INTO writes a consistent snapshot; sqlite3mc encrypts it with the
  // main database's cipher and key (verified by tests).
  db.execute('VACUUM INTO ?', [backup.path]);
  _prune(dir, base);
  return backup;
}

void _prune(Directory dir, String base) {
  final backups =
      dir
          .listSync()
          .whereType<File>()
          .where((f) => p.basename(f.path).startsWith('$base.pre-v'))
          .toList()
        ..sort((a, b) => b.path.compareTo(a.path)); // ISO stamp sorts by time
  for (final old in backups.skip(preMigrationBackupsToKeep)) {
    old.deleteSync();
  }
}
