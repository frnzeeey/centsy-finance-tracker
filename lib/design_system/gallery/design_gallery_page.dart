import 'dart:math' as math;

import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system.dart';

Money _php(int minor) => Money(minor, Currencies.php);

/// Living reference of tokens and components (debug builds; also the
/// subject of the golden tests). Lays out in one column on phones and two
/// on wide windows.
class DesignGalleryPage extends StatelessWidget {
  const DesignGalleryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final sections = <Widget>[
      const _MoneySection(),
      const _CompositionSection(),
      const _BudgetSection(),
      const _ColorSection(),
      const _TypeSection(),
      const _ControlsSection(),
      const _GlassSection(),
      const _FeedbackSection(),
      const SectionCard(
        child: EmptyState(
          icon: Symbols.account_balance_wallet_rounded,
          title: 'No accounts yet',
          message:
              'Add your first account. Start with the cash in your wallet.',
        ),
      ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Design system')),
      body: LayoutBuilder(
        builder: (context, box) {
          final twoColumns = box.maxWidth >= 840;
          // Clamped: the first layout pass on a device can report a width
          // of 0, and a negative SizedBox width is an assertion failure
          // (found on the Android emulator, M1.2).
          final width = math.max(
            0.0,
            twoColumns
                ? (box.maxWidth - Space.xl * 2 - Space.lg) / 2
                : box.maxWidth - Space.lg * 2,
          );
          return SingleChildScrollView(
            padding: EdgeInsets.all(twoColumns ? Space.xl : Space.lg),
            child: Wrap(
              spacing: Space.lg,
              runSpacing: Space.lg,
              children: [
                for (final s in sections) SizedBox(width: width, child: s),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MoneySection extends StatelessWidget {
  const _MoneySection();

  @override
  Widget build(BuildContext context) => SectionCard(
    title: 'Money',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StatTile(
          label: 'Available to spend',
          value: _php(5200000),
          icon: Symbols.account_balance_wallet_rounded,
          large: true,
          caption: 'Cash, GCash and BPI',
        ),
        const SizedBox(height: Space.lg),
        Row(
          children: [
            Expanded(
              child: StatTile(label: 'Net worth', value: _php(3530000)),
            ),
            Expanded(
              child: StatTile(
                label: 'Owed on cards & loans',
                value: _php(2170000),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.lg),
        // The split (redesign v2): money in versus spent.
        SplitBar(
          first: _php(3650000),
          second: _php(731475),
          firstLabel: 'Money in',
          secondLabel: 'spent',
        ),
        const Divider(height: Space.xl),
        _row(
          context,
          'Salary',
          MoneyText(_php(3000000), role: MoneyRole.income),
        ),
        _row(
          context,
          'Groceries',
          MoneyText(_php(123450), role: MoneyRole.expense),
        ),
        _row(
          context,
          'Overdue card bill',
          MoneyText(_php(-450000), role: MoneyRole.problem),
        ),
        _row(context, 'USD savings', MoneyText(Money(25000, Currencies.usd))),
        _row(
          context,
          'Previous month',
          MoneyText(_php(1987600), role: MoneyRole.muted),
        ),
      ],
    ),
  );

  Widget _row(BuildContext context, String label, Widget amount) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Space.xs),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        amount,
      ],
    ),
  );
}

/// Canvas composition (redesign v2 D3): the hero stage, the split with
/// its figures, and a list group, each on the canvas without a card.
class _CompositionSection extends StatelessWidget {
  const _CompositionSection();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Space.lg,
    children: [
      HeroStage(
        label: 'Available to spend',
        amount: _php(5200000),
        caption: 'Cash, e-wallets and bank accounts',
        footer: StatGroup(
          items: [
            StatItem('Owed on cards & loans', _php(874000)),
            StatItem('Net worth', _php(4326000)),
          ],
        ),
      ),
      ObjectSurface(
        child: SplitSummary(
          first: _php(3650000),
          second: _php(731475),
          firstLabel: 'Money in',
          secondLabel: 'Spent',
          firstRole: MoneyRole.income,
          secondRole: MoneyRole.expense,
        ),
      ),
      ListGroup(
        title: 'Recent',
        dividerIndent: ListGroup.iconRowIndent,
        children: [
          TransactionTile(
            icon: Symbols.lunch_dining_rounded,
            title: 'Jollibee',
            subtitle: 'Dining Out · GCash',
            amount: _php(28900),
            kind: TileAmountKind.expense,
          ),
          TransactionTile(
            icon: Symbols.payments_rounded,
            title: 'Salary',
            subtitle: 'Income · BPI Savings',
            amount: _php(3000000),
            kind: TileAmountKind.income,
          ),
        ],
      ),
    ],
  );
}

class _BudgetSection extends StatelessWidget {
  const _BudgetSection();

  @override
  Widget build(BuildContext context) => SectionCard(
    title: 'Budgets · November',
    trailing: TextButton(onPressed: () {}, child: const Text('See all')),
    child: Column(
      children: [
        BudgetProgressBar(
          label: 'Food',
          spent: _php(450000),
          limit: _php(1000000),
        ),
        const SizedBox(height: Space.lg),
        BudgetProgressBar(
          label: 'Transportation',
          spent: _php(258000),
          limit: _php(300000),
        ),
        const SizedBox(height: Space.lg),
        BudgetProgressBar(
          label: 'Shopping',
          spent: _php(560000),
          limit: _php(500000),
        ),
      ],
    ),
  );
}

class _ColorSection extends StatelessWidget {
  const _ColorSection();

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final swatches = {
      'Background': c.background,
      'Surface': c.surface,
      'Muted': c.surfaceMuted,
      'Primary': c.primary,
      'Container': c.primaryContainer,
      'Accent': c.accent,
      'Success': c.success,
      'Savings': c.savings,
      'Warning': c.warning,
      'Error': c.error,
      'Text': c.textPrimary,
    };
    return SectionCard(
      title: 'Colour',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              for (final e in swatches.entries) _Swatch(e.key, e.value),
            ],
          ),
          const SizedBox(height: Space.md),
          Text('Charts', style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: Space.xs),
          Row(
            children: [
              for (final color in c.chart)
                Expanded(child: Container(height: 24, color: color)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Busy, high-contrast stripes for judging glass over content.
class _Stripes extends StatelessWidget {
  const _Stripes({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    return Stack(
      children: [
        Positioned.fill(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final color in [...c.chart, c.textPrimary, c.surface])
                Expanded(child: ColoredBox(color: color)),
            ],
          ),
        ),
        Padding(padding: const EdgeInsets.all(Space.md), child: child),
      ],
    );
  }
}

class _GlassSection extends StatelessWidget {
  const _GlassSection();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget bar() => NavigationBar(
      selectedIndex: 0,
      destinations: const [
        NavigationDestination(
          icon: Icon(Symbols.dashboard_rounded),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Symbols.receipt_long_rounded),
          label: 'Activity',
        ),
        NavigationDestination(
          icon: Icon(Symbols.insights_rounded),
          label: 'Reports',
        ),
      ],
    );
    Widget sample() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FloatingGlassBar(inset: false, child: bar()),
        const SizedBox(height: Space.md),
        Center(
          child: GlassToolbar(
            children: [
              IconButton(
                onPressed: () {},
                tooltip: 'Attach receipt',
                icon: const Icon(Symbols.attach_file_rounded),
              ),
              FilledButton(onPressed: () {}, child: const Text('Save')),
            ],
          ),
        ),
        const SizedBox(height: Space.md),
        const ToastCard(
          message: 'Transaction saved',
          tone: ToastTone.success,
          actionLabel: 'Undo',
          onAction: _noop,
        ),
      ],
    );
    return SectionCard(
      title: 'Glass',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Stripes(child: sample()),
          const SizedBox(height: Space.md),
          Text('Reduce transparency', style: t.labelMedium),
          const SizedBox(height: Space.xs),
          GlassScope(
            reduceTransparency: true,
            child: _Stripes(child: sample()),
          ),
        ],
      ),
    );
  }
}

class _FeedbackSection extends StatelessWidget {
  const _FeedbackSection();

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    const icons = [
      Symbols.restaurant_rounded,
      Symbols.shopping_bag_rounded,
      Symbols.receipt_long_rounded,
      Symbols.directions_bus_rounded,
      Symbols.movie_rounded,
      Symbols.spa_rounded,
      Symbols.home_rounded,
      Symbols.school_rounded,
    ];
    return SectionCard(
      title: 'Feedback',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Category icons', style: t.labelMedium),
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              const CategoryIcon(Symbols.label_rounded),
              CategoryIcon(Symbols.savings_rounded, tint: c.savings),
              for (final (i, icon) in icons.indexed)
                CategoryIcon(icon, tint: c.chart[i]),
            ],
          ),
          const SizedBox(height: Space.lg),
          Text('Loading', style: t.labelMedium),
          const SkeletonRows(count: 2, animate: false),
          const ErrorState(
            title: "Couldn't load transactions",
            message: 'Your data is safe. Check storage space and try again.',
            onRetry: _noop,
          ),
        ],
      ),
    );
  }
}

void _noop() {}

class _Swatch extends StatelessWidget {
  const _Swatch(this.name, this.color);
  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 80,
    child: Column(
      children: [
        Container(
          height: 40,
          decoration: BoxDecoration(
            color: color,
            borderRadius: Radii.smAll,
            border: Border.all(color: context.centsy.border),
          ),
        ),
        const SizedBox(height: Space.xs),
        Text(
          name,
          style: Theme.of(context).textTheme.labelSmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    ),
  );
}

class _TypeSection extends StatelessWidget {
  const _TypeSection();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SectionCard(
      title: 'Type · Manrope',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Display 32', style: t.displaySmall),
          Text('Headline 24', style: t.headlineSmall),
          Text('Title 18', style: t.titleLarge),
          Text(
            'Body 15 — Know your money. Own your future.',
            style: t.bodyMedium,
          ),
          Text('Label 13', style: t.labelMedium),
          Text('Caption 12 · secondary text', style: t.bodySmall),
          const SizedBox(height: Space.sm),
          Text('Tabular figures align:', style: t.labelMedium),
          MoneyText(_php(111111), size: MoneySize.title),
          MoneyText(_php(888888), size: MoneySize.title),
        ],
      ),
    );
  }
}

class _ControlsSection extends StatelessWidget {
  const _ControlsSection();

  @override
  Widget build(BuildContext context) => SectionCard(
    title: 'Controls',
    trailing: const ProBadge(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AmountInput(
          currency: Currencies.php,
          label: 'Amount',
          onChanged: (_) {},
        ),
        const SizedBox(height: Space.lg),
        CentsySegmented<int>(
          segments: const [
            CentsySegment(value: 0, label: Text('Month')),
            CentsySegment(value: 1, label: Text('Year')),
            CentsySegment(value: 2, label: Text('Custom')),
          ],
          selected: const {0},
          onSelectionChanged: (_) {},
        ),
        const SizedBox(height: Space.lg),
        Wrap(
          spacing: Space.sm,
          runSpacing: Space.sm,
          children: [
            FilledButton(onPressed: () {}, child: const Text('Save')),
            OutlinedButton(onPressed: () {}, child: const Text('Split')),
            TextButton(onPressed: () {}, child: const Text('Cancel')),
          ],
        ),
        const SizedBox(height: Space.md),
        Wrap(
          spacing: Space.sm,
          children: [
            FilterChip(
              label: const Text('Food'),
              selected: true,
              onSelected: (_) {},
            ),
            FilterChip(
              label: const Text('Transport'),
              selected: false,
              onSelected: (_) {},
            ),
          ],
        ),
      ],
    ),
  );
}
