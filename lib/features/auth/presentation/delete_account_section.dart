import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../core/logging/problem_log.dart';
import '../../../design_system/design_system.dart';
import '../../cloud_backup/application/cloud_backup_providers.dart';
import '../application/account_deletion_providers.dart';
import '../application/auth_service.dart';
import '../data/account_deletion_api.dart';

/// What to tell the user when deleting the account failed. The account
/// is still there then; backups deleted before the failure stay deleted.
String accountDeletionProblemMessage(AccountDeletionProblem problem) =>
    switch (problem) {
      AccountDeletionProblem.offline =>
        "Couldn't reach the server. Check your connection and try again. "
            'Your account was not deleted.',
      AccountDeletionProblem.signedOut =>
        'You were signed out. Sign in again to delete your account.',
      AccountDeletionProblem.backupsRemain =>
        'New cloud backups kept arriving from another device. Try again. '
            'Your account was not deleted, but some of its cloud backups '
            'may have been.',
      AccountDeletionProblem.server =>
        'Something went wrong on our side. Try again in a while. Your '
            'account was not deleted, but some of its cloud backups may '
            'have been.',
    };

/// What deleting the account does, as the dialog lists it
/// (ACCOUNT_AND_AUTHENTICATION §6).
abstract final class AccountDeletionText {
  static const points = [
    (
      Symbols.cloud_off_rounded,
      'Your synced data and cloud backups are deleted from our servers '
          "now. This can't be undone.",
    ),
    (
      Symbols.smartphone_rounded,
      'Your data on this device stays. This device stops syncing and is '
          'signed out.',
    ),
    (
      Symbols.devices_rounded,
      'Your other devices stop syncing and are signed out. Their data '
          'stays on them.',
    ),
    (Symbols.folder_rounded, "Backup files you saved yourself aren't touched."),
  ];
}

/// The last card in Settings → Account (M5.7): deleting the account and
/// everything the server holds for it.
class DeleteAccountSection extends ConsumerWidget {
  const DeleteAccountSection({required this.account, super.key});

  final SignedInAccount account;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    if (ref.read(databaseReopeningProvider)) return;
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await showGlassDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeleteAccountDialog(account: account),
    );
    if (deleted != true) return;
    // The cloud backup card's last error belonged to the deleted account.
    ref.invalidate(cloudBackupControllerProvider);
    showToastWith(
      messenger,
      'Your account was deleted. Your data is still on this device.',
      tone: ToastTone.success,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    return SectionCard(
      title: 'Delete account',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Delete your account and everything it holds on our servers: '
            'your synced data and cloud backups. Your data on this device '
            'stays.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: Space.lg),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: c.error),
              onPressed: () => _delete(context, ref),
              icon: const Icon(Symbols.delete_forever_rounded),
              label: const Text('Delete account'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Says what deletion does, asks for the account's email address to
/// confirm, then deletes; pops true once the account is gone. Stays open
/// with the reason when it fails.
class _DeleteAccountDialog extends ConsumerStatefulWidget {
  const _DeleteAccountDialog({required this.account});

  final SignedInAccount account;

  @override
  ConsumerState<_DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<_DeleteAccountDialog> {
  final _email = TextEditingController();
  var _busy = false;
  AccountDeletionProblem? _problem;

  bool get _confirmed =>
      normalizeEmail(_email.text) == widget.account.email.toLowerCase();

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_busy || !_confirmed) return;
    final service = ref.read(accountDeletionServiceProvider);
    if (service == null) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await service.deleteAccount();
      if (mounted) Navigator.of(context).pop(true);
    } on AccountDeletionFailure catch (e) {
      logProblem('Account deletion failed', e);
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = e.problem;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final problem = _problem;
    return PopScope(
      canPop: !_busy,
      child: GlassDialog(
        title: 'Delete your account?',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (icon, text) in AccountDeletionText.points) ...[
              MergeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: IconSizes.md, color: c.textSecondary),
                    const SizedBox(width: Space.md),
                    Expanded(child: Text(text, style: t.bodyMedium)),
                  ],
                ),
              ),
              const SizedBox(height: Space.md),
            ],
            const SizedBox(height: Space.sm),
            TextField(
              controller: _email,
              enabled: !_busy,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              maxLength: 254,
              buildCounter: nearLimitCounter,
              decoration: InputDecoration(
                labelText: 'Type ${widget.account.email} to confirm',
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _delete(),
            ),
            if (problem != null)
              Padding(
                padding: const EdgeInsets.only(top: Space.sm),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    accountDeletionProblemMessage(problem),
                    style: t.bodyMedium?.copyWith(color: c.error),
                  ),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: c.error,
              foregroundColor: c.onError,
            ),
            onPressed: _busy || !_confirmed ? null : _delete,
            child: _busy
                ? Semantics(
                    label: 'Deleting your account',
                    child: SizedBox.square(
                      dimension: IconSizes.sm,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.onError,
                      ),
                    ),
                  )
                : const Text('Delete account'),
          ),
        ],
      ),
    );
  }
}
