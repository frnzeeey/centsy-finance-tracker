import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../app/destinations.dart';
import '../../../design_system/design_system.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/widgets.dart';
import 'analytics_view_model.dart';

/// Analytics (M3.7, Free tier): the monthly report. A month's income,
/// spending and cash flow, how it compares with the month before, the
/// last six months, and where the money went and came from.
class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  late int _year = ref.read(todayProvider).year;
  late int _month = ref.read(todayProvider).month;

  void _shift(int delta) {
    if (delta == 0) return;
    setState(() {
      final (y, m) = shiftMonth(_year, _month, delta);
      _year = y;
      _month = m;
    });
  }

  @override
  Widget build(BuildContext context) {
    final report = ref.watch(analyticsMonthProvider((_year, _month)));
    return Scaffold(
      appBar: AppBar(title: const Text('Analytics')),
      body: PageBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MonthSwitcher(year: _year, month: _month, onShift: _shift),
            const SizedBox(height: Space.md),
            report.when(
              skipLoadingOnReload: true,
              data: (vm) => _ReportBody(vm, onShift: _shift),
              loading: () => const SkeletonRows(count: 4),
              error: (_, _) => ErrorState(
                title: "Couldn't load your report",
                message: 'Your data is safe. Try again.',
                onRetry: () =>
                    ref.invalidate(analyticsMonthProvider((_year, _month))),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody(this.vm, {required this.onShift});
  final AnalyticsViewModel vm;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    if (vm.isBlank) {
      return SectionCard(
        child: EmptyState(
          icon: Symbols.insights_rounded,
          title: 'Your monthly report',
          message:
              'Record what comes in and what you spend. This page then '
              'shows where your money went each month and how months '
              'compare.',
          action: FilledButton(
            onPressed: () => context.push(addTransactionPath),
            child: const Text('Add a transaction'),
          ),
        ),
      );
    }
    final summary = _SummaryCard(vm);
    final trend = _TrendCard(vm, onShift: onShift);
    final spending = _CategoriesCard(
      title: 'Where it went',
      lines: vm.spending,
      total: 'spending',
      empty: vm.isFuture
          ? 'Nothing planned yet.'
          : 'Nothing spent in ${monthName(vm.month)}.',
      barColor: (c) => c.primary,
      previousMonth: vm.previous?.month,
      partial: vm.isCurrentMonth,
    );
    final income = _CategoriesCard(
      title: 'Where it came from',
      lines: vm.income,
      total: 'income',
      empty: vm.isFuture
          ? 'Nothing expected yet.'
          : 'Nothing came in during ${monthName(vm.month)}.',
      barColor: (c) => c.success,
      previousMonth: vm.previous?.month,
      partial: vm.isCurrentMonth,
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 900) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              summary,
              const SizedBox(height: Space.xl),
              trend,
              const SizedBox(height: Space.xl),
              spending,
              const SizedBox(height: Space.xl),
              income,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  summary,
                  const SizedBox(height: Space.xl),
                  trend,
                ],
              ),
            ),
            const SizedBox(width: Space.xl),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  spending,
                  const SizedBox(height: Space.xl),
                  income,
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Money in, spent, the cash flow, and the month in a few sentences.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard(this.vm);
  final AnalyticsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final net = vm.current.net;
    final overspent = net.isNegative;
    final average = vm.report.dailyAverageSpending;
    final days = vm.report.daysCounted;
    final monthOver =
        days == CalendarDate.daysInMonth(vm.year, vm.month) || days == 0;

    Widget fact(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: Space.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Icon(icon, size: IconSizes.sm, color: c.textSecondary),
          ),
          const SizedBox(width: Space.sm),
          Expanded(child: Text(text, style: t.bodyMedium)),
        ],
      ),
    );

    return SectionCard(
      title: 'Summary',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatGroup(
            items: [
              StatItem('Money in', vm.current.income, role: MoneyRole.income),
              StatItem('Spent', vm.current.expenses, role: MoneyRole.expense),
            ],
          ),
          const SizedBox(height: Space.md),
          // The month's result, said in words as well as colour.
          MergeSemantics(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.md,
                vertical: Space.sm,
              ),
              decoration: BoxDecoration(
                color: c.surfaceMuted,
                borderRadius: Radii.smAll,
              ),
              child: Row(
                children: [
                  Icon(
                    overspent
                        ? Symbols.trending_down_rounded
                        : Symbols.trending_up_rounded,
                    size: IconSizes.md,
                    color: overspent ? c.error : c.success,
                  ),
                  const SizedBox(width: Space.sm),
                  Expanded(
                    child: Text(
                      overspent ? 'Spent more than came in' : 'Cash flow',
                      style: t.bodyMedium,
                    ),
                  ),
                  MoneyText(
                    net,
                    size: MoneySize.title,
                    role: overspent ? MoneyRole.problem : MoneyRole.balance,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.xs),
          if (vm.isEmpty)
            fact(
              Symbols.info_rounded,
              vm.isFuture
                  ? '${monthName(vm.month)} hasn\'t started. Transactions '
                        'dated in it show here.'
                  : 'Nothing recorded in ${monthLabel(vm.year, vm.month)}.',
            ),
          if (vm.savingsSentence case final s?)
            fact(Symbols.savings_rounded, s),
          if (average != null && !vm.isEmpty && vm.current.expenses.isPositive)
            fact(
              Symbols.calendar_today_rounded,
              'Average spending '
              '${const MoneyFormatter().format(average)} a day'
              '${monthOver ? '' : ' so far'}',
            ),
          if (vm.spendingComparison case final s?)
            fact(Symbols.compare_arrows_rounded, s),
          if (vm.incomeComparison case final s?)
            fact(Symbols.compare_arrows_rounded, s),
          for (final note in vm.otherCurrencyNotes)
            fact(
              Symbols.currency_exchange_rounded,
              '$note (other currency, not in these totals)',
            ),
        ],
      ),
    );
  }
}

/// The report's month and the five before it. Tapping a month opens it.
class _TrendCard extends StatelessWidget {
  const _TrendCard(this.vm, {required this.onShift});
  final AnalyticsViewModel vm;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    final trend = vm.report.trend;
    return SectionCard(
      title: 'Last ${trend.length} months',
      child: CashFlowChart(
        months: [
          for (final (i, m) in trend.indexed)
            CashFlowMonth(
              label: shortMonthName(m.month),
              spokenLabel: monthLabel(m.year, m.month),
              income: m.income,
              expenses: m.expenses,
              selected: i == trend.length - 1,
            ),
        ],
        onSelect: (i) => onShift(i - (trend.length - 1)),
      ),
    );
  }
}

/// Categories with their amount, share and change from the month before.
class _CategoriesCard extends StatelessWidget {
  const _CategoriesCard({
    required this.title,
    required this.lines,
    required this.total,
    required this.empty,
    required this.barColor,
    required this.previousMonth,
    required this.partial,
  });

  final String title;
  final List<ReportCategoryLine> lines;

  /// What the shares are of ("spending").
  final String total;
  final String empty;
  final Color Function(CentsyColors) barColor;

  /// The month before (for "₱500.00 less than Oct"); null without one.
  final int? previousMonth;

  /// The month is under way: show the month before's amount rather than
  /// a difference (part of a month against a whole one).
  final bool partial;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    if (lines.isEmpty) {
      return SectionCard(
        title: title,
        child: Text(
          empty,
          style: t.bodyMedium?.copyWith(color: c.textSecondary),
        ),
      );
    }
    return SectionCard(
      title: title,
      child: Column(
        children: [
          for (final (i, l) in lines.indexed) ...[
            if (i > 0) const SizedBox(height: Space.md),
            MergeSemantics(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CategoryIcon(categoryIcon(l.icon)),
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l.name,
                                style: t.bodyLarge,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: Space.sm),
                            MoneyText(l.amount),
                          ],
                        ),
                        const SizedBox(height: Space.xs),
                        ExcludeSemantics(
                          child: ClipRRect(
                            borderRadius: Radii.smAll,
                            child: LinearProgressIndicator(
                              value: l.shareBasisPoints / 10000,
                              minHeight: 6,
                              color: barColor(c),
                              backgroundColor: c.surfaceMuted,
                            ),
                          ),
                        ),
                        const SizedBox(height: Space.xs),
                        Text(
                          _caption(l),
                          style: t.bodySmall?.copyWith(color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _caption(ReportCategoryLine l) {
    final share = l.amount.isPositive
        ? '${percentText(l.shareBasisPoints)} of $total'
        : 'Refunds were more than spending';
    final prev = previousMonth;
    if (prev == null || (l.previous.isZero && l.amount.isZero)) return share;
    if (l.previous.isZero) return '$share · none in ${shortMonthName(prev)}';
    if (partial) {
      final before = const MoneyFormatter().format(l.previous);
      return '$share · ${shortMonthName(prev)}: $before';
    }
    final change = l.change;
    if (change.isZero) return '$share · same as ${shortMonthName(prev)}';
    final diff = const MoneyFormatter().format(change.abs);
    return '$share · $diff ${change.isPositive ? 'more' : 'less'} than '
        '${shortMonthName(prev)}';
  }
}
