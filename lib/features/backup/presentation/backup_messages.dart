import 'package:intl/intl.dart';

import '../../../core/database/database_exceptions.dart';
import '../../shared/presentation/date_style.dart';
import '../data/backup_exceptions.dart';
import '../data/backup_format.dart';

/// Title and explanation for a failed backup, restore or export. Every
/// failure leaves the current data as it was, and each message says so.
/// Never shows file contents or paths.
(String, String) backupFailureMessage(Object error) => switch (error) {
  BackupNotRecognizedException() => (
    "This isn't a Centsy backup",
    'Choose a file ending in .${BackupFormat.extension} that Centsy made '
        'with Back up. Nothing was changed.',
  ),
  BackupTooLargeException() => (
    'This file is too large',
    "It's larger than any Centsy backup can be, so it wasn't opened. "
        'Nothing was changed.',
  ),
  BackupDamagedException() => (
    'This backup is damaged',
    'Centsy checked it and found it incomplete or changed. Nothing was '
        'restored. Try another copy of the backup.',
  ),
  BackupNewerThanAppException() => (
    'Update Centsy to restore this backup',
    'It was made by a newer version of Centsy. Install the latest version, '
        'then try again. Nothing was changed.',
  ),
  BackupWrongPassphraseException() => (
    "That passphrase doesn't open this backup",
    'Check it and try again. Nothing was changed.',
  ),
  DatabaseKeyMissingException() => (
    'Your data is locked',
    "Centsy can't find the key that protects your data, so it can't make "
        'a backup. Nothing was changed.',
  ),
  _ => (
    "Centsy couldn't finish",
    'Nothing was changed. Check there is free space and try again.',
  ),
};

/// "Made Nov 22, 2026 at 9:30 AM" in local time.
String backupMadeLabel(BackupManifest manifest) {
  final local = manifest.createdAt.toLocal();
  return 'Made ${DateFormat(DateStyle.current.long).format(local)} at '
      '${DateFormat('h:mm a').format(local)}';
}

/// "4 accounts and 245 transactions" from the manifest's row counts
/// (which include deleted records, hence "up to").
String backupContentsLabel(BackupManifest manifest) {
  String count(int n, String one, String many) =>
      '${NumberFormat.decimalPattern().format(n)} ${n == 1 ? one : many}';
  final accounts = manifest.counts['accounts'] ?? 0;
  final transactions = manifest.counts['transactions'] ?? 0;
  return 'Up to ${count(accounts, 'account', 'accounts')} and '
      '${count(transactions, 'transaction', 'transactions')}';
}
