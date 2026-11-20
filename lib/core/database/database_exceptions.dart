/// Failures when opening the local encrypted database.
///
/// None of these are ever "fixed" automatically by deleting or recreating
/// the database file: the user's financial data must survive any error path.
sealed class DatabaseOpenException implements Exception {
  const DatabaseOpenException(this.message);
  final String message;
  @override
  String toString() => '$runtimeType: $message';
}

/// The bundled SQLite build has no encryption support. Opening is refused so
/// that data is never silently written in plaintext.
final class DatabaseEncryptionUnavailableException
    extends DatabaseOpenException {
  const DatabaseEncryptionUnavailableException()
    : super('SQLite build does not support encryption (expected sqlite3mc)');
}

/// A database file exists but its key is no longer in secure storage
/// (e.g. OS keystore reset). The file is left untouched so it can be
/// recovered from a backup or with support.
final class DatabaseKeyMissingException extends DatabaseOpenException {
  const DatabaseKeyMissingException(this.path)
    : super('Database exists but its encryption key is missing');
  final String path;
}

/// The stored key does not decrypt the database file.
final class DatabaseKeyMismatchException extends DatabaseOpenException {
  const DatabaseKeyMismatchException()
    : super('Encryption key does not match the database file');
}

/// A newly generated key could not be persisted and read back from secure
/// storage. Opening is refused to avoid creating a database nobody can
/// decrypt after the next restart.
final class DatabaseKeyPersistenceException extends DatabaseOpenException {
  const DatabaseKeyPersistenceException()
    : super('Encryption key could not be persisted to secure storage');
}

/// The file was written by a newer app version. Opening is refused so an
/// older app never misreads or "downgrades" newer data.
final class DatabaseNewerThanAppException extends DatabaseOpenException {
  const DatabaseNewerThanAppException(this.fileVersion, this.appVersion)
    : super('Database schema is newer than this app; please update Centsy');
  final int fileVersion;
  final int appVersion;
}

/// `PRAGMA integrity_check` failed. Migration is refused.
final class DatabaseCorruptException extends DatabaseOpenException {
  const DatabaseCorruptException()
    : super('Database failed its integrity check');
}
