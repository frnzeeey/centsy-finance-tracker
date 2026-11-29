import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../app/destinations.dart';
import '../../../design_system/design_system.dart';
import '../../entitlements/entitlement_service.dart';
import '../../entitlements/presentation/upgrade_sheet.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/widgets.dart';
import 'analytics_view_model.dart';
import 'period_report_view_model.dart';

/// Analytics: the monthly report (M3.7, Free), and reports over a year or
/// any dates (M4.5b, Pro) against the period before and the same dates
/// last year, like for like.
class AnalyticsScreen extends ConsumerStatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  ConsumerState<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends ConsumerState<AnalyticsScreen> {
  ReportRange _range = ReportRange.month;
  late int _year = ref.read(todayProvider).year;
  late int _month = ref.read(todayProvider).month;
  late DatePeriod _custom = defaultCustomPeriod(ref.read(todayProvider));

  void _shift(int delta) {
    if (delta == 0) return;
    setState(() {
      final (y, m) = shiftMonth(_year, _month, delta);
      _year = y;
      _month = m;
    });
  }

  /// Opens a piece of a period's chart: a month in the monthly report, a
  /// year in the Year view.
  void _open(DatePeriod p, ReportGrouping grouping) => setState(() {
    _year = p.start.year;
    if (grouping == ReportGrouping.month) {
      _month = p.start.month;
      _range = ReportRange.month;
    } else {
      _range = ReportRange.year;
    }
  });

  Future<void> _pickDates() async {
    final today = ref.read(todayProvider);
    DateTime asDate(CalendarDate d) => DateTime(d.year, d.month, d.day);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year + 5, 12, 31),
      initialDateRange: DateTimeRange(
        start: asDate(_custom.start),
        end: asDate(_custom.end),
      ),
      currentDate: asDate(today),
      helpText: 'Report dates',
    );
    if (picked == null || !mounted) return;
    setState(
      () => _custom = DatePeriod(
        CalendarDate(picked.start.year, picked.start.month, picked.start.day),
        CalendarDate(picked.end.year, picked.end.month, picked.end.day),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entitlements = ref.watch(entitlementServiceProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: PageBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: CentsySegmented<ReportRange>(
                segments: const [
                  CentsySegment(value: ReportRange.month, label: Text('Month')),
                  CentsySegment(value: ReportRange.year, label: Text('Year')),
                  CentsySegment(
                    value: ReportRange.custom,
                    label: Text('Custom'),
                  ),
                ],
                selected: {_range},
                onSelectionChanged: (s) => setState(() => _range = s.single),
              ),
            ),
            const SizedBox(height: Space.md),
            ...switch (_range) {
              ReportRange.month => _monthView(),
              ReportRange.year || ReportRange.custom
                  when !entitlements.allows(Feature.advancedReports) =>
                [const _ProLockedCard()],
              ReportRange.year => _periodView(
                DatePeriod.year(_year),
                YearSwitcher(
                  year: _year,
                  onShift: (d) => setState(() => _year += d),
                ),
                pro: entitlements.isPro(Feature.advancedReports),
              ),
              ReportRange.custom => _periodView(
                _custom,
                Center(
                  child: OutlinedButton.icon(
                    onPressed: _pickDates,
                    icon: const Icon(Symbols.date_range_rounded),
                    label: Text(periodLabel(_custom)),
                  ),
                ),
                pro: entitlements.isPro(Feature.advancedReports),
              ),
            },
          ],
        ),
      ),
    );
  }

  List<Widget> _monthView() {
    final report = ref.watch(analyticsMonthProvider((_year, _month)));
    return [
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
    ];
  }

  List<Widget> _periodView(
    DatePeriod period,
    Widget switcher, {
    required bool pro,
  }) {
    final report = ref.watch(analyticsPeriodProvider(period));
    return [
      switcher,
      if (pro) ...[const SizedBox(height: Space.sm), const _ProNote()],
      const SizedBox(height: Space.md),
      report.when(
        skipLoadingOnReload: true,
        data: (vm) => _PeriodBody(vm, onOpen: _open),
        loading: () => const SkeletonRows(count: 4),
        error: (_, _) => ErrorState(
          title: "Couldn't load your report",
          message: 'Your data is safe. Try again.',
          onRetry: () => ref.invalidate(analyticsPeriodProvider(period)),
        ),
      ),
    ];
  }
}

/// "‹ 2026 ›": steps through calendar years.
class YearSwitcher extends StatelessWidget {
  const YearSwitcher({required this.year, required this.onShift, super.key});

  final int year;

  /// Called with -1 (previous year) or 1 (next year).
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        onPressed: () => onShift(-1),
        icon: const Icon(Symbols.chevron_left_rounded),
        tooltip: 'Previous year',
      ),
      ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 180),
        child: Text(
          '$year',
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
      ),
      IconButton(
        onPressed: () => onShift(1),
        icon: const Icon(Symbols.chevron_right_rounded),
        tooltip: 'Next year',
      ),
    ],
  );
}

/// Marks the Year and Custom views as Pro. Limits aren't enforced until
/// Pro can be bought (EntitlementService), so they stay open meanwhile.
class _ProNote extends StatelessWidget {
  const _ProNote();

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    return MergeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const ProBadge(),
          const SizedBox(width: Space.sm),
          Flexible(
            child: Text(
              'Open to everyone until Pro is available',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: c.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown instead of a Year or Custom report when the plan doesn't include
/// them, with what Pro adds (M6.5). The monthly report stays free
/// (FREEMIUM_STRATEGY §3).
class _ProLockedCard extends StatelessWidget {
  const _ProLockedCard();

  static const message =
      'See a year against the one before, or any dates against the same '
      'days last year, with Centsy Pro. Your monthly report stays free.';

  @override
  Widget build(BuildContext context) => SectionCard(
    trailing: const ProBadge(),
    title: 'Year and custom reports',
    child: EmptyState(
      icon: Symbols.query_stats_rounded,
      title: 'Compare whole years and any dates',
      message: message,
      action: FilledButton(
        onPressed: () => showUpgradeSheet(context, reason: message),
        child: const Text('See Centsy Pro'),
      ),
    ),
  );
}

/// Summary and chart beside the categories on wide windows, one column
/// on narrow ones.
class _ReportLayout extends StatelessWidget {
  const _ReportLayout({
    required this.summary,
    required this.chart,
    required this.spending,
    required this.income,
  });

  final Widget summary;
  final Widget chart;
  final Widget spending;
  final Widget income;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth < 900) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            summary,
            const SizedBox(height: Space.xl),
            chart,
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
                chart,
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

class _ReportBody extends StatelessWidget {
  const _ReportBody(this.vm, {required this.onShift});
  final AnalyticsViewModel vm;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    if (vm.isBlank) {
      return EmptyState(
        icon: Symbols.analytics_rounded,
        title: 'Your monthly report',
        message:
            'Record what comes in and what you spend. This page then '
            'shows where your money went each month and how months '
            'compare.',
        action: FilledButton(
          onPressed: () => context.push(addTransactionPath),
          child: const Text('Add a transaction'),
        ),
      );
    }
    final average = vm.report.dailyAverageSpending;
    final days = vm.report.daysCounted;
    final monthOver =
        days == CalendarDate.daysInMonth(vm.year, vm.month) || days == 0;
    final c = context.centsy;
    return _ReportLayout(
      summary: _Summary(
        income: vm.current.income,
        expenses: vm.current.expenses,
        net: vm.current.net,
        soFar: vm.isCurrentMonth,
        insights: [
          if (vm.isEmpty)
            (
              Symbols.info_rounded,
              vm.isFuture
                  ? '${monthName(vm.month)} hasn\'t started. Transactions '
                        'dated in it show here.'
                  : 'Nothing recorded in ${monthLabel(vm.year, vm.month)}.',
            ),
          if (vm.savingsSentence case final s?) (Symbols.savings_rounded, s),
          if (average != null && !vm.isEmpty && vm.current.expenses.isPositive)
            (
              Symbols.calendar_today_rounded,
              'Average spending '
                  '${const MoneyFormatter().format(average)} a day'
                  '${monthOver ? '' : ' so far'}',
            ),
          if (vm.spendingComparison case final s?)
            (Symbols.compare_arrows_rounded, s),
          if (vm.incomeComparison case final s?)
            (Symbols.compare_arrows_rounded, s),
          for (final note in vm.otherCurrencyNotes)
            (
              Symbols.currency_exchange_rounded,
              '$note (other currency, not in these totals)',
            ),
        ],
      ),
      chart: _Trend(vm, onShift: onShift),
      spending: _CategoryGroup(
        title: 'Where it went',
        empty: vm.isFuture
            ? 'Nothing planned yet.'
            : 'Nothing spent in ${monthName(vm.month)}.',
        rows: [
          for (final l in vm.spending)
            _CategoryRow(
              name: l.name,
              icon: l.icon,
              amount: l.amount,
              shareBasisPoints: l.shareBasisPoints,
              caption: _monthCaption(l, vm, 'spending'),
              barColor: c.primary,
            ),
        ],
      ),
      income: _CategoryGroup(
        title: 'Where it came from',
        empty: vm.isFuture
            ? 'Nothing expected yet.'
            : 'Nothing came in during ${monthName(vm.month)}.',
        rows: [
          for (final l in vm.income)
            _CategoryRow(
              name: l.name,
              icon: l.icon,
              amount: l.amount,
              shareBasisPoints: l.shareBasisPoints,
              caption: _monthCaption(l, vm, 'income'),
              barColor: c.success,
            ),
        ],
      ),
    );
  }
}

/// A category's share of [total] ("spending") and its change from the
/// month before. While the month is under way it shows the month before's
/// amount rather than a difference (part of a month against a whole one).
String _monthCaption(
  ReportCategoryLine l,
  AnalyticsViewModel vm,
  String total,
) {
  final share = l.amount.isPositive
      ? '${percentText(l.shareBasisPoints)} of $total'
      : 'Refunds were more than spending';
  final prev = vm.previous?.month;
  if (prev == null || (l.previous.isZero && l.amount.isZero)) return share;
  if (l.previous.isZero) return '$share · none in ${shortMonthName(prev)}';
  if (vm.isCurrentMonth) {
    final before = const MoneyFormatter().format(l.previous);
    return '$share · ${shortMonthName(prev)}: $before';
  }
  final change = l.change;
  if (change.isZero) return '$share · same as ${shortMonthName(prev)}';
  final diff = const MoneyFormatter().format(change.abs);
  return '$share · $diff ${change.isPositive ? 'more' : 'less'} than '
      '${shortMonthName(prev)}';
}

/// The report's summary (redesign v2): the result as the hero, money in
/// against spent as the split below it, then what stands out as a list.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.income,
    required this.expenses,
    required this.net,
    required this.soFar,
    required this.insights,
  });

  final Money income;
  final Money expenses;
  final Money net;

  /// The period is under way.
  final bool soFar;

  /// Each an icon and a sentence.
  final List<(IconData, String)> insights;

  @override
  Widget build(BuildContext context) {
    final overspent = net.isNegative;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Said in words as well as colour.
        HeroStage(
          label: overspent ? 'Spent more than came in' : 'Cash flow',
          amount: net,
          role: overspent ? MoneyRole.problem : MoneyRole.balance,
          caption: soFar
              ? 'Money in minus spending, so far'
              : 'Money in minus spending',
          footer: SplitSummary(
            first: income,
            second: expenses,
            firstLabel: 'Money in',
            secondLabel: 'Spent',
            firstRole: MoneyRole.income,
            secondRole: MoneyRole.expense,
          ),
        ),
        if (insights.isNotEmpty) ...[
          const SizedBox(height: Space.xl),
          ListGroup(
            title: 'Insights',
            dividerIndent: _Insight.indent,
            children: [
              for (final (icon, text) in insights) _Insight(icon, text),
            ],
          ),
        ],
      ],
    );
  }
}

/// A row of the insights: an icon and a sentence.
class _Insight extends StatelessWidget {
  const _Insight(this.icon, this.text);
  final IconData icon;
  final String text;

  /// Lines dividers up with the sentence.
  static const indent = Space.sm + Space.sm + IconSizes.md + Space.md;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: Space.sm,
      vertical: Space.md,
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Icon(
            icon,
            size: IconSizes.md,
            color: context.centsy.textSecondary,
          ),
        ),
        const SizedBox(width: Space.md),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );
}

/// The report's month and the five before it. Tapping a month opens it.
class _Trend extends StatelessWidget {
  const _Trend(this.vm, {required this.onShift});
  final AnalyticsViewModel vm;
  final ValueChanged<int> onShift;

  @override
  Widget build(BuildContext context) {
    final trend = vm.report.trend;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: 'Last ${trend.length} months'),
        ObjectSurface(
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
        ),
      ],
    );
  }
}

/// One category: icon, name, amount, share bar and a caption.
class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.name,
    required this.icon,
    required this.amount,
    required this.shareBasisPoints,
    required this.caption,
    required this.barColor,
  });

  final String name;
  final String? icon;
  final Money amount;
  final int shareBasisPoints;
  final String caption;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.all(Space.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CategoryIcon(categoryIcon(icon)),
            const SizedBox(width: Space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          style: t.bodyLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: Space.sm),
                      MoneyText(amount),
                    ],
                  ),
                  const SizedBox(height: Space.xs),
                  ExcludeSemantics(
                    child: ClipRRect(
                      borderRadius: Radii.smAll,
                      child: LinearProgressIndicator(
                        value: shareBasisPoints.clamp(0, 10000) / 10000,
                        minHeight: 6,
                        color: barColor,
                        backgroundColor: c.surfaceMuted,
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.xs),
                  Text(
                    caption,
                    style: t.bodySmall?.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Category rows as one list group, or a sentence when there are none.
class _CategoryGroup extends StatelessWidget {
  const _CategoryGroup({
    required this.title,
    required this.empty,
    required this.rows,
  });

  final String title;
  final String empty;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => ListGroup(
    title: title,
    dividerIndent: ListGroup.iconRowIndent,
    children: rows.isNotEmpty
        ? rows
        : [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.sm,
                vertical: Space.md,
              ),
              child: Text(
                empty,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: context.centsy.textSecondary,
                ),
              ),
            ),
          ],
  );
}

/// A Year or Custom report: the summary with comparisons, the chart with
/// last year beside it, and categories against last year.
class _PeriodBody extends StatefulWidget {
  const _PeriodBody(this.vm, {required this.onOpen});
  final PeriodReportViewModel vm;

  /// Opens a month or a year from the chart.
  final void Function(DatePeriod, ReportGrouping) onOpen;

  @override
  State<_PeriodBody> createState() => _PeriodBodyState();
}

class _PeriodBodyState extends State<_PeriodBody> {
  ComparisonMeasure _measure = ComparisonMeasure.spent;

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    String caption(PeriodCategoryLine l, String total) => periodCategoryCaption(
      l,
      total: total,
      hasStarted: vm.hasStarted,
      isUnderWay: vm.isUnderWay,
    );
    final c = context.centsy;
    return _ReportLayout(
      summary: _Summary(
        income: vm.current.income,
        expenses: vm.current.expenses,
        net: vm.current.net,
        soFar: vm.isUnderWay,
        insights: [
          if (vm.isEmpty)
            (
              Symbols.info_rounded,
              vm.hasStarted
                  ? 'Nothing recorded in ${vm.title}.'
                  : "${vm.title} hasn't started. Transactions dated in it "
                        'show here.',
            ),
          if (vm.savingsSentence case final s?) (Symbols.savings_rounded, s),
          if (vm.dailyAverageSentence case final s?)
            (Symbols.calendar_today_rounded, s),
          for (final s in vm.comparisons) (Symbols.compare_arrows_rounded, s),
          for (final note in vm.otherCurrencyNotes)
            (
              Symbols.currency_exchange_rounded,
              '$note (other currency, not in these totals)',
            ),
        ],
      ),
      chart: _Comparison(
        vm,
        measure: _measure,
        onMeasure: (m) => setState(() => _measure = m),
        onOpen: vm.plan.grouping == ReportGrouping.day
            ? null
            : (p) => widget.onOpen(p, vm.plan.grouping),
      ),
      spending: _CategoryGroup(
        title: 'Where it went',
        empty: vm.hasStarted ? 'Nothing spent.' : 'Nothing planned yet.',
        rows: [
          for (final l in vm.spending)
            _CategoryRow(
              name: l.name,
              icon: l.icon,
              amount: l.amount,
              shareBasisPoints: l.shareBasisPoints,
              caption: caption(l, 'spending'),
              barColor: c.primary,
            ),
        ],
      ),
      income: _CategoryGroup(
        title: 'Where it came from',
        empty: vm.hasStarted ? 'Nothing came in.' : 'Nothing expected yet.',
        rows: [
          for (final l in vm.income)
            _CategoryRow(
              name: l.name,
              icon: l.icon,
              amount: l.amount,
              shareBasisPoints: l.shareBasisPoints,
              caption: caption(l, 'income'),
              barColor: c.success,
            ),
        ],
      ),
    );
  }
}

/// The period piece by piece, with the same dates last year muted beside
/// it; spending or money in.
class _Comparison extends StatelessWidget {
  const _Comparison(
    this.vm, {
    required this.measure,
    required this.onMeasure,
    required this.onOpen,
  });

  final PeriodReportViewModel vm;
  final ComparisonMeasure measure;
  final ValueChanged<ComparisonMeasure> onMeasure;
  final ValueChanged<DatePeriod>? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final bars = vm.bars(measure);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: vm.chartTitle),
        ObjectSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: CentsySegmented<ComparisonMeasure>(
                  segments: const [
                    CentsySegment(
                      value: ComparisonMeasure.spent,
                      label: Text('Spent'),
                    ),
                    CentsySegment(
                      value: ComparisonMeasure.income,
                      label: Text('Money in'),
                    ),
                  ],
                  selected: {measure},
                  onSelectionChanged: (s) => onMeasure(s.single),
                ),
              ),
              const SizedBox(height: Space.md),
              // One emphasis colour, the same as the category bars below;
              // last year is muted.
              ComparisonChart(
                bars: [
                  for (final b in bars)
                    ComparisonChartBar(
                      label: b.label,
                      spokenLabel: b.spokenLabel,
                      current: b.current,
                      lastYear: b.lastYear,
                    ),
                ],
                color: measure == ComparisonMeasure.spent
                    ? c.primary
                    : c.success,
                currentLabel: vm.title,
                onSelect: onOpen == null
                    ? null
                    : (i) => onOpen!(bars[i].period),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
