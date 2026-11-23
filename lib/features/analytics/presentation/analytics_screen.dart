import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../app/destinations.dart';
import '../../../design_system/design_system.dart';
import '../../entitlements/entitlement_service.dart';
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
      appBar: AppBar(title: const Text('Analytics')),
      body: PageBody(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: SegmentedButton<ReportRange>(
                segments: const [
                  ButtonSegment(value: ReportRange.month, label: Text('Month')),
                  ButtonSegment(value: ReportRange.year, label: Text('Year')),
                  ButtonSegment(
                    value: ReportRange.custom,
                    label: Text('Custom'),
                  ),
                ],
                selected: {_range},
                showSelectedIcon: false,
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
/// them. The monthly report stays free (FREEMIUM_STRATEGY §3).
class _ProLockedCard extends StatelessWidget {
  const _ProLockedCard();

  @override
  Widget build(BuildContext context) => const SectionCard(
    trailing: ProBadge(),
    title: 'Year and custom reports',
    child: EmptyState(
      icon: Symbols.query_stats_rounded,
      title: 'Compare whole years and any dates',
      message:
          'See a year against the one before, or any dates against the '
          'same days last year, with Centsy Pro. Your monthly report '
          'stays free.',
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
    return _ReportLayout(
      summary: _SummaryCard(vm),
      chart: _TrendCard(vm, onShift: onShift),
      spending: _CategoriesCard(
        title: 'Where it went',
        lines: vm.spending,
        total: 'spending',
        empty: vm.isFuture
            ? 'Nothing planned yet.'
            : 'Nothing spent in ${monthName(vm.month)}.',
        barColor: (c) => c.primary,
        previousMonth: vm.previous?.month,
        partial: vm.isCurrentMonth,
      ),
      income: _CategoriesCard(
        title: 'Where it came from',
        lines: vm.income,
        total: 'income',
        empty: vm.isFuture
            ? 'Nothing expected yet.'
            : 'Nothing came in during ${monthName(vm.month)}.',
        barColor: (c) => c.success,
        previousMonth: vm.previous?.month,
        partial: vm.isCurrentMonth,
      ),
    );
  }
}

/// A line of a summary card: an icon and a sentence.
class _Fact extends StatelessWidget {
  const _Fact(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.sm),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Icon(
            icon,
            size: IconSizes.sm,
            color: context.centsy.textSecondary,
          ),
        ),
        const SizedBox(width: Space.sm),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    ),
  );
}

/// The period's result, said in words as well as colour.
class _NetRow extends StatelessWidget {
  const _NetRow(this.net);
  final Money net;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final overspent = net.isNegative;
    return MergeSemantics(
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
                style: Theme.of(context).textTheme.bodyMedium,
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
    );
  }
}

/// Money in, spent, the cash flow, and the month in a few sentences.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard(this.vm);
  final AnalyticsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final average = vm.report.dailyAverageSpending;
    final days = vm.report.daysCounted;
    final monthOver =
        days == CalendarDate.daysInMonth(vm.year, vm.month) || days == 0;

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
          _NetRow(vm.current.net),
          const SizedBox(height: Space.xs),
          if (vm.isEmpty)
            _Fact(
              Symbols.info_rounded,
              vm.isFuture
                  ? '${monthName(vm.month)} hasn\'t started. Transactions '
                        'dated in it show here.'
                  : 'Nothing recorded in ${monthLabel(vm.year, vm.month)}.',
            ),
          if (vm.savingsSentence case final s?)
            _Fact(Symbols.savings_rounded, s),
          if (average != null && !vm.isEmpty && vm.current.expenses.isPositive)
            _Fact(
              Symbols.calendar_today_rounded,
              'Average spending '
              '${const MoneyFormatter().format(average)} a day'
              '${monthOver ? '' : ' so far'}',
            ),
          if (vm.spendingComparison case final s?)
            _Fact(Symbols.compare_arrows_rounded, s),
          if (vm.incomeComparison case final s?)
            _Fact(Symbols.compare_arrows_rounded, s),
          for (final note in vm.otherCurrencyNotes)
            _Fact(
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
                      value: shareBasisPoints / 10000,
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
    );
  }
}

/// A card of category rows, or a sentence when there are none.
class _CategoryListCard extends StatelessWidget {
  const _CategoryListCard({
    required this.title,
    required this.empty,
    required this.rows,
  });

  final String title;
  final String empty;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return SectionCard(
        title: title,
        child: Text(
          empty,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: context.centsy.textSecondary),
        ),
      );
    }
    return SectionCard(
      title: title,
      child: Column(
        children: [
          for (final (i, r) in rows.indexed) ...[
            if (i > 0) const SizedBox(height: Space.md),
            r,
          ],
        ],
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
  Widget build(BuildContext context) => _CategoryListCard(
    title: title,
    empty: empty,
    rows: [
      for (final l in lines)
        _CategoryRow(
          name: l.name,
          icon: l.icon,
          amount: l.amount,
          shareBasisPoints: l.shareBasisPoints,
          caption: _caption(l),
          barColor: barColor(context.centsy),
        ),
    ],
  );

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

/// A Year or Custom report: summary with comparisons, the chart with last
/// year beside it, and categories against last year.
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
      summary: _PeriodSummaryCard(vm),
      chart: _ComparisonCard(
        vm,
        measure: _measure,
        onMeasure: (m) => setState(() => _measure = m),
        onOpen: vm.plan.grouping == ReportGrouping.day
            ? null
            : (p) => widget.onOpen(p, vm.plan.grouping),
      ),
      spending: _CategoryListCard(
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
      income: _CategoryListCard(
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

/// Money in, spent, the cash flow, and comparisons in words.
class _PeriodSummaryCard extends StatelessWidget {
  const _PeriodSummaryCard(this.vm);
  final PeriodReportViewModel vm;

  @override
  Widget build(BuildContext context) => SectionCard(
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
        _NetRow(vm.current.net),
        const SizedBox(height: Space.xs),
        if (vm.isEmpty)
          _Fact(
            Symbols.info_rounded,
            vm.hasStarted
                ? 'Nothing recorded in ${vm.title}.'
                : "${vm.title} hasn't started. Transactions dated in it "
                      'show here.',
          ),
        if (vm.savingsSentence case final s?) _Fact(Symbols.savings_rounded, s),
        if (vm.dailyAverageSentence case final s?)
          _Fact(Symbols.calendar_today_rounded, s),
        for (final s in vm.comparisons)
          _Fact(Symbols.compare_arrows_rounded, s),
        for (final note in vm.otherCurrencyNotes)
          _Fact(
            Symbols.currency_exchange_rounded,
            '$note (other currency, not in these totals)',
          ),
      ],
    ),
  );
}

/// The period piece by piece, with the same dates last year beside it;
/// spending or money in.
class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard(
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
    return SectionCard(
      title: vm.chartTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: SegmentedButton<ComparisonMeasure>(
              segments: const [
                ButtonSegment(
                  value: ComparisonMeasure.spent,
                  label: Text('Spent'),
                ),
                ButtonSegment(
                  value: ComparisonMeasure.income,
                  label: Text('Money in'),
                ),
              ],
              selected: {measure},
              showSelectedIcon: false,
              onSelectionChanged: (s) => onMeasure(s.single),
            ),
          ),
          const SizedBox(height: Space.md),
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
            color: measure == ComparisonMeasure.spent ? c.chart[1] : c.success,
            currentLabel: vm.title,
            onSelect: onOpen == null ? null : (i) => onOpen!(bars[i].period),
          ),
        ],
      ),
    );
  }
}
