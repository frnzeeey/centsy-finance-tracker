import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../entitlements/entitlement_service.dart';
import '../../entitlements/presentation/upgrade_sheet.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/widgets.dart';
import '../data/goal_repository.dart';
import 'goal_sheets.dart';
import 'goals_view_model.dart';

/// Where a goal stands, in words: "₱2,500.00 a month until Mar 2027",
/// "Reached", "Target date passed (Mar 1, 2026)" or "₱8,000.00 to go".
String goalStatusText(GoalItem item) {
  final p = item.progress;
  final f = MoneyFormatter();
  final on = item.goal.targetOn;
  if (p.reached) return 'Reached';
  if (p.overdue) return 'Target date passed (${longDate(on!)})';
  if (p.perMonthNeeded case final perMonth?) {
    return p.monthsLeft == 1
        ? '${f.format(perMonth)} to go by ${longDate(on!)}'
        : '${f.format(perMonth)} a month until '
              '${monthLabel(on!.year, on.month)}';
  }
  return '${f.format(p.remaining)} to go';
}

/// "Follows BPI Savings" or "Set aside by hand".
String goalSourceText(GoalItem item) => item.linked
    ? 'Follows ${item.goal.linkedAccountName ?? 'an account'}'
    : 'Set aside by hand';

/// Savings goals: the plan's goal counter, active goals as cards, then
/// those marked done and archived. Tap a goal for its details.
class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(goalsViewModelProvider);
    final hasGoals = !(goals.value?.isEmpty ?? true);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Savings Goals'),
        actions: [
          if (hasGoals)
            IconButton(
              onPressed: () => showGoalFormSheet(context),
              icon: const Icon(Symbols.add_rounded),
              tooltip: 'New goal',
            ),
        ],
      ),
      body: PageBody(
        child: goals.when(
          skipLoadingOnReload: true,
          data: _GoalsBody.new,
          loading: () => const SkeletonRows(count: 3),
          error: (_, _) => ErrorState(
            title: "Couldn't load your goals",
            message: 'Your data is safe. Try again.',
            onRetry: () => ref.invalidate(goalStatesProvider),
          ),
        ),
      ),
    );
  }
}

class _GoalsBody extends StatelessWidget {
  const _GoalsBody(this.vm);
  final GoalsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    if (vm.isEmpty) {
      return EmptyState(
        icon: Symbols.savings_rounded,
        title: 'Save towards something',
        message:
            'Set a target, then set money aside as you save or follow a '
            'savings account. '
            '${vm.freeLimit == null ? '' : 'Free includes ${vm.freeLimit} active goals.'}',
        action: FilledButton(
          onPressed: () => showGoalFormSheet(context),
          child: const Text('Create a goal'),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vm.freeLimit != null) ...[
          _PlanCounter(vm),
          const SizedBox(height: Space.lg),
        ],
        if (vm.active.isEmpty)
          Text(
            'No active goals. Create one, or make a finished goal active '
            'again.',
            style: t.bodyMedium?.copyWith(color: c.textSecondary),
          )
        else
          LayoutBuilder(
            builder: (context, box) {
              final columns = box.maxWidth >= 1000
                  ? 3
                  : box.maxWidth >= 640
                  ? 2
                  : 1;
              final width = (box.maxWidth - Space.lg * (columns - 1)) / columns;
              return Wrap(
                spacing: Space.lg,
                runSpacing: Space.lg,
                children: [
                  for (final g in vm.active)
                    SizedBox(width: width, child: _GoalCard(g)),
                ],
              );
            },
          ),
        if (vm.done.isNotEmpty) ...[
          const SizedBox(height: Space.xl),
          _GoalList(title: 'Done', items: vm.done),
        ],
        if (vm.archived.isNotEmpty) ...[
          const SizedBox(height: Space.xl),
          _GoalList(title: 'Archived', items: vm.archived),
        ],
      ],
    );
  }
}

/// "2 of 3 free goals", with what to do when the plan is full.
class _PlanCounter extends StatelessWidget {
  const _PlanCounter(this.vm);
  final GoalsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final limit = vm.freeLimit!;
    final count = vm.active.length;
    final note = vm.overLimit
        ? 'The free plan includes $limit active goals. Extra goals keep '
              'working for now.'
        : count == limit
        ? 'Mark a goal done or archive it to free a slot.'
        : null;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.savings_rounded, size: IconSizes.md, color: c.savings),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vm.overLimit
                      ? '$count active goals'
                      : '$count of $limit free goals',
                  style: t.labelLarge,
                ),
                if (note != null)
                  Text(
                    note,
                    style: t.bodySmall?.copyWith(color: c.textSecondary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The colour of a goal's status line: red when overdue, savings teal
/// when reached, otherwise secondary text.
Color _statusColor(CentsyColors c, GoalItem item) => item.progress.overdue
    ? c.error
    : item.progress.reached
    ? c.savings
    : c.textSecondary;

/// "36%" next to a goal's name; heard as "36 percent saved".
class _Percent extends StatelessWidget {
  const _Percent(this.item);
  final GoalItem item;

  @override
  Widget build(BuildContext context) {
    final percent = GoalRing.percentOf(item.goal.saved, item.goal.target);
    return Text(
      '$percent%',
      semanticsLabel: '$percent percent saved',
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: context.centsy.textSecondary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

/// An active goal as an object (redesign v2): its name and share, the
/// split of saved against still to go, then where it stands (coloured
/// when it is reached or overdue) and how it is saved.
class _GoalCard extends StatelessWidget {
  const _GoalCard(this.item);
  final GoalItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final g = item.goal;
    final p = item.progress;
    final color = _statusColor(c, item);
    return ObjectSurface(
      padding: EdgeInsets.zero,
      child: Semantics(
        button: true,
        hint: 'Open goal',
        child: InkWell(
          onTap: () => context.go('/goals/${g.id}'),
          child: Padding(
            padding: const EdgeInsets.all(Space.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The share goes under the name when the name's words
                // would not fit beside it ("Emer / gency" at 200 % text on
                // a narrow phone, M7.5).
                TrailingRow(
                  leading: Text(
                    g.name,
                    style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: _Percent(item),
                ),
                const SizedBox(height: Space.md),
                SplitSummary(
                  first: g.saved,
                  second: p.remaining,
                  firstLabel: 'Saved',
                  secondLabel: 'To go',
                  secondRole: MoneyRole.muted,
                  firstColor: c.savings,
                ),
                const SizedBox(height: Space.md),
                Row(
                  children: [
                    if (p.reached || p.overdue) ...[
                      Icon(
                        p.reached
                            ? Symbols.check_circle_rounded
                            : Symbols.error_rounded,
                        size: IconSizes.sm,
                        color: color,
                      ),
                      const SizedBox(width: Space.xs),
                    ],
                    Expanded(
                      child: Text(
                        goalStatusText(item),
                        style: t.bodyMedium?.copyWith(
                          color: color,
                          fontWeight: p.reached || p.overdue
                              ? FontWeight.w600
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  goalSourceText(item),
                  style: t.bodySmall?.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "₱12,500.00 of ₱50,000.00", wrapping on narrow widths.
class _SavedOfTarget extends StatelessWidget {
  const _SavedOfTarget(this.item, {this.size = MoneySize.body});
  final GoalItem item;
  final MoneySize size;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Space.xs,
      children: [
        MoneyText(item.goal.saved, size: size, animate: true),
        Text(
          'of',
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: c.textSecondary),
        ),
        MoneyText(item.goal.target, size: size, role: MoneyRole.muted),
      ],
    );
  }
}

/// Goals marked done or archived: one list group of two-line rows (a
/// row-sized ring, the name, then saved of target).
class _GoalList extends StatelessWidget {
  const _GoalList({required this.title, required this.items});
  final String title;
  final List<GoalItem> items;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ListGroup(
      title: title,
      dividerIndent: ListGroup.iconRowIndent,
      children: [
        for (final item in items)
          Semantics(
            button: true,
            hint: 'Open goal',
            child: InkWell(
              borderRadius: Radii.mdAll,
              onTap: () => context.go('/goals/${item.id}'),
              child: Padding(
                padding: const EdgeInsets.all(Space.sm),
                child: Row(
                  children: [
                    GoalRing(
                      saved: item.goal.saved,
                      target: item.goal.target,
                      size: 40,
                    ),
                    const SizedBox(width: Space.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.name,
                            style: t.bodyLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          // How it was saved is on its details: a finished
                          // goal needs only what it reached (two lines).
                          _SavedOfTarget(item, size: MoneySize.small),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// One goal: the hero and split, set aside / take back (or the account it
/// follows), its history, and edit, mark done, archive and delete.
class GoalDetailScreen extends ConsumerWidget {
  const GoalDetailScreen({required this.goalId, super.key});
  final String goalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vm = ref.watch(goalsViewModelProvider);
    final item = [
      ...?vm.value?.active,
      ...?vm.value?.done,
      ...?vm.value?.archived,
    ].where((g) => g.id == goalId).firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(item?.name ?? 'Goal'),
        actions: [
          if (item != null) ...[
            IconButton(
              onPressed: () => showGoalFormSheet(context, goal: item),
              icon: const Icon(Symbols.edit_rounded),
              tooltip: 'Edit goal',
            ),
            _GoalMenu(item),
          ],
        ],
      ),
      body: PageBody(
        maxWidth: 720,
        child: switch ((vm, item)) {
          (AsyncData(), final GoalItem item) => _GoalDetail(item),
          (AsyncData(), null) => const EmptyState(
            icon: Symbols.savings_rounded,
            title: 'Goal not found',
            message: 'It may have been deleted.',
          ),
          (AsyncError(), _) => ErrorState(
            title: "Couldn't load this goal",
            message: 'Your data is safe. Try again.',
            onRetry: () => ref.invalidate(goalStatesProvider),
          ),
          _ => const SkeletonRows(count: 3),
        },
      ),
    );
  }
}

enum _GoalAction { done, reactivate, archive, delete }

class _GoalMenu extends ConsumerWidget {
  const _GoalMenu(this.item);
  final GoalItem item;

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    _GoalAction action,
  ) async {
    final repo = ref.read(goalRepositoryProvider);
    final profile = ref.read(profileIdProvider);
    final freeLimit = ref
        .read(entitlementServiceProvider)
        .limit(Feature.activeGoals);
    final messenger = ScaffoldMessenger.of(context);
    final name = item.name;
    try {
      if (action == _GoalAction.delete) {
        await repo.delete(profile, item.id);
        if (!context.mounted) return;
        context.go('/goals');
        showToastWith(
          messenger,
          '$name deleted',
          actionLabel: 'Undo',
          onAction: () => runUndo(
            messenger,
            () => repo.restore(profile, item.id),
            failed: freeLimit == null
                ? "Couldn't undo. Nothing was changed."
                : "Couldn't bring it back. ${goalViolationText(GoalViolation.limitReached, freeLimit: freeLimit)}",
          ),
        );
        return;
      }
      final status = switch (action) {
        _GoalAction.done => GoalStatus.achieved,
        _GoalAction.archive => GoalStatus.archived,
        _ => GoalStatus.active,
      };
      final previous = await repo.setStatus(
        profileId: profile,
        id: item.id,
        status: status,
      );
      showToastWith(
        messenger,
        switch (status) {
          GoalStatus.achieved => '$name marked as done',
          GoalStatus.archived => '$name archived',
          GoalStatus.active => '$name is active again',
        },
        tone: status == GoalStatus.achieved
            ? ToastTone.success
            : ToastTone.info,
        actionLabel: 'Undo',
        onAction: () => runUndo(
          messenger,
          () =>
              repo.setStatus(profileId: profile, id: item.id, status: previous),
        ),
      );
    } on GoalValidationException catch (e) {
      final text = goalViolationText(e.violation, freeLimit: freeLimit);
      if (e.violation == GoalViolation.limitReached && context.mounted) {
        await showUpgradeSheet(context, reason: text); // M6.5
        return;
      }
      showToastWith(messenger, text, tone: ToastTone.problem);
    } catch (_) {
      showToastWith(
        messenger,
        "Couldn't change the goal. Nothing was changed; try again.",
        tone: ToastTone.problem,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = item.status == GoalStatus.active;
    return PopupMenuButton<_GoalAction>(
      tooltip: 'More actions',
      icon: const Icon(Symbols.more_vert_rounded),
      onSelected: (a) => _act(context, ref, a),
      itemBuilder: (_) => [
        if (active) ...[
          const PopupMenuItem(
            value: _GoalAction.done,
            child: Text('Mark as done'),
          ),
          const PopupMenuItem(
            value: _GoalAction.archive,
            child: Text('Archive'),
          ),
        ] else
          const PopupMenuItem(
            value: _GoalAction.reactivate,
            child: Text('Make active again'),
          ),
        const PopupMenuItem(value: _GoalAction.delete, child: Text('Delete')),
      ],
    );
  }
}

class _GoalDetail extends ConsumerWidget {
  const _GoalDetail(this.item);
  final GoalItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final g = item.goal;
    final p = item.progress;
    final active = item.status == GoalStatus.active;
    final percent = GoalRing.percentOf(g.saved, g.target);
    // What is saved is the hero; the split shows it against what is still
    // to go, with where the goal stands below.
    final hero = HeroStage(
      label: 'Saved',
      amount: g.saved,
      caption: 'Target ${MoneyFormatter().format(g.target)}',
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SplitBar(
            first: g.saved,
            second: p.remaining,
            firstLabel: 'Saved',
            secondLabel: 'Still to save',
            firstColor: c.savings,
          ),
          const SizedBox(height: Space.sm),
          Text(
            '$percent% saved',
            style: t.bodyMedium?.copyWith(color: c.textSecondary),
          ),
          Text(
            switch (item.status) {
              GoalStatus.achieved => 'Done',
              GoalStatus.archived => 'Archived',
              GoalStatus.active => goalStatusText(item),
            },
            style: t.bodyMedium?.copyWith(
              color: active ? _statusColor(c, item) : c.textSecondary,
              fontWeight: active && (p.overdue || p.reached)
                  ? FontWeight.w600
                  : null,
            ),
          ),
        ],
      ),
    );
    Widget fact(String label, Widget value) => MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.md,
          vertical: Space.md,
        ),
        child: Row(
          // The label's unused room goes between, not after the value.
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // The label wraps within three fifths of the row; values line up on the
            // right, amounts scaled down rather than cut at large text.
            Flexible(
              flex: 3,
              child: Text(
                label,
                style: t.bodyMedium?.copyWith(color: c.textSecondary),
              ),
            ),
            const SizedBox(width: Space.lg),
            Expanded(
              flex: 2,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: value is MoneyText
                    ? FittedBox(fit: BoxFit.scaleDown, child: value)
                    : value,
              ),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        hero,
        const SizedBox(height: Space.lg),
        if (active && p.reached) ...[
          _ReachedCard(item),
          const SizedBox(height: Space.lg),
        ],
        if (active && !item.linked) ...[
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => showGoalAmountSheet(context, goal: item),
                  icon: const Icon(Symbols.add_rounded),
                  // Half a phone wide: smaller rather than broken inside
                  // a word ("Tak / e" at 200 % text, M7.5).
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Set aside'),
                  ),
                ),
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: g.saved.isPositive
                      ? () => showGoalAmountSheet(
                          context,
                          goal: item,
                          takeBack: true,
                        )
                      : null,
                  icon: const Icon(Symbols.remove_rounded),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Take back'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.lg),
        ],
        ListGroup(
          title: 'Details',
          children: [
            fact('Still to save', MoneyText(p.remaining)),
            fact(
              'Target date',
              Text(
                g.targetOn == null ? 'None' : longDate(g.targetOn!),
                style: t.bodyMedium,
                textAlign: TextAlign.end,
              ),
            ),
            if (active && p.perMonthNeeded != null)
              fact(
                p.monthsLeft == 1
                    ? 'Needed this month'
                    : 'Needed a month (${p.monthsLeft} months)',
                MoneyText(p.perMonthNeeded!),
              ),
            fact(
              'How you save',
              Text(goalSourceText(item), textAlign: TextAlign.end),
            ),
          ],
        ),
        const SizedBox(height: Space.lg),
        if (item.linked) ...[
          // A note on the canvas, not a box: the account is where the
          // money moves.
          Padding(
            padding: const EdgeInsetsDirectional.only(start: Space.xs),
            child: Text(
              'Progress follows the balance of '
              "${g.linkedAccountName ?? 'the account'}. Record deposits "
              'there to move closer.',
              style: t.bodyMedium?.copyWith(color: c.textSecondary),
            ),
          ),
          if (g.linkedAccountId != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => context.go('/accounts/${g.linkedAccountId}'),
                child: const Text('Open account'),
              ),
            ),
        ] else
          _History(item),
      ],
    );
  }
}

/// "You reached your target" with the next step: an object in the
/// savings tint, the one accent this page earns.
class _ReachedCard extends ConsumerWidget {
  const _ReachedCard(this.item);
  final GoalItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return ObjectSurface(
      color: tintContainer(c, c.savings),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Symbols.celebration_rounded, color: c.savings),
              const SizedBox(width: Space.md),
              Expanded(
                child: Text(
                  'You reached your target. Mark it done when you have '
                  'used the money, or keep saving.',
                  style: t.bodyMedium,
                ),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: () =>
                  _GoalMenu(item)._act(context, ref, _GoalAction.done),
              child: const Text('Mark as done'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Set-asides and take-backs, newest first, as one list group.
class _History extends ConsumerWidget {
  const _History(this.item);
  final GoalItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    final history = ref.watch(goalAllocationsProvider(item.id)).value;
    Widget padded(Widget child) =>
        Padding(padding: const EdgeInsets.all(Space.md), child: child);
    return ListGroup(
      title: 'History',
      children: switch (history) {
        null => [padded(const SkeletonRows(count: 2))],
        [] => [
          padded(
            Text(
              'Nothing set aside yet.',
              style: t.bodyMedium?.copyWith(color: c.textSecondary),
            ),
          ),
        ],
        final rows => [
          for (final x in rows)
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.md,
                  vertical: Space.sm,
                ),
                // The amount goes under the words when it does not fit
                // beside them (200 % text on a narrow phone, M7.5).
                child: TrailingRow(
                  leading: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        x.amount.isNegative ? 'Taken back' : 'Set aside',
                        style: t.bodyLarge,
                      ),
                      Text(
                        [dayLabel(x.occurredOn, today), ?x.note].join(' · '),
                        style: t.bodySmall?.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                  trailing: MoneyText(
                    x.amount.abs,
                    role: x.amount.isNegative
                        ? MoneyRole.expense
                        : MoneyRole.income,
                  ),
                ),
              ),
            ),
        ],
      },
    );
  }
}
