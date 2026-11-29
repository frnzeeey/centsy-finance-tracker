import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/view_models.dart';
import '../../shared/presentation/widgets.dart';
import 'budget_limit_sheet.dart';

/// Monthly budgets: month switcher, totals, one bar per limited category.
/// Tap a category to change or remove its limit.
class BudgetsScreen extends ConsumerStatefulWidget {
  const BudgetsScreen({super.key});

  @override
  ConsumerState<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends ConsumerState<BudgetsScreen> {
  late int _year = ref.read(todayProvider).year;
  late int _month = ref.read(todayProvider).month;

  void _shift(int delta) => setState(() {
    final (y, m) = shiftMonth(_year, _month, delta);
    _year = y;
    _month = m;
  });

  @override
  Widget build(BuildContext context) {
    final month = ref.watch(budgetMonthProvider((_year, _month)));
    return Scaffold(
      appBar: AppBar(title: const Text('Budgets')),
      body: PageBody(
        maxWidth: 1200,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MonthSwitcher(year: _year, month: _month, onShift: _shift),
            const SizedBox(height: Space.md),
            month.when(
              skipLoadingOnReload: true,
              data: _MonthBody.new,
              loading: () => const SkeletonRows(count: 4),
              error: (_, _) => ErrorState(
                title: "Couldn't load your budget",
                message: 'Your data is safe. Try again.',
                onRetry: () =>
                    ref.invalidate(budgetMonthProvider((_year, _month))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthBody extends StatelessWidget {
  const _MonthBody(this.vm);
  final BudgetsViewModel vm;

  @override
  Widget build(BuildContext context) {
    if (!vm.hasBudget) {
      return SectionCard(
        child: EmptyState(
          icon: Symbols.pie_chart_rounded,
          title: 'Plan your month',
          message:
              'Set a monthly limit for the categories you want to watch. '
              'Everything you record counts, refunds included.',
          action: FilledButton(
            onPressed: () => showBudgetLimitSheet(context, vm: vm),
            child: const Text('Set a limit'),
          ),
        ),
      );
    }
    if (vm.beforeStart) {
      return SectionCard(
        child: EmptyState(
          icon: Symbols.event_busy_rounded,
          title: 'No budget for ${monthLabel(vm.year, vm.month)}',
          message:
              'Your budget starts in '
              '${monthLabel(vm.startsOn!.year, vm.startsOn!.month)}.',
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final summary = _BudgetSummary(vm);
        final categories = _BudgetCategories(vm);
        // Two columns need room for their text: at large text sizes the
        // breakpoint grows with it, so figures never squeeze (found when
        // the v2 sidebar left 14 px more room at 200 % text).
        final textFactor = MediaQuery.textScalerOf(context).scale(14) / 14;
        if (box.maxWidth < 900 * textFactor) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              summary,
              const SizedBox(height: Space.xl),
              categories,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: summary),
            const SizedBox(width: Space.xl),
            Expanded(flex: 3, child: categories),
          ],
        );
      },
    );
  }
}

/// The month as a whole (redesign v2): what is left is the hero figure
/// (red, as "Over budget", once spending passes the limits); the ring,
/// what was budgeted and spent, and how many categories are in each band
/// support it below the hairline.
class _BudgetSummary extends StatelessWidget {
  const _BudgetSummary(this.vm);
  final BudgetsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final left = vm.totalLimit - vm.totalSpent;
    final over = left.isNegative;
    Widget stat(String label, Money value, MoneyRole role) => MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.xs),
        // Label above amount, so both fit beside the ring on a phone.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: t.bodyMedium?.copyWith(color: c.textSecondary)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: MoneyText(
                value,
                size: MoneySize.title,
                role: role,
                animate: true,
              ),
            ),
          ],
        ),
      ),
    );
    final stats = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        stat('Budgeted', vm.totalLimit, MoneyRole.balance),
        stat('Spent', vm.totalSpent, MoneyRole.expense),
      ],
    );
    return HeroStage(
      label: over ? 'Over budget' : 'Left to spend',
      amount: left.abs,
      role: over ? MoneyRole.problem : MoneyRole.balance,
      caption:
          'In ${monthLabel(vm.year, vm.month)}, across '
          '${vm.lines.length} '
          '${vm.lines.length == 1 ? 'category' : 'categories'}',
      footer: LayoutBuilder(
        builder: (context, box) {
          final ring = BudgetRing(
            spent: vm.totalSpent,
            limit: vm.totalLimit,
            size: 96,
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Side by side when the figures keep room for themselves
              // beside the ring and its gap.
              if (box.maxWidth - 96 - Space.lg < 140 * textGrowth(context)) ...[
                Center(child: ring),
                const SizedBox(height: Space.md),
                stats,
              ] else
                Row(
                  children: [
                    ring,
                    const SizedBox(width: Space.lg),
                    Expanded(child: stats),
                  ],
                ),
              const SizedBox(height: Space.md),
              _StatusCounts(vm.lines),
            ],
          );
        },
      ),
    );
  }
}

/// "1 over · 1 close to limit · 3 on track", each with its icon.
class _StatusCounts extends StatelessWidget {
  const _StatusCounts(this.lines);
  final List<BudgetLine> lines;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final counts = <BudgetStatus, int>{};
    for (final l in lines) {
      counts[l.status] = (counts[l.status] ?? 0) + 1;
    }
    return Wrap(
      spacing: Space.sm,
      runSpacing: Space.sm,
      children: [
        for (final s in [
          BudgetStatus.over,
          BudgetStatus.nearLimit,
          BudgetStatus.onTrack,
        ])
          if ((counts[s] ?? 0) > 0)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.sm,
                vertical: Space.xs,
              ),
              decoration: BoxDecoration(
                color: tintContainer(c, budgetStatusColor(c, s)),
                borderRadius: Radii.smAll,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    switch (s) {
                      BudgetStatus.over => Symbols.error_rounded,
                      BudgetStatus.nearLimit => Symbols.warning_rounded,
                      BudgetStatus.onTrack => Symbols.check_circle_rounded,
                    },
                    size: IconSizes.sm,
                    color: budgetStatusColor(c, s),
                  ),
                  const SizedBox(width: Space.xs),
                  Text(
                    '${counts[s]} ${switch (s) {
                      BudgetStatus.over => 'over',
                      BudgetStatus.nearLimit => 'close to limit',
                      BudgetStatus.onTrack => 'on track',
                    }}',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

/// One list group of limits (redesign v2): each category's icon and bar,
/// separated by hairlines under the text. Tap one to change or remove it.
class _BudgetCategories extends ConsumerWidget {
  const _BudgetCategories(this.vm);
  final BudgetsViewModel vm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final choices =
        ref.watch(categoryChoicesProvider(CategoryKind.expense)).value ??
        const [];
    final limited = {for (final l in vm.lines) l.categoryId};
    final canAdd = choices.any((ch) => !limited.contains(ch.id));
    return ListGroup(
      title: 'Categories',
      trailing: canAdd
          ? TextButton.icon(
              onPressed: () => showBudgetLimitSheet(context, vm: vm),
              icon: const Icon(Symbols.add_rounded),
              label: const Text('Add limit'),
            )
          : null,
      dividerIndent: ListGroup.iconRowIndent,
      children: [
        for (final l in vm.lines)
          Semantics(
            button: true,
            hint: 'Change or remove the limit',
            child: InkWell(
              borderRadius: Radii.mdAll,
              onTap: () => showBudgetLimitSheet(context, vm: vm, line: l),
              child: Padding(
                padding: const EdgeInsets.all(Space.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CategoryIcon(categoryIcon(l.icon)),
                    const SizedBox(width: Space.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          BudgetProgressBar(
                            label: l.category,
                            spent: l.spent,
                            limit: l.limit,
                          ),
                          if (l.otherCurrencies.isNotEmpty) ...[
                            const SizedBox(height: Space.xs),
                            Text(
                              'Also spent '
                              '${l.otherCurrencies.map(MoneyFormatter().format).join(', ')}'
                              ' (other currency, not counted)',
                              style: t.bodySmall?.copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                          ],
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
