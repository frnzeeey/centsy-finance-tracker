import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/layout/window_size.dart';
import '../../../design_system/design_system.dart';
import '../../entitlements/presentation/cloud_paused_banner.dart';
import '../../settings/presentation/data_check_screen.dart';
import '../../shared/presentation/account_style.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/view_models.dart';
import '../../shared/presentation/widgets.dart';
import '../../transactions/presentation/add_transaction_screen.dart'
    show addTransactionLocation;

/// Dashboard (DESIGN_SYSTEM §4–5, §14, §20). Hierarchy: one dominant balance
/// on its stage, quick actions, the month as a split, then objects and list
/// groups on the canvas (redesign v2 D3). Figures are labelled distinctly
/// (PRODUCT_REQUIREMENTS §6).
///
/// Layout by available width: one column on phones, two columns from
/// 900 px, three zones from 1150 px (a ≥ 1440 px window with the sidebar).
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  /// Space between sections; tighter spacing groups related blocks.
  static const sectionGap = SizedBox(height: Space.xl, width: Space.xl);
  static const groupGap = SizedBox(height: Space.md, width: Space.md);

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    // With the wide sidebar the brand lives there (redesign v2 D2).
    appBar: AppBar(
      title: WindowSizeClass.of(context).hasSidebar
          ? const Text('Dashboard')
          : const CentsyLogo(height: 22),
    ),
    body: ref
        .watch(dashboardLiveProvider)
        .when(
          data: _DashboardBody.new,
          loading: () => const PageBody(child: SkeletonRows(count: 6)),
          error: (_, _) => Center(
            child: ErrorState(
              title: "Couldn't load your figures",
              message: 'Your data is safe. Try again.',
              onRetry: () => ref.invalidate(dashboardLiveProvider),
            ),
          ),
        ),
  );
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody(this.vm);
  final DashboardViewModel vm;

  static const sectionGap = DashboardScreen.sectionGap;
  static const groupGap = DashboardScreen.groupGap;

  @override
  Widget build(BuildContext context) {
    final accounts = vm.accounts;
    // Sections without a data source yet (budgets M3.4, bills M3.6) stay
    // hidden until they have something to show.
    final hasBudgets = vm.budgets.isNotEmpty;
    final hasUpcoming = vm.upcoming.isNotEmpty;
    return PageBody(
      maxWidth: 1560,
      child: LayoutBuilder(
        builder: (context, box) {
          Widget column(List<Widget> children) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          );
          // Sections fade up once on first show, lightly staggered.
          final top = [
            // Only when the startup check found a problem.
            const DataCheckBanner(),
            // Only after a plan with the cloud ended while it was on (M6.5).
            const CloudPausedBanner(),
            // Only while a limit is over this month (M3.4c).
            _OverBudgetNotice(vm.budgets),
            Entrance(child: _Hero(vm)),
            groupGap,
            const Entrance(order: 1, child: _QuickActions()),
            sectionGap,
            Entrance(order: 2, child: _ThisMonth(vm)),
          ];

          if (box.maxWidth < 900) {
            return column([
              ...top,
              sectionGap,
              _AccountsStack(accounts),
              sectionGap,
              _Recent(vm),
              if (hasBudgets) ...[
                sectionGap,
                _Budgets(vm.budgets.take(3).toList()),
              ],
              if (hasUpcoming) ...[sectionGap, _Upcoming(vm)],
            ]);
          }
          if (box.maxWidth < 1150) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: column([...top, sectionGap, _Recent(vm)]),
                ),
                sectionGap,
                Expanded(
                  flex: 2,
                  child: column([
                    _AccountsList(accounts),
                    if (hasBudgets) ...[
                      sectionGap,
                      _Budgets(vm.budgets.take(4).toList()),
                    ],
                    if (hasUpcoming) ...[sectionGap, _Upcoming(vm)],
                  ]),
                ),
              ],
            );
          }
          // Three zones: overview · activity · accounts and plans.
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 4, child: column(top)),
              sectionGap,
              Expanded(
                flex: 4,
                child: column([
                  _Recent(vm),
                  if (hasUpcoming) ...[sectionGap, _Upcoming(vm)],
                ]),
              ),
              sectionGap,
              Expanded(
                flex: 3,
                child: column([
                  _AccountsList(accounts),
                  if (hasBudgets) ...[
                    sectionGap,
                    _Budgets(vm.budgets.take(4).toList()),
                  ],
                ]),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The one dominant figure on its stage, with the figures that support it
/// below a hairline: what is owed and net worth, in the order of the
/// equation (PRODUCT_REQUIREMENTS §6). "What you have" joins them only
/// when it differs from Available to spend (savings, investments or money
/// owed to you that is not for spending); otherwise it repeated the hero.
class _Hero extends StatelessWidget {
  const _Hero(this.vm);
  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return HeroStage(
      label: 'Available to spend',
      amount: vm.availableToSpend,
      caption: 'Cash, e-wallets and bank accounts',
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatGroup(
            items: [
              if (vm.assets != vm.availableToSpend)
                StatItem('What you have', vm.assets),
              StatItem('Owed on cards & loans', vm.owed),
              StatItem('Net worth', vm.netWorth),
            ],
          ),
          if (vm.otherCurrencies.isNotEmpty) ...[
            const SizedBox(height: Space.md),
            Text(
              'Also held, not in the totals until you add an exchange rate '
              'in Settings: '
              '${vm.otherCurrencies.map(MoneyFormatter().format).join(', ')}',
              style: t.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

/// Shortcuts into the add screen, preset to the transaction type.
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    return Row(
      spacing: Space.md,
      children: [
        _QuickAction(
          icon: Symbols.remove_rounded,
          label: 'Expense',
          semanticLabel: 'Add expense',
          tint: c.primary,
          kind: TxKind.expense,
        ),
        _QuickAction(
          icon: Symbols.add_rounded,
          label: 'Income',
          semanticLabel: 'Add income',
          tint: c.success,
          kind: TxKind.income,
        ),
        _QuickAction(
          icon: Symbols.swap_horiz_rounded,
          label: 'Transfer',
          semanticLabel: 'Add transfer',
          tint: c.primary,
          kind: TxKind.transfer,
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.semanticLabel,
    required this.tint,
    required this.kind,
  });

  final IconData icon;
  final String label;
  final String semanticLabel;
  final Color tint;
  final TxKind kind;

  void _open(BuildContext context) =>
      context.push(addTransactionLocation(kind));

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        label: semanticLabel,
        excludeSemantics: true,
        // The tap goes here too: excludeSemantics drops the InkWell's.
        onTap: () => _open(context),
        // An object like the hero and the lists (redesign v2).
        child: ObjectSurface(
          padding: EdgeInsets.zero,
          child: InkWell(
            onTap: () => _open(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.md),
              child: Column(
                children: [
                  CategoryIcon(icon, tint: tint),
                  const SizedBox(height: Space.xs),
                  // Smaller rather than broken inside the word ("Expen /
                  // se" at 200 % text on a phone, M7.5).
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.xs),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The month as a split (redesign v2): money in against spent, the
/// result in words and figures, then where the spending went.
class _ThisMonth extends StatelessWidget {
  const _ThisMonth(this.vm);
  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'This month',
          trailing: Text(
            monthLabel(vm.today.year, vm.today.month),
            style: t.bodySmall,
          ),
        ),
        ObjectSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SplitSummary(
                first: vm.monthIncome,
                second: vm.monthExpenses,
                firstLabel: 'Money in',
                secondLabel: 'Spent',
                firstRole: MoneyRole.income,
                secondRole: MoneyRole.expense,
              ),
              const SizedBox(height: Space.md),
              _MonthResult(vm),
              const SizedBox(height: Space.lg),
              Divider(height: 1, thickness: 1, color: c.border),
              const SizedBox(height: Space.md),
              Text('Where it went', style: t.labelMedium),
              const SizedBox(height: Space.sm),
              if (vm.spendingByCategory.isEmpty)
                Text(
                  'Nothing spent yet this month.',
                  style: t.bodyMedium?.copyWith(color: c.textSecondary),
                )
              else
                CategoryBreakdownBar(
                  slices: [
                    for (final s in vm.spendingByCategory)
                      (s.category, s.amount),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The month's cash flow (PRODUCT_REQUIREMENTS §6), said in words as well
/// as colour: how much of the money that came in was kept, or that more
/// was spent than came in. One spoken unit.
class _MonthResult extends StatelessWidget {
  const _MonthResult(this.vm);
  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final net = vm.monthNet;
    final overspent = net.isNegative;
    final kept = keptPercent(net, vm.monthIncome);
    return MergeSemantics(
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
          // The amount goes under the words when they do not fit beside
          // it (a letter or two a line at 200 % text on a phone, M7.5).
          Expanded(
            child: TrailingRow(
              leading: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    overspent ? 'Spent more than came in' : 'Cash flow',
                    style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  if (kept != null)
                    Text(
                      'Kept $kept% of money in',
                      style: t.bodySmall?.copyWith(color: c.textSecondary),
                    ),
                ],
              ),
              trailing: MoneyText(
                net,
                size: MoneySize.title,
                role: overspent ? MoneyRole.problem : MoneyRole.balance,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Percent of [income] kept as [net], to the nearest whole percent, but
/// never 100 while anything was spent nor 0 while anything was kept; null
/// when nothing came in or nothing was kept. Exact integer arithmetic.
int? keptPercent(Money net, Money income) {
  if (!income.isPositive || !net.isPositive) return null;
  if (net >= income) return 100;
  final rounded = (BudgetCalculator.basisPoints(net, income) + 50) ~/ 100;
  return rounded.clamp(1, 99);
}

class _AccountCard extends StatelessWidget {
  const _AccountCard(this.a);
  final AccountSummary a;

  @override
  Widget build(BuildContext context) =>
      walletCardFor(context, a, onTap: () => context.go('/accounts/${a.id}'));
}

/// Phones: the accounts as a deck of cards (redesign N4), the first in
/// front and the next two peeking below it. Drag, the buttons, the arrow
/// keys or a screen reader's adjust gesture bring the next one forward.
class _AccountsStack extends StatelessWidget {
  const _AccountsStack(this.accounts);
  final List<AccountSummary> accounts;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHeader(
        title: 'Accounts',
        trailing: TextButton(
          onPressed: () => context.go('/accounts'),
          child: const Text('See all'),
        ),
      ),
      CardStack(
        semanticLabel: 'Accounts',
        itemCount: accounts.length,
        itemBuilder: (context, i) => _AccountCard(accounts[i]),
        labelFor: (i) => accounts[i].name,
        onOpen: (i) => context.go('/accounts/${accounts[i].id}'),
      ),
    ],
  );
}

/// Wider windows: the accounts as one list group.
class _AccountsList extends StatelessWidget {
  const _AccountsList(this.accounts);
  final List<AccountSummary> accounts;

  @override
  Widget build(BuildContext context) => ListGroup(
    title: 'Accounts',
    trailing: TextButton(
      onPressed: () => context.go('/accounts'),
      child: const Text('See all'),
    ),
    dividerIndent: ListGroup.iconRowIndent,
    children: [
      for (final a in accounts)
        _GroupTile(
          leading: CategoryIcon(
            accountKindIcon(a.kind),
            tint: accountKindTint(context.centsy, a.kind),
          ),
          title: a.name,
          subtitle: a.isLiability
              ? 'Owed · ${accountKindLabel(a.kind)}'
              : accountKindLabel(a.kind),
          trailing: MoneyText(a.balance),
          onTap: () => context.go('/accounts/${a.id}'),
        ),
    ],
  );
}

/// A row in a dashboard list group: icon, title, subtitle, amount, lined
/// up with [TransactionRow] (same insets and gap).
class _GroupTile extends StatelessWidget {
  const _GroupTile({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.trailing,
    this.subtitleStyle,
    this.onTap,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final TextStyle? subtitleStyle;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: Space.sm),
    horizontalTitleGap: Space.md,
    shape: RoundedRectangleBorder(borderRadius: Radii.mdAll),
    // A two-line tile's height: the subtitle is part of the title here.
    minTileHeight: 72,
    leading: leading,
    // The amount goes under the words when they do not fit beside it
    // ("Due Nov 20 · yester / day" at 200 % text on a phone, M7.5).
    title: TrailingRow(
      leading: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Ellipsizes(
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          // As ListTile draws a subtitle.
          DefaultTextStyle.merge(
            style: Theme.of(context).listTileTheme.subtitleTextStyle,
            child: Text(subtitle, style: subtitleStyle),
          ),
        ],
      ),
      trailing: trailing,
    ),
    onTap: onTap,
  );
}

class _Budgets extends StatelessWidget {
  const _Budgets(this.lines);
  final List<BudgetLine> lines;

  @override
  Widget build(BuildContext context) => ListGroup(
    title: 'Budgets',
    trailing: TextButton(
      onPressed: () => context.go('/budgets'),
      child: const Text('See all'),
    ),
    children: [
      for (final l in lines)
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.sm,
            vertical: Space.md,
          ),
          child: BudgetProgressBar(
            label: l.category,
            spent: l.spent,
            limit: l.limit,
          ),
        ),
    ],
  );
}

class _Upcoming extends StatelessWidget {
  const _Upcoming(this.vm);
  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    // Recurring templates exist only with real data (not the prototype).
    final live = vm.upcoming.any((b) => b.templateId != null);
    return ListGroup(
      title: 'Coming up',
      trailing: live
          ? TextButton(
              onPressed: () => context.go('/recurring'),
              child: const Text('See all'),
            )
          : null,
      dividerIndent: ListGroup.iconRowIndent,
      children: [
        for (final b in vm.upcoming)
          _GroupTile(
            leading: CategoryIcon(categoryIcon(b.icon)),
            title: b.title,
            subtitle:
                b.caption ??
                '${shortDate(b.dueOn)} · ${relativeDays(b.dueOn, vm.today)}',
            subtitleStyle: b.needsAction
                ? TextStyle(color: c.primary, fontWeight: FontWeight.w600)
                : null,
            trailing: MoneyText(
              b.amount,
              role: switch (b.kind) {
                TxKind.income => MoneyRole.income,
                TxKind.expense => MoneyRole.expense,
                _ => MoneyRole.balance,
              },
            ),
            onTap: b.templateId == null
                ? null
                : () => context.go('/recurring/${b.templateId}'),
          ),
      ],
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent(this.vm);
  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) => ListGroup(
    title: 'Recent',
    trailing: TextButton(
      onPressed: () => context.go('/transactions'),
      child: const Text('See all'),
    ),
    dividerIndent: ListGroup.iconRowIndent,
    children: [
      if (vm.recent.isEmpty)
        EmptyState(
          icon: Symbols.receipt_long_rounded,
          brand: true,
          title: 'No transactions yet',
          message: 'Record what you spend or receive; it shows up here.',
          action: FilledButton.icon(
            onPressed: () =>
                context.push(addTransactionLocation(TxKind.expense)),
            icon: const Icon(Symbols.add_rounded),
            label: const Text('Add a transaction'),
          ),
        )
      else
        for (final t in vm.recent)
          TransactionRow(
            item: t,
            onTap: () => context.go('/transactions?selected=${t.id}'),
          ),
    ],
  );
}

/// While any limit is over this month: which, by how much, and a way to
/// the budget. Calm: the money is already spent; this is information.
class _OverBudgetNotice extends StatelessWidget {
  const _OverBudgetNotice(this.lines);
  final List<BudgetLine> lines;

  @override
  Widget build(BuildContext context) {
    final over = [
      for (final l in lines)
        if (l.status == BudgetStatus.over) l,
    ];
    if (over.isEmpty) return const SizedBox.shrink();
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final text = switch (over) {
      [final l] =>
        '${l.category} is ${MoneyFormatter().format(l.spent - l.limit)} '
            'over budget this month.',
      _ =>
        '${over.length} budgets are over this month: '
            '${over.map((l) => l.category).join(', ')}.',
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.lg),
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          Space.lg,
          Space.md,
          Space.sm,
          Space.md,
        ),
        decoration: BoxDecoration(
          color: tintContainer(c, c.error),
          borderRadius: Radii.mdAll,
        ),
        child: Row(
          children: [
            Icon(Symbols.error_rounded, color: c.error),
            const SizedBox(width: Space.md),
            Expanded(
              child: Text(
                text,
                style: t.bodyMedium?.copyWith(color: c.textPrimary),
              ),
            ),
            TextButton(
              onPressed: () => context.go('/budgets'),
              child: const Text('See budgets'),
            ),
          ],
        ),
      ),
    );
  }
}
