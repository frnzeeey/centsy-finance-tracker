import 'package:centsy_engine/centsy_engine.dart' show CalendarDate;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../core/logging/problem_log.dart';
import '../../../design_system/design_system.dart';
import '../../auth/application/auth_service.dart';
import '../../entitlements/entitlement_service.dart';
import '../../entitlements/plan_note.dart';
import '../../shared/presentation/widgets.dart' show shortDate;
import '../application/sync_providers.dart';
import '../data/sync_api.dart';
import '../data/sync_store.dart' show IntegrityResult, IntegrityStatus;
import 'join_account_flow.dart';
import 'sync_review_screen.dart' show syncReviewPath;

/// What to tell the user about [problem], in words.
String syncProblemMessage(SyncProblem problem) => switch (problem) {
  SyncProblem.offline =>
    "Couldn't reach the server. Centsy will try again when you're online.",
  SyncProblem.signedOut => 'You were signed out. Sign in again to sync.',
  SyncProblem.otherAccount =>
    "This device's data syncs with another account. Sign in with that "
        'account to sync, or stop syncing with it to use this one.',
  SyncProblem.cloudHasOtherData =>
    'Your account already holds data from another device, so nothing was '
        'uploaded from this device. Turn on sync again to merge it or to '
        "use your account's data here.",
  SyncProblem.resyncRequired =>
    'This device needs to download everything from your account again. '
        'It will on the next sync. Your data on this device is safe.',
  SyncProblem.notIncluded =>
    "Sync isn't part of your plan, so nothing was sent. Everything on this "
        'device works as before.',
  SyncProblem.server =>
    'Something went wrong while syncing. Centsy will try again later.',
};

/// What the last check against the account found (M5.8b), in words;
/// [label] says when ("just now", "on Nov 25").
String integrityMessage(IntegrityStatus status, String label) =>
    switch (status.result) {
      IntegrityResult.ok =>
        'Checked against your account $label: everything matches.',
      IntegrityResult.repaired =>
        'Checked against your account $label: some data differed and was '
            'downloaded again.',
      IntegrityResult.mismatch =>
        'Checked against your account $label: some data still differs '
            'after downloading it again. Your data on this device is kept, '
            'and Centsy will check again.',
    };

/// What a check started from the card found, for its toast; null when it
/// could not compare (the account changed meanwhile).
String integrityToast(IntegrityResult? result) => switch (result) {
  IntegrityResult.ok => 'Everything on this device matches your account',
  IntegrityResult.repaired =>
    'Some data differed from your account and was downloaded again',
  IntegrityResult.mismatch =>
    'Some data still differs from your account. Your data here is kept.',
  null => "Couldn't compare: your account changed meanwhile. Try again.",
};

/// "just now", "5 min ago", "3 h ago", else "on Nov 25" (from Unix
/// milliseconds; [now] likewise).
String lastSyncedLabel(int at, int now) {
  final minutes = (now - at) ~/ 60000;
  if (minutes < 1) return 'just now';
  if (minutes < 60) return '$minutes min ago';
  if (minutes < 24 * 60) return '${minutes ~/ 60} h ago';
  final d = DateTime.fromMillisecondsSinceEpoch(at);
  return 'on ${shortDate(CalendarDate(d.year, d.month, d.day))}';
}

/// The sync part of Settings → Account (M5.3b): turning sync on (after
/// saying what it uploads), its status, Sync now, and turning it off.
class SyncSection extends ConsumerStatefulWidget {
  const SyncSection({required this.account, super.key});

  final SignedInAccount account;

  @override
  ConsumerState<SyncSection> createState() => _SyncSectionState();
}

class _SyncSectionState extends ConsumerState<SyncSection> {
  /// Turning on or off is in progress (a sync shows through the
  /// controller's state).
  var _busy = false;

  Future<void> _turnOn() async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: 'Turn on sync?',
        message:
            'Your accounts, transactions, budgets, goals, recurring items '
            'and settings will be copied to your account, so your other '
            'devices can have them. Attached files stay on this device.\n\n'
            'Your data is encrypted on the way and in storage, but not end '
            'to end: it can be read on the server. You can turn sync off '
            'at any time.',
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Turn on sync'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _tryTurnOn();
  }

  Future<void> _tryTurnOn() async {
    setState(() => _busy = true);
    final problem = await ref.read(syncControllerProvider.notifier).turnOn();
    if (!mounted) return;
    setState(() => _busy = false);
    // A refused turn-on leaves sync off; its reason shows in the card.
    if (problem == null) {
      showToast(context, 'Sync is on', tone: ToastTone.success);
    } else if (problem == SyncProblem.cloudHasOtherData) {
      // The choices of ACCOUNT_AND_AUTHENTICATION §4 (M5.5b).
      final retry = await runJoinAccountFlow(context, ref);
      if (retry && mounted) await _tryTurnOn();
    }
  }

  Future<void> _syncNow() async {
    final problem = await ref.read(syncControllerProvider.notifier).syncNow();
    if (!mounted) return;
    showToast(
      context,
      problem == null ? 'Synced' : syncProblemMessage(problem),
      tone: problem == null ? ToastTone.success : ToastTone.problem,
    );
  }

  Future<void> _checkNow() async {
    final (problem, result) = await ref
        .read(syncControllerProvider.notifier)
        .checkNow();
    if (!mounted) return;
    showToast(
      context,
      problem != null ? syncProblemMessage(problem) : integrityToast(result),
      tone: problem != null || result == IntegrityResult.mismatch
          ? ToastTone.problem
          : result == null
          ? ToastTone.info
          : ToastTone.success,
    );
  }

  Future<void> _turnOff() async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: 'Turn off sync?',
        message:
            'This device stops syncing. Your data stays on this device and '
            'in your account. Changes you make here are no longer '
            'uploaded.',
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Turn off sync'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    await ref.read(syncControllerProvider.notifier).turnOff();
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(context, 'Sync is off');
  }

  /// Stops syncing with the account this device's data is linked to (it
  /// was deleted, or the user moved to this one): M5.7.
  Future<void> _unlink() async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: 'Stop syncing with the other account?',
        message:
            'Your data stays on this device, and nothing in the other '
            'account changes. You can then turn on sync with '
            '${widget.account.email}. If you sign in to the other account '
            'again later, Centsy offers to merge.',
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Stop syncing'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await ref.read(syncControllerProvider.notifier).unlink();
    } on Object catch (e) {
      logProblem('Sync: unlinking failed', e);
      if (mounted) {
        setState(() => _busy = false);
        showToast(
          context,
          "Couldn't stop syncing with the other account. Nothing was "
          'changed.',
          tone: ToastTone.problem,
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(
      context,
      'This device no longer syncs with the other account',
      tone: ToastTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(syncStatusProvider);
    final activity = ref.watch(syncControllerProvider);
    final s = status.value;
    if (s == null) {
      return const SectionCard(
        title: 'Sync',
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final plan = ref.watch(entitlementServiceProvider);
    final otherAccount =
        s.linkedUser != null && s.linkedUser != widget.account.userId;
    return SectionCard(
      title: 'Sync',
      trailing: proBadgeFor(plan, Feature.cloudSync),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (otherAccount) ...[
            _Line(
              icon: Symbols.sync_disabled_rounded,
              text: syncProblemMessage(SyncProblem.otherAccount),
            ),
            const SizedBox(height: Space.lg),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton(
                onPressed: _busy ? null : _unlink,
                child: const Text('Stop syncing with that account'),
              ),
            ),
          ] else if (s.on)
            ..._on(context, s, activity)
          else
            ..._off(context, activity, plan),
        ],
      ),
    );
  }

  /// Sync is off: why to turn it on, and the button when the plan
  /// includes sync (Feature.cloudSync).
  List<Widget> _off(
    BuildContext context,
    SyncActivity activity,
    EntitlementService plan,
  ) {
    final t = Theme.of(context).textTheme;
    final working = _busy || activity.running;
    return [
      Text(
        'Sync is off. Turn it on to keep your data on your other devices '
        'and have it back if you lose this one.',
        style: t.bodyMedium?.copyWith(color: context.centsy.textSecondary),
      ),
      PlanNote(
        plan,
        Feature.cloudSync,
        locked:
            'Sync needs a Centsy Pro subscription. Everything on this '
            'device keeps working.',
      ),
      _ProblemText(activity.problem),
      if (plan.allows(Feature.cloudSync)) ...[
        const SizedBox(height: Space.lg),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: _BusyButton(
            label: 'Turn on sync',
            busy: working,
            onPressed: _turnOn,
          ),
        ),
      ],
    ];
  }

  List<Widget> _on(BuildContext context, SyncStatus s, SyncActivity activity) {
    final c = s.counts;
    final now = ref.read(clockProvider).nowMillis();
    final last = c.lastSuccessAt;
    final working = _busy || activity.running;
    return [
      _Line(
        icon: Symbols.cloud_done_rounded,
        text: last == null
            ? 'Sync is on. Not synced yet.'
            : 'Sync is on. Last synced ${lastSyncedLabel(last, now)}.',
      ),
      if (c.pending > 0) ...[
        const SizedBox(height: Space.sm),
        _Line(
          icon: Symbols.cloud_upload_rounded,
          text: c.pending == 1
              ? '1 change waiting to upload.'
              : '${c.pending} changes waiting to upload.',
        ),
      ],
      if (c.openIssues > 0) ...[
        const SizedBox(height: Space.sm),
        _Line(
          icon: Symbols.warning_rounded,
          text: c.openIssues == 1
              ? '1 item needs your review: it changed on two devices, or '
                    "couldn't be synced. Both versions are kept."
              : '${c.openIssues} items need your review: they changed on '
                    "two devices, or couldn't be synced. Both versions are "
                    'kept.',
        ),
      ],
      if (c.integrity case final check?) ...[
        const SizedBox(height: Space.sm),
        _Line(
          icon: check.result == IntegrityResult.mismatch
              ? Symbols.warning_rounded
              : Symbols.verified_rounded,
          text: integrityMessage(check, lastSyncedLabel(check.checkedAt, now)),
        ),
      ],
      if (c.resyncRequired) ...[
        const SizedBox(height: Space.sm),
        _Line(
          icon: Symbols.cloud_sync_rounded,
          text: syncProblemMessage(SyncProblem.resyncRequired),
        ),
      ],
      _ProblemText(activity.problem),
      const SizedBox(height: Space.lg),
      Wrap(
        spacing: Space.sm,
        runSpacing: Space.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (c.openIssues > 0)
            FilledButton(
              onPressed: () => context.go(syncReviewPath),
              child: const Text('Review'),
            ),
          _BusyButton(label: 'Sync now', busy: working, onPressed: _syncNow),
          // The review page also holds the log of what settled by itself.
          if (c.openIssues == 0)
            TextButton(
              onPressed: () => context.go(syncReviewPath),
              child: const Text('Sync log'),
            ),
          TextButton(
            onPressed: working ? null : _checkNow,
            child: const Text('Check now'),
          ),
          TextButton(
            onPressed: working ? null : _turnOff,
            child: const Text('Turn off sync'),
          ),
        ],
      ),
    ];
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

/// Why the last sync did not complete, read out when it appears.
class _ProblemText extends StatelessWidget {
  const _ProblemText(this.problem);

  final SyncProblem? problem;

  @override
  Widget build(BuildContext context) {
    final p = problem;
    if (p == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Space.md),
      child: Semantics(
        liveRegion: true,
        child: Text(
          syncProblemMessage(p),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: context.centsy.error),
        ),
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
