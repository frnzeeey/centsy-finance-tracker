import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../attachments/presentation/attachments_section.dart'
    show fileSizeLabel;
import '../../backup/application/backup_service.dart';
import '../../backup/data/backup_exceptions.dart';
import '../../backup/presentation/backup_dialogs.dart';
import '../../entitlements/entitlement_service.dart';
import '../../entitlements/plan_note.dart';
import '../application/cloud_backup_controller.dart';
import '../application/cloud_backup_providers.dart';
import 'cloud_backup_messages.dart';
import 'cloud_restore_flow.dart';

/// The cloud backup part of Settings → Account (M5.6b, ADR-051): turning
/// it on with a passphrase, its status, Back up now, turning it off, and
/// the account's backups to restore from. Restoring works with cloud
/// backup off too (a new device). Shown only when the build has a backend
/// and someone is signed in.
class CloudBackupSection extends ConsumerStatefulWidget {
  const CloudBackupSection({super.key});

  @override
  ConsumerState<CloudBackupSection> createState() => _CloudBackupSectionState();
}

class _CloudBackupSectionState extends ConsumerState<CloudBackupSection> {
  /// Turning on or off is in progress (a backup shows through the
  /// controller's state).
  var _busy = false;

  CloudBackupController get _controller =>
      ref.read(cloudBackupControllerProvider.notifier);

  Future<void> _turnOn() async {
    final passphrase = await showCentsySheet<String>(
      context: context,
      glass: true,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (_) => const _TurnOnSheet(),
    );
    if (passphrase == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await _controller.turnOn(passphrase);
    } on Object catch (e) {
      if (mounted) await showCloudBackupFailure(context, e);
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;
    showToast(context, 'Cloud backup is on', tone: ToastTone.success);
    // The first backup now, rather than waiting for the daily one.
    await _backUpNow();
  }

  Future<void> _backUpNow() async {
    var allowIssues = false;
    while (mounted) {
      try {
        await _controller.backUpNow(allowLedgerIssues: allowIssues);
        if (mounted) {
          showToast(
            context,
            'Backed up to your account',
            tone: ToastTone.success,
          );
        }
        return;
      } on BackupLedgerIssuesException catch (e) {
        if (!mounted) return;
        switch (await askBackUpDespiteIssues(context, e.report)) {
          case LedgerIssuesChoice.backUpAnyway:
            allowIssues = true;
          case LedgerIssuesChoice.showDetails:
            if (mounted) context.push<void>('/data-check').ignore();
            return;
          case null:
            return;
        }
      } on StateError {
        return; // a backup is already running
      } on Object catch (e) {
        if (mounted) await showCloudBackupFailure(context, e);
        return;
      }
    }
  }

  Future<void> _turnOff() async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: 'Turn off cloud backup?',
        message:
            'This device stops backing up and forgets the passphrase. The '
            'backups in your account stay, and can still be restored with '
            'the passphrase.',
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Turn off cloud backup'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _controller.turnOff();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) showToast(context, 'Cloud backup is off');
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(cloudBackupStatusProvider).value;
    final activity = ref.watch(cloudBackupControllerProvider);
    if (status == null) {
      return const SectionCard(
        title: 'Cloud backup',
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final working = _busy || activity.running;
    final t = Theme.of(context).textTheme;
    final plan = ref.watch(entitlementServiceProvider);
    final included = plan.allows(Feature.cloudBackup);
    final c = context.centsy;
    return SectionCard(
      title: 'Cloud backup',
      trailing: proBadgeFor(plan, Feature.cloudBackup),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (status.on) ...[
            _Line(
              icon: Symbols.cloud_done_rounded,
              text: status.lastAt == null
                  ? 'Cloud backup is on. Not backed up yet.'
                  : 'Cloud backup is on. Last backup '
                        '${cloudBackupTimeLabel(DateTime.fromMillisecondsSinceEpoch(status.lastAt!))}.',
            ),
            const SizedBox(height: Space.sm),
            const _Line(
              icon: Symbols.schedule_rounded,
              text:
                  'Centsy backs up once a day while it is open, encrypted '
                  'with your passphrase.',
            ),
          ] else
            Text(
              'Cloud backup is off. Turn it on to back up your data to your '
              'account once a day, encrypted on this device with a '
              'passphrase, so you can restore it on a new device.',
              style: t.bodyMedium?.copyWith(color: c.textSecondary),
            ),
          PlanNote(
            plan,
            Feature.cloudBackup,
            locked:
                'Making cloud backups needs a Centsy Pro subscription. '
                'Backups already in your account can still be restored.',
          ),
          if (activity.error case final error? when !activity.running)
            Padding(
              padding: const EdgeInsets.only(top: Space.md),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  cloudBackupProblemLine(error),
                  style: t.bodyMedium?.copyWith(color: c.error),
                ),
              ),
            ),
          const SizedBox(height: Space.lg),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (status.on) ...[
                if (included)
                  _BusyButton(
                    label: 'Back up now',
                    busy: working,
                    onPressed: _backUpNow,
                  ),
                TextButton(
                  onPressed: working ? null : _turnOff,
                  child: const Text('Turn off cloud backup'),
                ),
              ] else if (included)
                _BusyButton(
                  label: 'Turn on cloud backup',
                  busy: working,
                  onPressed: _turnOn,
                ),
            ],
          ),
          const SizedBox(height: Space.xl),
          _BackupList(enabled: !working),
        ],
      ),
    );
  }
}

/// The account's backups, each with Restore.
class _BackupList extends ConsumerWidget {
  const _BackupList({required this.enabled});

  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = context.centsy;
    final list = ref.watch(cloudBackupListProvider);
    final muted = t.bodyMedium?.copyWith(color: c.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('Backups in your account', style: t.titleSmall),
        ),
        const SizedBox(height: Space.sm),
        switch (list) {
          AsyncData(:final value) when value.isEmpty => Text(
            'No backups in your account yet.',
            style: muted,
          ),
          AsyncData(:final value) => Column(
            children: [
              for (final entry in value)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(cloudBackupTimeLabel(entry.createdAt)),
                  subtitle: Text(fileSizeLabel(entry.bytes)),
                  trailing: TextButton(
                    onPressed: enabled
                        ? () => runCloudRestoreFlow(context, ref, entry)
                        : null,
                    child: const Text('Restore'),
                  ),
                ),
            ],
          ),
          AsyncError(:final error) => Wrap(
            spacing: Space.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                "Couldn't load your backups. "
                '${cloudBackupFailureMessage(error).$1}.',
                style: muted,
              ),
              TextButton(
                onPressed: () => ref.invalidate(cloudBackupListProvider),
                child: const Text('Try again'),
              ),
            ],
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ],
    );
  }
}

/// Asks for the passphrase (twice) and says what it is for. Pops it, or
/// null if dismissed.
class _TurnOnSheet extends StatefulWidget {
  const _TurnOnSheet();

  @override
  State<_TurnOnSheet> createState() => _TurnOnSheetState();
}

class _TurnOnSheetState extends State<_TurnOnSheet> {
  final _passphrase = TextEditingController();
  final _repeat = TextEditingController();
  var _obscure = true;

  @override
  void dispose() {
    _passphrase.dispose();
    _repeat.dispose();
    super.dispose();
  }

  String? get _problem {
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
    Navigator.of(context).pop(_passphrase.text);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final problem = _problem;
    final showProblem = _passphrase.text.isNotEmpty && _repeat.text.isNotEmpty;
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
              child: Text('Turn on cloud backup', style: t.titleMedium),
            ),
            const SizedBox(height: Space.sm),
            Text(
              'Your backups are encrypted on this device with this '
              'passphrase before they are uploaded, so they cannot be read '
              'on the server. It is kept on this device so backups can run '
              'by themselves. You will need it to restore on another '
              'device.',
              style: t.bodyMedium,
            ),
            const SizedBox(height: Space.lg),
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
              "Write it down somewhere safe. If it's forgotten, your cloud "
              "backups can't be opened, and Centsy has no way to recover "
              'it.',
              style: t.bodySmall?.copyWith(color: c.warning),
            ),
            const SizedBox(height: Space.xl),
            FilledButton(
              onPressed: problem == null ? _submit : null,
              child: const Text('Turn on'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(icon, size: IconSizes.md, color: c.textSecondary),
          ),
          const SizedBox(width: Space.md),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

class _BusyButton extends StatelessWidget {
  const _BusyButton({
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    child: busy
        ? Semantics(
            label: '$label, working',
            child: const SizedBox.square(
              dimension: IconSizes.sm,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        : Text(label),
  );
}
