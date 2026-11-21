import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../entitlements/entitlement_service.dart';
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
      return SectionCard(
        child: EmptyState(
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

class _GoalCard extends StatelessWidget {
  const _GoalCard(this.item);
  final GoalItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final g = item.goal;
    return SectionCard(
      padding: EdgeInsets.zero,
      child: Semantics(
        button: true,
        hint: 'Open goal',
        child: InkWell(
          borderRadius: Radii.lgAll,
          onTap: () => context.go('/goals/${g.id}'),
          child: Padding(
            padding: const EdgeInsets.all(Space.lg),
            child: Row(
              children: [
                GoalRing(saved: g.saved, target: g.target, size: 80),
                const SizedBox(width: Space.lg),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        g.name,
                        style: t.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: Space.xs),
                      _SavedOfTarget(item),
                      const SizedBox(height: Space.xs),
                      Text(
                        goalStatusText(item),
                        style: t.bodySmall?.copyWith(
                          color: item.progress.overdue
                              ? c.error
                              : item.progress.reached
                              ? c.savings
                              : c.textSecondary,
                          fontWeight: item.progress.reached
                              ? FontWeight.w600
                              : null,
                        ),
                      ),
                      Text(
                        goalSourceText(item),
                        style: t.bodySmall?.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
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

/// Goals marked done or archived: compact rows.
class _GoalList extends StatelessWidget {
  const _GoalList({required this.title, required this.items});
  final String title;
  final List<GoalItem> items;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return SectionCard(
      title: title,
      child: Column(
        children: [
          for (final item in items)
            Semantics(
              button: true,
              hint: 'Open goal',
              child: InkWell(
                borderRadius: Radii.mdAll,
                onTap: () => context.go('/goals/${item.id}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.sm),
                  child: Row(
                    children: [
                      GoalRing(
                        saved: item.goal.saved,
                        target: item.goal.target,
                        size: 48,
                      ),
                      const SizedBox(width: Space.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.name, style: t.bodyLarge),
                            _SavedOfTarget(item, size: MoneySize.small),
                            Text(
                              goalSourceText(item),
                              style: t.bodySmall?.copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One goal: ring and figures, set aside / take back (or the account it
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
          (AsyncData(), null) => const SectionCard(
            child: EmptyState(
              icon: Symbols.savings_rounded,
              title: 'Goal not found',
              message: 'It may have been deleted.',
            ),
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
      showToastWith(
        messenger,
        goalViolationText(e.violation, freeLimit: freeLimit),
        tone: ToastTone.problem,
      );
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
    final header = Container(
      padding: const EdgeInsets.all(Space.xl),
      decoration: BoxDecoration(
        color: tintContainer(c, c.savings),
        borderRadius: Radii.lgAll,
      ),
      child: Column(
        children: [
          GoalRing(saved: g.saved, target: g.target, size: 128),
          const SizedBox(height: Space.lg),
          _SavedOfTarget(item, size: MoneySize.title),
          const SizedBox(height: Space.xs),
          Text(
            switch (item.status) {
              GoalStatus.achieved => 'Done',
              GoalStatus.archived => 'Archived',
              GoalStatus.active => goalStatusText(item),
            },
            textAlign: TextAlign.center,
            style: t.bodyMedium?.copyWith(
              color: active && p.overdue ? c.error : c.textSecondary,
            ),
          ),
        ],
      ),
    );
    Widget fact(String label, Widget value) => MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: t.bodyMedium?.copyWith(color: c.textSecondary),
              ),
            ),
            value,
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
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
                  label: const Text('Set aside'),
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
                  label: const Text('Take back'),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.lg),
        ],
        SectionCard(
          title: 'Details',
          child: Column(
            children: [
              fact('Still to save', MoneyText(p.remaining)),
              fact(
                'Target date',
                Text(
                  g.targetOn == null ? 'None' : longDate(g.targetOn!),
                  style: t.bodyMedium,
                ),
              ),
              if (active && p.perMonthNeeded != null)
                fact(
                  p.monthsLeft == 1
                      ? 'Needed this month'
                      : 'Needed a month (${p.monthsLeft} months)',
                  MoneyText(p.perMonthNeeded!),
                ),
              fact('How you save', Text(goalSourceText(item))),
            ],
          ),
        ),
        const SizedBox(height: Space.lg),
        if (item.linked)
          SectionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Progress follows the balance of '
                  "${g.linkedAccountName ?? 'the account'}. Record deposits "
                  'there to move closer.',
                  style: t.bodyMedium,
                ),
                if (g.linkedAccountId != null) ...[
                  const SizedBox(height: Space.sm),
                  TextButton(
                    onPressed: () =>
                        context.go('/accounts/${g.linkedAccountId}'),
                    child: const Text('Open account'),
                  ),
                ],
              ],
            ),
          )
        else
          _History(item),
      ],
    );
  }
}

/// "You reached your target" with the next step.
class _ReachedCard extends ConsumerWidget {
  const _ReachedCard(this.item);
  final GoalItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return SectionCard(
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

/// Set-asides and take-backs, newest first.
class _History extends ConsumerWidget {
  const _History(this.item);
  final GoalItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    final history = ref.watch(goalAllocationsProvider(item.id)).value;
    return SectionCard(
      title: 'History',
      child: switch (history) {
        null => const SkeletonRows(count: 2),
        [] => Text(
          'Nothing set aside yet.',
          style: t.bodyMedium?.copyWith(color: c.textSecondary),
        ),
        final rows => Column(
          children: [
            for (final x in rows)
              MergeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Space.sm),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              x.amount.isNegative ? 'Taken back' : 'Set aside',
                              style: t.bodyLarge,
                            ),
                            Text(
                              [
                                dayLabel(x.occurredOn, today),
                                ?x.note,
                              ].join(' · '),
                              style: t.bodySmall?.copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      MoneyText(
                        x.amount.abs,
                        role: x.amount.isNegative
                            ? MoneyRole.expense
                            : MoneyRole.income,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      },
    );
  }
}
