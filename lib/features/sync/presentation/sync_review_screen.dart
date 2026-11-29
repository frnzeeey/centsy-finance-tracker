import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../core/database/centsy_database.dart' show SyncConflictRow;
import '../../../design_system/design_system.dart';
import '../../shared/presentation/widgets.dart' show PageBody;
import '../application/sync_providers.dart';
import '../data/sync_store.dart';
import 'sync_item_text.dart';
import 'sync_section.dart' show lastSyncedLabel;

/// Where the sync review lives (below Settings → Account).
const syncReviewPath = '/settings/account/sync';

/// Sync review (M5.4b, ADR-047): the items sync could not settle by
/// itself, each with this device's and the other device's version side
/// by side and the choices it allows, and the log of what settled by
/// itself in the last 30 days.
class SyncReviewScreen extends ConsumerWidget {
  const SyncReviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final review = ref.watch(syncReviewProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Sync review')),
      body: PageBody(
        maxWidth: 960,
        child: switch (review) {
          AsyncData(:final value) => _Review(review: value),
          AsyncError() => Center(
            child: ErrorState(
              title: "Couldn't read what sync is holding",
              message: 'Nothing was changed. Try again.',
              onRetry: () => ref.invalidate(syncReviewProvider),
            ),
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    );
  }
}

class _Review extends ConsumerWidget {
  const _Review({required this.review});

  final SyncReview review;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = context.centsy;
    final issues = review.issues;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (issues.isEmpty)
          // A state, not a box around one sentence (v2 audit A1, E17).
          const EmptyState(
            icon: Symbols.cloud_done_rounded,
            title: 'Nothing is waiting for you',
            message: 'Everything is synced.',
          )
        else ...[
          Semantics(
            header: true,
            child: Text('Waiting for you', style: t.titleMedium),
          ),
          const SizedBox(height: Space.xs),
          Text(
            issues.length == 1
                ? "Sync couldn't settle this item by itself. Both versions "
                      'are kept until you choose.'
                : "Sync couldn't settle these ${issues.length} items by "
                      'itself. Both versions are kept until you choose.',
            style: t.bodyMedium?.copyWith(color: c.textSecondary),
          ),
          for (final issue in issues) ...[
            const SizedBox(height: Space.md),
            _IssueCard(
              key: ValueKey(issue.row.id),
              issue: issue,
              names: review.names,
            ),
          ],
        ],
        const SizedBox(height: Space.lg),
        _Log(settled: review.settled, names: review.names),
      ],
    );
  }
}

/// One held item: what happened, the versions, the choices.
class _IssueCard extends ConsumerStatefulWidget {
  const _IssueCard({required this.issue, required this.names, super.key});

  final SyncIssue issue;
  final SyncNames names;

  @override
  ConsumerState<_IssueCard> createState() => _IssueCardState();
}

class _IssueCardState extends ConsumerState<_IssueCard> {
  var _busy = false;

  SyncIssue get _issue => widget.issue;

  /// Asks before a choice that replaces a version; null when none asked.
  (String, String, String)? _confirmation(SyncChoice choice) =>
      switch (choice) {
        SyncChoice.keepMine => (
          "Keep this device's version?",
          "The other device's version is replaced everywhere by this "
              'one.',
          "Keep this device's",
        ),
        SyncChoice.keepTheirs => (
          "Keep the other device's version?",
          "This device's version is replaced by the other device's. The "
              'change made here is lost.',
          "Keep the other device's",
        ),
        SyncChoice.dismiss when _issue.row.kind == 'rejected' => (
          'Dismiss this change?',
          'It stays on this device but is not uploaded. Your other '
              'devices keep their version.',
          'Dismiss',
        ),
        SyncChoice.dismiss => (
          'Dismiss this?',
          "This device keeps what it has. The other device's version is "
              'not saved here.',
          'Dismiss',
        ),
        SyncChoice.keepBoth || SyncChoice.retry => null,
      };

  Future<void> _choose(SyncChoice choice) async {
    final ask = _confirmation(choice);
    if (ask != null) {
      final (title, message, action) = ask;
      final confirmed = await showGlassDialog<bool>(
        context: context,
        builder: (dialogContext) => GlassDialog(
          title: title,
          message: message,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(action),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() => _busy = true);
    final (outcome, _) = await ref
        .read(syncControllerProvider.notifier)
        .resolve(_issue.row.id, choice);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (outcome) {
      case SyncChoiceOutcome.done:
        showToast(context, switch (choice) {
          SyncChoice.keepBoth =>
            'Kept both. The copy is a new transaction, not yet cleared.',
          SyncChoice.dismiss => 'Dismissed',
          SyncChoice.retry => 'Trying again',
          _ => 'Done. Your choice is being uploaded.',
        }, tone: ToastTone.success);
      case SyncChoiceOutcome.gone:
        showToast(context, 'This item was already settled.');
      case SyncChoiceOutcome.refused:
        showToast(
          context,
          "The other device's version can't be saved here: it breaks a "
          'rule on this device. Nothing was changed.',
          tone: ToastTone.problem,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = _issue.row;
    final e = _issue.entity;
    final mine = describeSyncRecord(e, _issue.mine, widget.names);
    final theirsKnown = row.remotePayload != null || row.remoteDeleted;
    final theirs = describeSyncRecord(e, _issue.theirs, widget.names);
    final showTheirs = row.kind != 'rejected';
    final changed = showTheirs && theirsKnown
        ? changedLabels(mine, theirs)
        : const <String>{};
    final title = mine.title ?? theirs.title;
    final t = Theme.of(context).textTheme;
    final c = context.centsy;

    final (what, detail) = switch (row.kind) {
      'conflict' when row.remoteDeleted && mine.title != null => (
        'Deleted on another device and changed on this one before they '
            'synced.',
        null,
      ),
      'conflict' => (
        'Changed on this device and on another before they synced.',
        null,
      ),
      'rejected' => (
        "The server didn't accept the change made here. "
            '${rejectionText(row.reason)}',
        null,
      ),
      _ => (
        "A change from your other device couldn't be saved here: it "
            'breaks a rule on this device.',
        row.reason,
      ),
    };

    final versions = <Widget>[
      _Version(
        heading: 'This device',
        text: mine,
        changed: changed,
        missing: 'Not on this device.',
      ),
      if (showTheirs)
        theirsKnown
            ? _Version(
                heading: 'Other device',
                text: theirs,
                changed: changed,
                missing: 'Deleted.',
              )
            : const _Unknown(),
    ];

    final choices = _issue.choices;
    final ordered = [
      for (final ch in [
        SyncChoice.keepBoth,
        SyncChoice.keepMine,
        SyncChoice.keepTheirs,
        SyncChoice.retry,
        SyncChoice.dismiss,
      ])
        if (choices.contains(ch)) ch,
    ];
    String label(SyncChoice ch) => switch (ch) {
      SyncChoice.keepMine => "Keep this device's",
      SyncChoice.keepTheirs => "Keep the other device's",
      SyncChoice.keepBoth => 'Keep both',
      SyncChoice.retry when row.kind == 'rejected' => 'Send again',
      SyncChoice.retry => 'Try again',
      SyncChoice.dismiss => 'Dismiss',
    };

    return SectionCard(
      title: title == null
          ? syncEntityLabel(e)
          : '${syncEntityLabel(e)} · $title',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(what, style: t.bodyMedium),
          if (detail != null) ...[
            const SizedBox(height: Space.xs),
            Text(
              'Details: $detail',
              style: t.bodyMedium?.copyWith(color: c.textSecondary),
            ),
          ],
          const SizedBox(height: Space.md),
          LayoutBuilder(
            builder: (context, constraints) => constraints.maxWidth >= 560
                ? IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, v) in versions.indexed) ...[
                          if (i > 0) const SizedBox(width: Space.md),
                          Expanded(child: v),
                        ],
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, v) in versions.indexed) ...[
                        if (i > 0) const SizedBox(height: Space.md),
                        v,
                      ],
                    ],
                  ),
          ),
          if (row.kind == 'conflict' && choices.contains(SyncChoice.keepBoth))
            Padding(
              padding: const EdgeInsets.only(top: Space.md),
              child: Text(
                "Keep both keeps the other device's version and adds this "
                "device's as a new transaction.",
                style: t.bodyMedium?.copyWith(color: c.textSecondary),
              ),
            ),
          const SizedBox(height: Space.lg),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              for (final (i, ch) in ordered.indexed)
                i == 0
                    ? FilledButton(
                        onPressed: _busy ? null : () => _choose(ch),
                        child: Text(label(ch)),
                      )
                    : OutlinedButton(
                        onPressed: _busy ? null : () => _choose(ch),
                        child: Text(label(ch)),
                      ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One version of a record, its lines that differ from the other version
/// marked (in bold, with a dot, and said to screen readers).
class _Version extends StatelessWidget {
  const _Version({
    required this.heading,
    required this.text,
    required this.changed,
    required this.missing,
  });

  final String heading;
  final SyncRecordText text;
  final Set<String> changed;

  /// What a deleted (or absent) record says.
  final String missing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.centsy;
    return Container(
      padding: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(heading, style: t.titleSmall)),
          const SizedBox(height: Space.sm),
          if (text.deleted)
            Text(
              text.title == null ? missing : 'Deleted.',
              style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            )
          else
            for (final f in text.fields)
              _FieldLine(field: f, changed: changed.contains(f.label)),
        ],
      ),
    );
  }
}

class _FieldLine extends StatelessWidget {
  const _FieldLine({required this.field, required this.changed});

  final SyncField field;
  final bool changed;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.centsy;
    return Semantics(
      label: '${field.label}: ${field.value}${changed ? ', different' : ''}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs / 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 12,
              child: changed
                  ? Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Icon(
                        Symbols.circle,
                        size: 6,
                        fill: 1,
                        color: c.primary,
                      ),
                    )
                  : null,
            ),
            Expanded(
              flex: 2,
              child: Text(
                field.label,
                style: t.bodySmall?.copyWith(color: c.textSecondary),
              ),
            ),
            const SizedBox(width: Space.sm),
            Expanded(
              flex: 3,
              child: Text(
                field.value,
                style: t.bodyMedium?.copyWith(
                  fontWeight: changed ? FontWeight.w600 : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The other device's version of a conflict is not here yet (its answer
/// was lost; the next sync fetches it).
class _Unknown extends StatelessWidget {
  const _Unknown();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(
        border: Border.all(color: context.centsy.border),
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text('Other device', style: t.titleSmall),
          ),
          const SizedBox(height: Space.sm),
          Text('Not fetched yet. The next sync gets it.', style: t.bodyMedium),
        ],
      ),
    );
  }
}

/// What sync settled by itself (ADR-047), newest first.
class _Log extends ConsumerWidget {
  const _Log({required this.settled, required this.names});

  final List<SyncConflictRow> settled;
  final SyncNames names;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = context.centsy;
    final now = ref.read(clockProvider).nowMillis();
    return SectionCard(
      title: 'Settled by itself',
      child: settled.isEmpty
          ? Text(
              'Nothing in the last ${SyncReview.logDays} days. When the same '
              'item changes on two devices and sync can settle it, it shows '
              'here.',
              style: t.bodyMedium?.copyWith(color: c.textSecondary),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, row) in settled.indexed) ...[
                  if (i > 0) const Divider(height: Space.lg),
                  _LogLine(row: row, names: names, now: now),
                ],
              ],
            ),
    );
  }
}

class _LogLine extends StatelessWidget {
  const _LogLine({required this.row, required this.names, required this.now});

  final SyncConflictRow row;
  final SyncNames names;
  final int now;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = context.centsy;
    final e = SyncEntity.byWire(row.entity);
    final label = e == null ? row.entity : syncEntityLabel(e);
    final title = e == null ? null : _titleOf(e);
    final what = switch (row.resolution) {
      'auto_mine' => "Kept this device's later edit",
      'auto_theirs' => "Kept the other device's later edit",
      'auto_merged' when e == SyncEntity.settings =>
        'Combined the settings from both devices',
      'auto_merged' => 'Combined the changes from both devices',
      _ => 'Settled',
    };
    final at = row.resolvedAt;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(
              Symbols.sync_rounded,
              size: IconSizes.md,
              color: c.textSecondary,
            ),
          ),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title == null ? label : '$label · $title',
                  style: t.bodyMedium,
                ),
                Text(
                  at == null ? what : '$what, ${lastSyncedLabel(at, now)}',
                  style: t.bodyMedium?.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String? _titleOf(SyncEntity e) {
    Map<String, Object?>? decode(String? text) =>
        text == null ? null : (jsonDecode(text) as Map).cast<String, Object?>();
    // A combined record is kept as this device's side (ADR-049).
    final kept =
        row.resolution == 'auto_mine' ||
            (row.resolution == 'auto_merged' && e != SyncEntity.settings)
        ? decode(row.localPayload) ?? decode(row.remotePayload)
        : decode(row.remotePayload) ?? decode(row.localPayload);
    return describeSyncRecord(e, kept, names).title;
  }
}
