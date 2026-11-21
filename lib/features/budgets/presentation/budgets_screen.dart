import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/view_models.dart';
import '../../shared/presentation/widgets.dart';

/// Monthly budgets: month switcher, totals, one bar per category.
class BudgetsScreen extends ConsumerStatefulWidget {
  const BudgetsScreen({super.key});

  @override
  ConsumerState<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends ConsumerState<BudgetsScreen> {
  late int _year = ref.read(dashboardProvider).today.year;
  late int _month = ref.read(dashboardProvider).today.month;

  void _shift(int delta) => setState(() {
    final (y, m) = shiftMonth(_year, _month, delta);
    _year = y;
    _month = m;
  });

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(budgetsProvider((_year, _month)));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Budgets'),
        actions: const [SampleDataTag()],
      ),
      body: PageBody(
        maxWidth: 1200,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: () => _shift(-1),
                  icon: const Icon(Symbols.chevron_left_rounded),
                  tooltip: 'Previous month',
                ),
                SizedBox(
                  width: 180,
                  child: Text(
                    monthLabel(_year, _month),
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                ),
                IconButton(
                  onPressed: () => _shift(1),
                  icon: const Icon(Symbols.chevron_right_rounded),
                  tooltip: 'Next month',
                ),
              ],
            ),
            const SizedBox(height: Space.md),
            if (vm.lines.isEmpty)
              SectionCard(
                child: EmptyState(
                  icon: Symbols.pie_chart_rounded,
                  title: 'No budget for ${monthLabel(_year, _month)}',
                  message:
                      'Set limits per category to see how your month is going.',
                  action: FilledButton(
                    onPressed: () =>
                        showPrototypeNotice(context, 'Creating budgets'),
                    child: const Text('Create budget'),
                  ),
                ),
              )
            else
              LayoutBuilder(
                builder: (context, box) {
                  final summary = _BudgetSummary(vm);
                  final categories = _BudgetCategories(vm.lines);
                  if (box.maxWidth < 900) {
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
              ),
          ],
        ),
      ),
    );
  }
}

/// The month as a whole: ring, totals and how many categories are in
/// each band.
class _BudgetSummary extends StatelessWidget {
  const _BudgetSummary(this.vm);
  final BudgetsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final left = vm.totalLimit - vm.totalSpent;
    Widget stat(String label, Money value, MoneyRole role) => Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: t.bodyMedium?.copyWith(color: c.textSecondary),
            ),
          ),
          MoneyText(value, size: MoneySize.title, role: role, animate: true),
        ],
      ),
    );
    final stats = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        stat('Budgeted', vm.totalLimit, MoneyRole.balance),
        stat('Spent', vm.totalSpent, MoneyRole.expense),
        stat(
          left.isNegative ? 'Over' : 'Left',
          left.abs,
          left.isNegative ? MoneyRole.problem : MoneyRole.balance,
        ),
      ],
    );
    return SectionCard(
      child: LayoutBuilder(
        builder: (context, box) {
          final ring = BudgetRing(spent: vm.totalSpent, limit: vm.totalLimit);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (box.maxWidth < 340) ...[
                Center(child: ring),
                const SizedBox(height: Space.lg),
                stats,
              ] else
                Row(
                  children: [
                    ring,
                    const SizedBox(width: Space.xl),
                    Expanded(child: stats),
                  ],
                ),
              const SizedBox(height: Space.lg),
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
      final s = budgetStatus(budgetPercent(l.spent, l.limit));
      counts[s] = (counts[s] ?? 0) + 1;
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

class _BudgetCategories extends StatelessWidget {
  const _BudgetCategories(this.lines);
  final List<BudgetLine> lines;

  @override
  Widget build(BuildContext context) => SectionCard(
    title: 'Categories',
    child: Column(
      children: [
        for (final (i, l) in lines.indexed) ...[
          if (i > 0) const SizedBox(height: Space.lg),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CategoryIcon(categoryIcon(l.icon)),
              const SizedBox(width: Space.md),
              Expanded(
                child: BudgetProgressBar(
                  label: l.category,
                  spent: l.spent,
                  limit: l.limit,
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

/// Moves (year, month) by [delta] months, across year boundaries.
(int, int) shiftMonth(int year, int month, int delta) {
  final total = year * 12 + (month - 1) + delta;
  return (total ~/ 12, total % 12 + 1);
}
