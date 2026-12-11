import 'package:intl/intl.dart';

import '../../backup/data/backup_exceptions.dart';
import '../../backup/presentation/backup_messages.dart';
import '../../shared/presentation/date_style.dart';
import '../data/cloud_backup_api.dart';

/// Title and explanation for a failed cloud backup or restore. Backup
/// and restore problems on this device read as for a local backup
/// (backupFailureMessage); nothing on this device is changed by either.
(String, String) cloudBackupFailureMessage(Object error) => switch (error) {
  CloudBackupFailure(:final problem) => switch (problem) {
    CloudBackupProblem.offline => (
      "Couldn't reach the server",
      'Check your connection and try again. Nothing was changed.',
    ),
    CloudBackupProblem.signedOut => (
      'You were signed out',
      'Sign in again to use cloud backup. Nothing was changed.',
    ),
    CloudBackupProblem.notSetUp => (
      'Cloud backup is off',
      'Turn on cloud backup on this device first.',
    ),
    CloudBackupProblem.tooLarge => (
      'Your data is too large for cloud backup',
      'A cloud backup can be at most '
          '${CloudBackupApi.maxBytes ~/ (1 << 20)} MB. Back up to a file in '
          'Settings → Your data instead. Nothing was changed.',
    ),
    CloudBackupProblem.full => (
      "Your account's backup space is full",
      'It can hold ${CloudBackupApi.maxCount} backups and '
          '${CloudBackupApi.maxAccountBytes ~/ (1 << 20)} MB. Centsy removes '
          'old ones after each backup; try again later, or back up to a '
          'file in Settings → Your data. Nothing was changed.',
    ),
    CloudBackupProblem.serverFull => (
      'Cloud backup is out of space for now',
      'No new cloud backups can be made until space is freed. The backups '
          'already in your account are safe and can be restored. Back up to '
          'a file in Settings → Your data meanwhile. Nothing was changed.',
    ),
    CloudBackupProblem.notFound => (
      'That backup is no longer in your account',
      'It may have been removed as newer backups were made. Choose '
          'another one. Nothing was changed.',
    ),
    CloudBackupProblem.notIncluded => (
      "Cloud backup isn't part of your plan",
      'Backups already in your account can still be restored. Back up '
          'to a file in Settings → Your data instead. Nothing was changed.',
    ),
    CloudBackupProblem.server => (
      'Something went wrong on our side',
      'Try again in a while. Nothing was changed.',
    ),
  },
  _ => backupFailureMessage(error),
};

/// One line for Settings → Account about why the last backup was not
/// made (the daily one runs unattended, so this is where it shows).
String cloudBackupProblemLine(Object error) => switch (error) {
  BackupLedgerIssuesException() =>
    'The last backup was not made: the data check found problems in your '
        'data. Back up now to back up anyway, or open the data check.',
  CloudBackupFailure(problem: CloudBackupProblem.offline) =>
    "The last backup was not made: couldn't reach the server. Centsy will "
        "try again when you're online.",
  _ =>
    'The last backup was not made. '
        '${cloudBackupFailureMessage(error).$1}.',
};

/// "Nov 28, 2026 at 9:30 AM" in local time.
String cloudBackupTimeLabel(DateTime at) {
  final local = at.toLocal();
  return '${DateFormat(DateStyle.current.long).format(local)} at '
      '${DateFormat('h:mm a').format(local)}';
}
