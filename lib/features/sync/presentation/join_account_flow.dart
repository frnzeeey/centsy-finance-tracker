import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../backup/presentation/backup_dialogs.dart' show runWithProgress;
import '../application/guest_migration_service.dart';
import '../application/sync_providers.dart';
import '../data/migration_builder.dart';
import '../data/sync_api.dart';
import 'sync_section.dart' show syncProblemMessage;

/// The user's answer when the account already holds another device's
/// data (ACCOUNT_AND_AUTHENTICATION §4).
enum JoinChoice { merge, useCloud, keepLocal }

/// Joining an account that already holds another device's data (M5.5b,
/// ADR-050), after turning sync on was refused with
/// [SyncProblem.cloudHasOtherData]: choose → read the account → for a
/// merge, tick the offered matches → confirm → build and check the new
/// database (this device's is not touched) → mark it ready → reopen, which
/// swaps it in and keeps this device's previous data under `backups/`.
///
/// Every failure is explained and leaves this device as it was. Returns
/// true when the account turned out to hold no other profile any more,
/// so turning on can simply be tried again.
Future<bool> runJoinAccountFlow(BuildContext context, WidgetRef ref) async {
  final choice = await askJoinChoice(context);
  if (choice == null || choice == JoinChoice.keepLocal || !context.mounted) {
    return false;
  }
  // Read before any further step: the calling screen is gone once the app
  // reopens.
  final service = ref.read(guestMigrationServiceProvider);
  final notice = ref.read(appNoticeProvider.notifier);
  final reopening = ref.read(databaseReopeningProvider.notifier);
  final profile = ref.read(profileIdProvider);
  if (service == null) return false;
  try {
    final look = await runWithProgress(
      context,
      'Reading your account…',
      service.look,
    );
    if (!look.holdsOtherProfile(profile)) return true;
    if (!context.mounted) return false;

    final StagedMigration staged;
    final String done;
    if (choice == JoinChoice.merge) {
      final plan = await service.plan(look, profile);
      if (!context.mounted) return false;
      var chosen = <String>{};
      if (plan.offered.isNotEmpty) {
        final picked = await Navigator.of(context).push<Set<String>>(
          MaterialPageRoute(
            fullscreenDialog: true,
            builder: (_) => MergeMatchesPage(plan: plan),
          ),
        );
        if (picked == null || !context.mounted) return false;
        chosen = picked;
      }
      if (!await confirmMerge(context, plan, chosen) || !context.mounted) {
        return false;
      }
      staged = await runWithProgress(
        context,
        'Merging…',
        () => service.stageMerge(look, plan, chosen: chosen),
      );
      done = "This device's data is merged with your account";
    } else {
      if (!await confirmUseCloud(context) || !context.mounted) return false;
      staged = await runWithProgress(
        context,
        "Getting your account's data…",
        () => service.stageCloudCopy(look),
      );
      done = "This device now uses your account's data";
    }
    await service.commit(staged);
    notice.post(done);
    await reopening.reopen();
  } on Object catch (e) {
    service.discard();
    if (context.mounted) await showJoinFailure(context, e);
  }
  return false;
}

/// Asks how to join; null when dismissed.
Future<JoinChoice?> askJoinChoice(BuildContext context) =>
    showGlassDialog<JoinChoice>(
      context: context,
      builder: (dialogContext) {
        void pick(JoinChoice c) => Navigator.of(dialogContext).pop(c);
        return GlassDialog(
          title: 'Your account already has data',
          message:
              'Another device already syncs with this account. Choose what '
              "to do with this device's data.\n\n"
              "Merge both: this device's data is added to your account's.\n"
              "Use your account's data: this device's data is replaced, and "
              'a copy is kept on this device.\n'
              'Keep this device local only: nothing is uploaded or changed.',
          actions: [
            TextButton(
              onPressed: () => pick(JoinChoice.keepLocal),
              child: const Text('Keep local only'),
            ),
            OutlinedButton(
              onPressed: () => pick(JoinChoice.useCloud),
              child: const Text("Use your account's data"),
            ),
            FilledButton(
              onPressed: () => pick(JoinChoice.merge),
              child: const Text('Merge both'),
            ),
          ],
        );
      },
    );

Future<bool> confirmMerge(
  BuildContext context,
  MergePlan plan,
  Set<String> chosen,
) async {
  final combined = plan.automatic.length + chosen.length;
  final answer = await showGlassDialog<bool>(
    context: context,
    builder: (dialogContext) => GlassDialog(
      title: 'Merge this device with your account?',
      message:
          "This device's accounts, transactions, budgets, goals and "
          "recurring items are added to your account's. "
          '${combined == 1 ? '1 matching item is' : '$combined matching items are'} '
          "combined. Your account's profile settings are kept.\n\n"
          'Transactions are never combined: one entered on both devices '
          "will show twice. This device's current data is kept as a copy on "
          'this device.',
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Merge'),
        ),
      ],
    ),
  );
  return answer ?? false;
}

Future<bool> confirmUseCloud(BuildContext context) async {
  final answer = await showGlassDialog<bool>(
    context: context,
    builder: (dialogContext) => GlassDialog(
      title: "Use your account's data on this device?",
      message:
          'Everything in Centsy on this device will be replaced by the '
          "data in your account. This device's current data is kept as a "
          'copy on this device, but it is not uploaded.',
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Replace'),
        ),
      ],
    ),
  );
  return answer ?? false;
}

/// The title and message for a join that did not complete.
(String, String) joinFailureMessage(Object error) => switch (error) {
  MigrationBlockedException() => (
    "This device's data has problems",
    "Centsy found problems in this device's data, so it can't be merged "
        "into your account. Nothing changed. You can use your account's "
        'data on this device instead, or keep this device local only.',
  ),
  SyncFailure(:final problem) => (
    "Couldn't join your account",
    '${syncProblemMessage(problem)} Nothing changed on this device.',
  ),
  MigrationCheckException() => (
    "Couldn't join your account",
    "The new copy of your data didn't pass its checks, so nothing changed "
        'on this device.',
  ),
  _ => (
    'Something went wrong',
    "Couldn't join your account. Nothing changed on this device.",
  ),
};

Future<void> showJoinFailure(BuildContext context, Object error) {
  final (title, message) = joinFailureMessage(error);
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

/// The offered matches of a merge, ticked one by one (none ticked at
/// first: the user confirms each). A subcategory can be ticked only when
/// its parent combines. Pops the ticked local ids, or null.
class MergeMatchesPage extends StatefulWidget {
  const MergeMatchesPage({required this.plan, super.key});

  final MergePlan plan;

  @override
  State<MergeMatchesPage> createState() => _MergeMatchesPageState();
}

class _MergeMatchesPageState extends State<MergeMatchesPage> {
  final _ticked = <String>{};

  MergeMatch? _match(String? localId) =>
      widget.plan.matches.where((m) => m.localId == localId).firstOrNull;

  /// Whether [m]'s parent combines (automatically or ticked).
  bool _parentCombines(MergeMatch m) {
    final parent = _match(m.parentLocalId);
    if (m.parentLocalId == null) return true;
    if (parent == null) return false;
    return parent.automatic || _ticked.contains(parent.localId);
  }

  void _toggle(MergeMatch m, bool on) => setState(() {
    if (on) {
      _ticked.add(m.localId);
    } else {
      _ticked.remove(m.localId);
      // Its subcategories cannot combine without it.
      _ticked.removeWhere((id) => _match(id)?.parentLocalId == m.localId);
    }
  });

  String _subtitle(MergeMatch m) {
    if (m.kind == MergeKind.account) return '${m.detail} account';
    final kind = m.detail == 'income' ? 'Income' : 'Expense';
    final parent = _match(m.parentLocalId);
    return parent == null
        ? '$kind category'
        : '$kind subcategory of ${parent.name}';
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.centsy;
    final offered = widget.plan.offered.toList();
    final accounts = offered.where((m) => m.kind == MergeKind.account);
    final categories = offered.where((m) => m.kind == MergeKind.category);
    final automatic = widget.plan.automatic.length;

    Widget tile(MergeMatch m) {
      final enabled = _parentCombines(m);
      return CheckboxListTile(
        value: _ticked.contains(m.localId),
        onChanged: enabled ? (v) => _toggle(m, v ?? false) : null,
        title: Text(m.name),
        subtitle: Text(
          enabled ? _subtitle(m) : '${_subtitle(m)}. Combine it first.',
        ),
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: EdgeInsets.zero,
      );
    }

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: Space.lg, bottom: Space.xs),
      child: Semantics(header: true, child: Text(text, style: t.titleMedium)),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Combine matching items')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Space.lg),
          children: [
            Text(
              'These have the same name on this device and in your account. '
              "Tick the ones that are the same thing: this device's "
              "transactions, budgets and goals then use your account's. "
              'Unticked ones are kept as separate items.',
              style: t.bodyMedium,
            ),
            if (automatic > 0) ...[
              const SizedBox(height: Space.sm),
              Text(
                automatic == 1
                    ? '1 built-in category is combined automatically.'
                    : '$automatic built-in categories are combined '
                          'automatically.',
                style: t.bodyMedium?.copyWith(color: c.textSecondary),
              ),
            ],
            if (accounts.isNotEmpty) ...[
              heading('Accounts'),
              for (final m in accounts) tile(m),
            ],
            if (categories.isNotEmpty) ...[
              heading('Categories'),
              for (final m in categories) tile(m),
            ],
            const SizedBox(height: Space.xl),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop({..._ticked}),
                child: const Text('Continue'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
