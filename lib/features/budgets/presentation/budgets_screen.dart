import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../shared/presentation/providers.dart';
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
    final left = vm.totalLimit - vm.totalSpent;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Budgets'),
        actions: const [SampleDataTag()],
      ),
      body: PageBody(
        maxWidth: 900,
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
            else ...[
              SectionCard(
                child: StatGroup(
                  items: [
                    StatItem('Budgeted', vm.totalLimit),
                    StatItem('Spent', vm.totalSpent, role: MoneyRole.expense),
                    StatItem(
                      left.isNegative ? 'Over' : 'Left',
                      left.abs,
                      role: left.isNegative
                          ? MoneyRole.problem
                          : MoneyRole.balance,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.lg),
              SectionCard(
                title: 'Categories',
                child: Column(
                  children: [
                    for (final (i, l) in vm.lines.indexed) ...[
                      if (i > 0) const SizedBox(height: Space.lg),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(
                              top: 2,
                              right: Space.md,
                            ),
                            child: Icon(
                              categoryIcon(l.icon),
                              size: 20,
                              color: context.centsy.textSecondary,
                            ),
                          ),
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
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Moves (year, month) by [delta] months, across year boundaries.
(int, int) shiftMonth(int year, int month, int delta) {
  final total = year * 12 + (month - 1) + delta;
  return (total ~/ 12, total % 12 + 1);
}
