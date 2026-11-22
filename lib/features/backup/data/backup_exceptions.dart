import '../../ledger/application/ledger_integrity_service.dart';

/// Why a backup could not be made or restored. Every failure leaves the
/// current database untouched (SECURITY_REQUIREMENTS §4). Messages are for
/// logs; screens word each case themselves and never show file contents.
sealed class BackupException implements Exception {
  const BackupException(this.message);
  final String message;
  @override
  String toString() => '$runtimeType: $message';
}

/// Not a Centsy backup: not a ZIP, no manifest or database, or a manifest
/// that does not follow the format.
final class BackupNotRecognizedException extends BackupException {
  const BackupNotRecognizedException(super.message);
}

/// Larger than the limits in BackupFormat.
final class BackupTooLargeException extends BackupException {
  const BackupTooLargeException() : super('backup exceeds the size limits');
}

/// The file is a Centsy backup but its contents are damaged: the hash, the
/// size, the row counts or SQLite's integrity check disagree, or its
/// structure is not Centsy's.
final class BackupDamagedException extends BackupException {
  const BackupDamagedException(super.message);
}

/// Made by a newer Centsy (a newer backup format or database schema).
/// Restoring is refused so newer data is never misread.
final class BackupNewerThanAppException extends BackupException {
  const BackupNewerThanAppException({
    required this.schemaVersion,
    required this.formatVersion,
  }) : super('backup is newer than this app');
  final int schemaVersion;
  final int formatVersion;
}

/// The backup is protected with a passphrase and none was given.
final class BackupPassphraseRequiredException extends BackupException {
  const BackupPassphraseRequiredException()
    : super('backup needs its passphrase');
}

/// The passphrase does not open the backup.
final class BackupWrongPassphraseException extends BackupException {
  const BackupWrongPassphraseException() : super('wrong passphrase');
}

/// The data check found problems before a backup. Thrown unless the caller
/// chose to back up anyway; the report says what was found (ids only).
final class BackupLedgerIssuesException extends BackupException {
  const BackupLedgerIssuesException(this.report)
    : super('the data check found problems');
  final IntegrityReport report;
}
