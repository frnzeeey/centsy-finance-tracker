import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../shared/presentation/account_style.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/widgets.dart';
import '../data/debt_repository.dart';
import 'debt_form_screen.dart';
import 'debt_sheets.dart';
import 'debt_view_model.dart';

/// The Accounts screen's debts: what people owe you and what you owe,
/// each with how much is paid back. Tap one for its details.
class DebtsSection extends StatelessWidget {
  const DebtsSection(this.vm, {super.key});
  final DebtsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final newButton = OutlinedButton.icon(
      onPressed: () => context.push(newDebtPath),
      icon: const Icon(Symbols.add_rounded),
      label: const Text('New debt'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: Text('Debts', style: t.titleMedium)),
        Text('Money lent to people and borrowed from them', style: t.bodySmall),
        const SizedBox(height: Space.md),
        if (vm.isEmpty) ...[
          Text(
            'Track who owes you and who you owe, with every payment and '
            'interest. Debts never count as spending or income.',
            style: t.bodyMedium?.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: Space.md),
          Align(alignment: AlignmentDirectional.centerStart, child: newButton),
        ] else ...[
          if (vm.owedToMe.isNotEmpty)
            _DebtGroup(
              title: 'Owed to you',
              totals: vm.owedToMeTotals,
              items: vm.owedToMe,
            ),
          if (vm.owedToMe.isNotEmpty && vm.iOwe.isNotEmpty)
            const SizedBox(height: Space.lg),
          if (vm.iOwe.isNotEmpty)
            _DebtGroup(title: 'You owe', totals: vm.iOweTotals, items: vm.iOwe),
          const SizedBox(height: Space.md),
          Align(alignment: AlignmentDirectional.centerStart, child: newButton),
        ],
      ],
    );
  }
}

class _DebtGroup extends StatelessWidget {
  const _DebtGroup({
    required this.title,
    required this.totals,
    required this.items,
  });

  final String title;
  final List<Money> totals;
  final List<DebtItem> items;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: t.labelLarge)),
            Wrap(
              spacing: Space.sm,
              children: [for (final m in totals) MoneyText(m)],
            ),
          ],
        ),
        const SizedBox(height: Space.sm),
        LayoutBuilder(
          builder: (context, box) {
            final minWidth = 280 * textGrowth(context);
            final cols = (box.maxWidth / minWidth).floor().clamp(1, 3);
            final width = (box.maxWidth - Space.md * (cols - 1)) / cols;
            return Wrap(
              spacing: Space.md,
              runSpacing: Space.md,
              children: [
                for (final i in items)
                  SizedBox(width: width, child: DebtCard(i)),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// A debt at a glance: who, what is still owed, how much is paid back
/// and when it is due.
class DebtCard extends ConsumerWidget {
  const DebtCard(this.item, {super.key});
  final DebtItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final p = item.progress;
    final kind = item.direction.accountKind;
    final tint = accountKindTint(c, kind);
    return SectionCard(
      padding: EdgeInsets.zero,
      child: Semantics(
        button: true,
        hint: 'Open debt',
        child: InkWell(
          borderRadius: Radii.lgAll,
          onTap: () => context.go('/accounts/${item.accountId}'),
          child: Padding(
            padding: const EdgeInsets.all(Space.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    CategoryIcon(accountKindIcon(kind), tint: tint),
                    const SizedBox(width: Space.md),
                    Expanded(
                      child: Text(
                        item.name,
                        style: t.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: Space.sm),
                    MoneyText(
                      p.overpaid ?? p.outstanding,
                      role: p.settled ? MoneyRole.muted : MoneyRole.balance,
                    ),
                  ],
                ),
                const SizedBox(height: Space.md),
                DebtProgressBar(item),
                const SizedBox(height: Space.sm),
                Text(
                  debtStatusText(item, ref.watch(todayProvider)),
                  style: t.bodySmall?.copyWith(
                    color: p.overdue ? c.error : c.textSecondary,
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

/// How much of a debt is paid back, as a bar.
class DebtProgressBar extends StatelessWidget {
  const DebtProgressBar(this.item, {super.key});
  final DebtItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final p = item.progress;
    final percent = p.paidBasisPoints ~/ 100;
    return Semantics(
      label: 'Paid back: $percent percent',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: Radii.smAll,
        child: LinearProgressIndicator(
          value: p.paidBasisPoints / 10000,
          minHeight: 8,
          color: p.overdue ? c.error : c.savings,
          backgroundColor: c.surfaceMuted,
        ),
      ),
    );
  }
}

enum _DebtAction { edit, archive, unarchive, delete }

/// One debt (the page of the account that holds it): what is still owed,
/// how much is paid back, record a payment or lend/borrow more, the
/// details and its history.
class DebtDetailScreen extends ConsumerWidget {
  const DebtDetailScreen(this.item, {super.key});
  final DebtItem item;

  Future<void> _archive(
    BuildContext context,
    WidgetRef ref, {
    required bool archived,
  }) async {
    final service = ref.read(debtServiceProvider);
    final profile = ref.read(profileIdProvider);
    final messenger = ScaffoldMessenger.of(context);
    final name = item.name;
    try {
      await service.setArchived(profile, item.id, archived: archived);
      showToastWith(
        messenger,
        archived ? 'Debt with $name archived' : 'Debt with $name is back',
        tone: archived ? ToastTone.success : ToastTone.info,
        actionLabel: 'Undo',
        onAction: () =>
            service.setArchived(profile, item.id, archived: !archived),
      );
    } catch (_) {
      showToastWith(
        messenger,
        "Couldn't change the debt. Nothing was changed; try again.",
        tone: ToastTone.problem,
      );
    }
  }

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    _DebtAction action,
  ) async {
    switch (action) {
      case _DebtAction.edit:
        await context.push(editDebtPath(item.id));
      case _DebtAction.archive || _DebtAction.unarchive:
        await _archive(context, ref, archived: action == _DebtAction.archive);
      case _DebtAction.delete:
        await _delete(context, ref);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final service = ref.read(debtServiceProvider);
    final profile = ref.read(profileIdProvider);
    final name = item.name;
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (d) => GlassDialog(
        title: 'Delete the debt with $name?',
        message: 'This cannot be undone.',
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false) || !context.mounted) return;
    try {
      await service.delete(profile, item.id);
      if (!context.mounted) return;
      context.go('/accounts');
      showToast(context, 'Debt with $name deleted');
    } on DebtValidationException catch (e) {
      if (!context.mounted) return;
      if (e.violation != DebtViolation.inUse) {
        showToast(
          context,
          debtViolationText(e.violation),
          tone: ToastTone.problem,
        );
        return;
      }
      final archive = await showGlassDialog<bool>(
        context: context,
        builder: (d) => GlassDialog(
          title: 'This debt has history',
          message: debtViolationText(DebtViolation.inUse),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Cancel'),
            ),
            if (!item.isArchived)
              FilledButton(
                onPressed: () => Navigator.pop(d, true),
                child: const Text('Archive'),
              ),
          ],
        ),
      );
      if ((archive ?? false) && context.mounted) {
        await _archive(context, ref, archived: true);
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final f = MoneyFormatter();
    final today = ref.watch(todayProvider);
    final d = item.debt;
    final p = item.progress;
    final owedToMe = item.direction == DebtDirection.owedToMe;
    final kind = item.direction.accountKind;
    final tint = accountKindTint(c, kind);

    final header = Container(
      padding: const EdgeInsets.all(Space.xl),
      decoration: BoxDecoration(
        color: tintContainer(c, tint),
        borderRadius: Radii.lgAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(accountKindIcon(kind), size: IconSizes.md, color: tint),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Text(
                  [
                    debtDirectionLabel(item.direction),
                    if (item.isArchived) 'Archived',
                  ].join(' · '),
                  style: t.labelLarge?.copyWith(color: c.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.lg),
          Text(
            p.overpaid != null ? 'Overpaid' : 'Still owed',
            style: t.labelLarge,
          ),
          MoneyText(p.overpaid ?? p.outstanding, size: MoneySize.display),
          const SizedBox(height: Space.lg),
          DebtProgressBar(item),
          const SizedBox(height: Space.sm),
          Text(
            '${f.format(p.repaid)} of ${f.format(p.principal)} paid back',
            style: t.bodyMedium,
          ),
          Text(
            debtStatusText(item, today),
            style: t.bodyMedium?.copyWith(
              color: p.overdue ? c.error : c.textSecondary,
            ),
          ),
        ],
      ),
    );

    final actions = Wrap(
      spacing: Space.sm,
      runSpacing: Space.sm,
      children: [
        FilledButton.icon(
          onPressed: () => showDebtPaymentSheet(context, item: item),
          icon: const Icon(Symbols.payments_rounded),
          label: Text(owedToMe ? 'Record money received' : 'Record payment'),
        ),
        OutlinedButton.icon(
          onPressed: () => showDebtMoreSheet(context, item: item),
          icon: const Icon(Symbols.add_rounded),
          label: Text(owedToMe ? 'Lend more' : 'Borrow more'),
        ),
      ],
    );

    Widget fact(String label, Widget value) => MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: t.bodyMedium?.copyWith(color: c.textSecondary),
              ),
            ),
            const SizedBox(width: Space.md),
            value,
          ],
        ),
      ),
    );

    final details = SectionCard(
      title: 'Details',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          fact(owedToMe ? 'Lent' : 'Borrowed', MoneyText(p.principal)),
          fact(owedToMe ? 'Received back' : 'Paid back', MoneyText(p.repaid)),
          fact(
            owedToMe ? 'Interest received' : 'Interest paid',
            MoneyText(p.interest, role: MoneyRole.muted),
          ),
          fact(
            'Yearly interest rate',
            Text(
              d.interestRateBps == null
                  ? 'None'
                  : '${formatRatePercent(d.interestRateBps!)} %',
              style: t.bodyMedium,
            ),
          ),
          fact(
            'Due date',
            Text(
              d.dueOn == null ? 'None' : longDate(d.dueOn!),
              style: t.bodyMedium,
            ),
          ),
          // Notes can be long: a paragraph of their own.
          if (d.notes != null) ...[
            const SizedBox(height: Space.sm),
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Notes',
                    style: t.bodyMedium?.copyWith(color: c.textSecondary),
                  ),
                  const SizedBox(height: Space.xs),
                  Text(d.notes!, style: t.bodyMedium),
                ],
              ),
            ),
          ],
        ],
      ),
    );

    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const SizedBox(height: Space.md),
        if (!item.isArchived) actions,
        if ((p.settled || p.overpaid != null) && !item.isArchived) ...[
          const SizedBox(height: Space.lg),
          _SettledCard(
            item,
            onArchive: () => _archive(context, ref, archived: true),
          ),
        ],
        const SizedBox(height: Space.lg),
        details,
      ],
    );

    final history = _DebtHistory(item);

    return Scaffold(
      appBar: AppBar(
        title: Text(item.name),
        actions: [
          IconButton(
            onPressed: () => context.push(editDebtPath(item.id)),
            icon: const Icon(Symbols.edit_rounded),
            tooltip: 'Edit debt',
          ),
          PopupMenuButton<_DebtAction>(
            tooltip: 'Debt actions',
            icon: const Icon(Symbols.more_vert_rounded),
            onSelected: (a) => _act(context, ref, a),
            itemBuilder: (_) => [
              if (item.isArchived)
                const PopupMenuItem(
                  value: _DebtAction.unarchive,
                  child: Text('Unarchive'),
                )
              else
                const PopupMenuItem(
                  value: _DebtAction.archive,
                  child: Text('Archive'),
                ),
              const PopupMenuItem(
                value: _DebtAction.delete,
                child: Text('Delete'),
              ),
            ],
          ),
        ],
      ),
      body: PageBody(
        child: LayoutBuilder(
          builder: (context, box) {
            if (box.maxWidth < 900) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  summary,
                  const SizedBox(height: Space.xl),
                  history,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 2, child: summary),
                const SizedBox(width: Space.xl),
                Expanded(flex: 3, child: history),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// "Paid back" (or overpaid) with the next step: archive it.
class _SettledCard extends StatelessWidget {
  const _SettledCard(this.item, {required this.onArchive});
  final DebtItem item;
  final VoidCallback onArchive;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final over = item.progress.overpaid;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                over == null
                    ? Symbols.check_circle_rounded
                    : Symbols.warning_rounded,
                color: over == null ? c.savings : c.warning,
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: Text(
                  over == null
                      ? 'All paid back. Archive the debt to file it away; '
                            'its history is kept.'
                      : '${MoneyFormatter().format(over)} more was paid back '
                            'than was owed. Edit a payment if that was a '
                            'mistake, or archive the debt once it is sorted '
                            'out.',
                  style: t.bodyMedium,
                ),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: onArchive,
              child: const Text('Archive'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Everything that changed the debt, newest first, with what was owed
/// after each. Payments open for editing.
class _DebtHistory extends ConsumerWidget {
  const _DebtHistory(this.item);
  final DebtItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final f = MoneyFormatter();
    final today = ref.watch(todayProvider);
    final rows = ref.watch(debtHistoryProvider(item.accountId)).value;
    return SectionCard(
      title: 'History',
      child: switch (rows) {
        null => const SkeletonRows(count: 2),
        [] => Text(
          'Nothing recorded yet.',
          style: t.bodyMedium?.copyWith(color: c.textSecondary),
        ),
        final rows => Column(
          children: [
            for (final r in rows)
              Semantics(
                button: r.kind == DebtEventKind.payment,
                hint: r.kind == DebtEventKind.payment ? 'Edit payment' : null,
                child: InkWell(
                  borderRadius: Radii.mdAll,
                  onTap: r.kind == DebtEventKind.payment
                      ? () => editDebtPayment(
                          context,
                          ref,
                          item: item,
                          transactionId: r.transactionId,
                        )
                      : null,
                  child: MergeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: Space.sm,
                        horizontal: Space.xs,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(r.label, style: t.bodyLarge),
                                Text(
                                  [
                                    dayLabel(r.occurredOn, today),
                                    ?r.accountName,
                                    if (r.interest != null)
                                      '+ ${f.format(r.interest!)} interest',
                                    ?r.memo,
                                  ].join(' · '),
                                  style: t.bodySmall?.copyWith(
                                    color: c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: Space.md),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              // The label says which way it went; colour
                              // stays neutral (paying back is not income).
                              MoneyText(r.amount),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('owed ', style: t.bodySmall),
                                  MoneyText(
                                    r.owedAfter,
                                    size: MoneySize.small,
                                    role: MoneyRole.muted,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      },
    );
  }
}
