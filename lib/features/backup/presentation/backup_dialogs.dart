import 'dart:async';

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../ledger/application/ledger_integrity_service.dart';
import '../application/backup_service.dart';
import 'backup_messages.dart';

/// How to make a backup: with a passphrase (the default) or, chosen
/// explicitly, without one.
typedef BackupChoice = ({String? passphrase});

/// Asks whether to protect the backup and for the passphrase (twice).
/// Null if dismissed.
Future<BackupChoice?> showBackupOptionsSheet(BuildContext context) =>
    showCentsySheet<BackupChoice>(
      context: context,
      glass: true,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => const _BackupOptions(),
    );

class _BackupOptions extends StatefulWidget {
  const _BackupOptions();

  @override
  State<_BackupOptions> createState() => _BackupOptionsState();
}

class _BackupOptionsState extends State<_BackupOptions> {
  final _passphrase = TextEditingController();
  final _repeat = TextEditingController();
  var _protect = true;
  var _obscure = true;

  @override
  void dispose() {
    _passphrase.dispose();
    _repeat.dispose();
    super.dispose();
  }

  String? get _problem {
    if (!_protect) return null;
    if (_passphrase.text.length < BackupService.minPassphraseLength) {
      return 'Use at least ${BackupService.minPassphraseLength} characters.';
    }
    if (_repeat.text != _passphrase.text) {
      return "The passphrases don't match.";
    }
    return null;
  }

  void _submit() {
    if (_problem != null) return;
    Navigator.of(
      context,
    ).pop<BackupChoice>((passphrase: _protect ? _passphrase.text : null));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final problem = _problem;
    // Only point out a mismatch once something has been typed in both.
    final showProblem =
        _protect && _passphrase.text.isNotEmpty && _repeat.text.isNotEmpty;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          Space.lg,
          0,
          Space.lg,
          Space.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('Back up your data', style: t.titleMedium),
            ),
            const SizedBox(height: Space.sm),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Protect with a passphrase'),
              value: _protect,
              onChanged: (v) => setState(() => _protect = v),
            ),
            if (_protect) ...[
              TextField(
                controller: _passphrase,
                autofocus: true,
                obscureText: _obscure,
                enableSuggestions: false,
                autocorrect: false,
                keyboardType: TextInputType.visiblePassword,
                autofillHints: const [AutofillHints.newPassword],
                decoration: InputDecoration(
                  labelText: 'Passphrase',
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Show passphrase' : 'Hide passphrase',
                    icon: Icon(
                      _obscure
                          ? Symbols.visibility_rounded
                          : Symbols.visibility_off_rounded,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: Space.md),
              TextField(
                controller: _repeat,
                obscureText: _obscure,
                enableSuggestions: false,
                autocorrect: false,
                keyboardType: TextInputType.visiblePassword,
                decoration: InputDecoration(
                  labelText: 'Repeat passphrase',
                  errorText: showProblem ? problem : null,
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: Space.md),
              Text(
                "Keep it somewhere safe. If it's forgotten, the backup can't "
                'be opened, and Centsy has no way to recover it.',
                style: t.bodySmall?.copyWith(color: c.textSecondary),
              ),
            ] else
              _Warning(
                text:
                    'Anyone who gets the file can read every amount, payee '
                    'and note in it. Only choose this if you keep the file '
                    'somewhere private.',
              ),
            const SizedBox(height: Space.xl),
            FilledButton(
              onPressed: problem == null ? _submit : null,
              child: Text(_protect ? 'Back up' : 'Back up without protection'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Warning extends StatelessWidget {
  const _Warning({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    return Container(
      padding: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(
        color: tintContainer(c, c.warning),
        borderRadius: Radii.mdAll,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.warning_rounded, color: c.warning),
          const SizedBox(width: Space.md),
          Expanded(
            child: Text(
              text,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: c.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Asks for the passphrase of a protected backup. [wrong] says the last
/// one did not open it. Null if cancelled.
Future<String?> askBackupPassphrase(
  BuildContext context, {
  bool wrong = false,
}) => showGlassDialog<String>(
  context: context,
  builder: (_) => _PassphraseDialog(wrong: wrong),
);

class _PassphraseDialog extends StatefulWidget {
  const _PassphraseDialog({required this.wrong});
  final bool wrong;

  @override
  State<_PassphraseDialog> createState() => _PassphraseDialogState();
}

class _PassphraseDialogState extends State<_PassphraseDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    if (_text.text.isEmpty) return;
    Navigator.of(context).pop(_text.text);
  }

  @override
  Widget build(BuildContext context) => GlassDialog(
    title: 'Enter the passphrase',
    message:
        'This backup is protected. Enter the passphrase chosen when it '
        'was made.',
    content: TextField(
      controller: _text,
      autofocus: true,
      obscureText: true,
      enableSuggestions: false,
      autocorrect: false,
      keyboardType: TextInputType.visiblePassword,
      decoration: InputDecoration(
        labelText: 'Passphrase',
        errorText: widget.wrong
            ? "That passphrase doesn't open this backup."
            : null,
      ),
      onChanged: (_) => setState(() {}),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _text.text.isEmpty ? null : _submit,
        child: const Text('Open'),
      ),
    ],
  );
}

/// Shows what a checked backup holds and asks before replacing the data.
Future<bool> confirmRestore(BuildContext context, StagedRestore staged) async {
  final c = context.centsy;
  final t = Theme.of(context).textTheme;
  final issues = staged.integrity.issues.length;
  final ok = await showGlassDialog<bool>(
    context: context,
    builder: (dialogContext) => GlassDialog(
      title: 'Replace your data with this backup?',
      message:
          'Everything in Centsy on this device will be replaced by the '
          'backup. A copy of your current data is kept on this device.',
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            backupMadeLabel(staged.manifest),
            style: t.bodyMedium?.copyWith(color: c.onGlass),
          ),
          Text(
            backupContentsLabel(staged.manifest),
            style: t.bodyMedium?.copyWith(color: c.onGlass),
          ),
          if (issues > 0) ...[
            const SizedBox(height: Space.md),
            Text(
              'The data check found ${issues == 1 ? 'a problem' : '$issues '
                        'problems'} in this backup. You can still restore '
              "it; Centsy will show what's wrong afterwards.",
              style: t.bodyMedium?.copyWith(color: c.warning),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Restore'),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// What to do when the data check finds problems before a backup.
enum LedgerIssuesChoice { backUpAnyway, showDetails }

/// Explains the problems the data check found; backing up anyway is
/// offered (a backup of the data as it is is still worth having).
Future<LedgerIssuesChoice?> askBackUpDespiteIssues(
  BuildContext context,
  IntegrityReport report,
) {
  final n = report.issues.length;
  return showGlassDialog<LedgerIssuesChoice>(
    context: context,
    builder: (dialogContext) => GlassDialog(
      title:
          'Centsy found ${n == 1 ? 'a problem' : '$n problems'} in your '
          'data',
      message:
          'You can still back up your data as it is. The backup will '
          'have the same problems.',
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () =>
              Navigator.of(dialogContext).pop(LedgerIssuesChoice.showDetails),
          child: const Text('Details'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(dialogContext).pop(LedgerIssuesChoice.backUpAnyway),
          child: const Text('Back up anyway'),
        ),
      ],
    ),
  );
}

/// Runs [task] behind a modal "working" dialog that cannot be dismissed,
/// and closes it when done (also on failure).
Future<T> runWithProgress<T>(
  BuildContext context,
  String message,
  Future<T> Function() task,
) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  unawaited(
    showGlassDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: GlassDialog(
          title: message,
          content: Semantics(
            liveRegion: true,
            label: message,
            child: const Center(child: CircularProgressIndicator()),
          ),
          actions: const [],
        ),
      ),
    ),
  );
  try {
    return await task();
  } finally {
    navigator.pop();
  }
}

/// Shows a failure in plain words (backupFailureMessage).
Future<void> showBackupFailure(BuildContext context, Object error) {
  final (title, message) = backupFailureMessage(error);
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
