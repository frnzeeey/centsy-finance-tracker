import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../backup/application/backup_service.dart';
import '../../backup/data/backup_exceptions.dart';
import '../../backup/presentation/backup_dialogs.dart';
import '../application/cloud_backup_providers.dart';
import '../data/cloud_backup_api.dart';
import 'cloud_backup_messages.dart';

/// Restores a backup from the account, like a local restore (runRestoreFlow,
/// SECURITY_REQUIREMENTS §4): download and full check
/// (CloudBackupService.stageRestore; the current data is not touched) →
/// the passphrase if the one kept on this device does not open it →
/// confirm with what it holds → mark ready → close and reopen the
/// database, which swaps it in and keeps the replaced data under
/// `backups/`.
///
/// Every failure is explained and leaves the current data as it was.
Future<void> runCloudRestoreFlow(
  BuildContext context,
  WidgetRef ref,
  CloudBackupEntry entry,
) async {
  // Read up front: the calling screen is gone once the app reopens.
  final service = ref.read(cloudBackupServiceProvider);
  final backups = ref.read(backupServiceProvider);
  final notice = ref.read(appNoticeProvider.notifier);
  final reopening = ref.read(databaseReopeningProvider.notifier);
  if (service == null) return;
  StagedRestore? staged;
  try {
    String? typed; // null: try the passphrase kept on this device
    while (staged == null) {
      if (!context.mounted) return;
      try {
        staged = await runWithProgress(
          context,
          'Downloading and checking the backup…',
          () => service.stageRestore(entry, passphrase: typed),
        );
      } on BackupException catch (e) {
        if (e is! BackupPassphraseRequiredException &&
            e is! BackupWrongPassphraseException) {
          rethrow;
        }
        if (!context.mounted) return;
        // Only a passphrase the user typed is "wrong"; the kept one may
        // simply be another (the backup was made with an older one).
        typed = await askBackupPassphrase(
          context,
          wrong: typed != null && e is BackupWrongPassphraseException,
        );
        if (typed == null) return;
      }
    }
    if (!context.mounted || !await confirmRestore(context, staged)) {
      backups.discard(staged);
      return;
    }
    await backups.commit(staged);
    staged = null;
    notice.post('Backup restored from your account');
    await reopening.reopen();
  } on Object catch (e) {
    if (staged != null) backups.discard(staged);
    if (context.mounted) await showCloudBackupFailure(context, e);
  }
}

/// Shows a cloud backup or restore failure in plain words.
Future<void> showCloudBackupFailure(BuildContext context, Object error) {
  final (title, message) = cloudBackupFailureMessage(error);
  return showGlassDialog<void>(
    context: context,
    builder: (dialogContext) => GlassDialog(
      title: title,
      message: message,
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}
