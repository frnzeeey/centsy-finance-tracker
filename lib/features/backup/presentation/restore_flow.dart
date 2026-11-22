import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../application/backup_service.dart';
import '../data/backup_exceptions.dart';
import 'backup_dialogs.dart';

/// Restores a backup chosen by the user (SECURITY_REQUIREMENTS §4):
/// choose a file → passphrase if it has one → full check
/// (BackupService.stage; the current data is not touched) → confirm with
/// what it holds → mark ready → close and reopen the database, which swaps
/// it in and keeps the replaced data under `backups/`.
///
/// Used from Settings → Your data and from the start-up error screen
/// (the database need not be open). Every failure is explained and leaves
/// the current data as it was.
Future<void> runRestoreFlow(BuildContext context, WidgetRef ref) async {
  // Read up front: the calling screen is gone once the app reopens.
  final transfer = ref.read(dataTransferServiceProvider);
  final backups = ref.read(backupServiceProvider);
  final notice = ref.read(appNoticeProvider.notifier);
  final reopening = ref.read(databaseReopeningProvider.notifier);
  StagedRestore? staged;
  try {
    final File? file = await transfer.pickBackup();
    if (file == null || !context.mounted) return;
    final manifest = await backups.readManifest(file);
    var wrong = false;
    while (staged == null) {
      String? passphrase;
      if (manifest.isEncrypted) {
        if (!context.mounted) return;
        passphrase = await askBackupPassphrase(context, wrong: wrong);
        if (passphrase == null) return;
      }
      if (!context.mounted) return;
      try {
        staged = await runWithProgress(
          context,
          'Checking the backup…',
          () => backups.stage(file, passphrase: passphrase),
        );
      } on BackupWrongPassphraseException {
        wrong = true;
      }
    }
    if (!context.mounted || !await confirmRestore(context, staged)) {
      backups.discard(staged);
      return;
    }
    await backups.commit(staged);
    staged = null;
    notice.post('Backup restored');
    await reopening.reopen();
  } on Object catch (e) {
    if (staged != null) backups.discard(staged);
    if (context.mounted) await showBackupFailure(context, e);
  } finally {
    transfer.clearPicked();
  }
}
