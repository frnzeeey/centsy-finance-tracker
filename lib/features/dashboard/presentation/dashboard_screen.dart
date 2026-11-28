import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/layout/window_size.dart';
import '../../../design_system/design_system.dart';
import '../../settings/presentation/data_check_screen.dart';
import '../../shared/presentation/account_style.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/view_models.dart';
import '../../shared/presentation/widgets.dart';
import '../../transactions/presentation/add_transaction_screen.dart'
    show addTransactionLocation;

/// Dashboard (DESIGN_SYSTEM §4–5, §14). Hierarchy: one dominant balance,
/// quick actions, this month, then lists. Figures are labelled distinctly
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
            // Only while a limit is over this month (M3.4c).
            _OverBudgetNotice(vm.budgets),
            Entrance(child: _HeroCard(vm)),
            groupGap,
            const Entrance(order: 1, child: _QuickActions()),
            sectionGap,
            Entrance(order: 2, child: _ThisMonthCard(vm)),
          ];

          if (box.maxWidth < 900) {
            return column([
              ...top,
              sectionGap,
              _AccountsStrip(accounts),
              sectionGap,
              _RecentCard(vm),
              if (hasBudgets) ...[
                sectionGap,
                _BudgetsCard(vm.budgets.take(3).toList()),
              ],
              if (hasUpcoming) ...[sectionGap, _UpcomingCard(vm)],
            ]);
          }
          if (box.maxWidth < 1150) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: column([...top, sectionGap, _RecentCard(vm)]),
                ),
                sectionGap,
                Expanded(
                  flex: 2,
                  child: column([
                    _AccountsList(accounts),
                    if (hasBudgets) ...[
                      sectionGap,
                      _BudgetsCard(vm.budgets.take(4).toList()),
                    ],
                    if (hasUpcoming) ...[sectionGap, _UpcomingCard(vm)],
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
                  _RecentCard(vm),
                  if (hasUpcoming) ...[sectionGap, _UpcomingCard(vm)],
                ]),
              ),
              sectionGap,
              Expanded(
                flex: 3,
                child: column([
                  _AccountsList(accounts),
                  if (hasBudgets) ...[
                    sectionGap,
                    _BudgetsCard(vm.budgets.take(4).toList()),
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

/// The one dominant figure. A plain, borderless surface: nothing competes
/// with the balance (no glass, no gradient).
class _HeroCard extends StatelessWidget {
  const _HeroCard(this.vm);
  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(Space.xl),
      decoration: BoxDecoration(color: c.surface, borderRadius: Radii.lgAll),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Symbols.account_balance_wallet_rounded,
                size: IconSizes.sm,
                color: c.textSecondary,
              ),
              const SizedBox(width: Space.xs),
              Flexible(
                child: Text(
                  'Available to spend',
                  style: t.labelLarge?.copyWith(color: c.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.sm),
          MoneyText(vm.availableToSpend, size: MoneySize.hero, animate: true),
          const SizedBox(height: Space.xs),
          Text('Cash, e-wallets and bank accounts', style: t.bodySmall),
          const SizedBox(height: Space.xl),
          // The net-worth equation in reading order (PRODUCT_REQUIREMENTS §6).
          StatGroup(
            items: [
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

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    return Expanded(
      child: Semantics(
        button: true,
        label: semanticLabel,
        excludeSemantics: true,
        child: Material(
          color: c.surface,
          borderRadius: Radii.mdAll,
          child: InkWell(
            borderRadius: Radii.mdAll,
            onTap: () => context.push(addTransactionLocation(kind)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.md),
              child: Column(
                children: [
                  CategoryIcon(icon, tint: tint),
                  const SizedBox(height: Space.xs),
                  Text(label, style: Theme.of(context).textTheme.labelMedium),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ThisMonthCard extends StatelessWidget {
  const _ThisMonthCard(this.vm);
  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final net = vm.monthNet;
    final overspent = net.isNegative;
    return SectionCard(
      title: 'This month',
      trailing: Text(
        monthLabel(vm.today.year, vm.today.month),
        style: t.bodySmall,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatGroup(
            items: [
              StatItem('Money in', vm.monthIncome, role: MoneyRole.income),
              StatItem('Spent', vm.monthExpenses, role: MoneyRole.expense),
            ],
          ),
          const SizedBox(height: Space.md),
          // The month's result, said in words as well as colour.
          Container(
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
          const SizedBox(height: Space.lg),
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
                for (final s in vm.spendingByCategory) (s.category, s.amount),
              ],
            ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard(this.a);
  final AccountSummary a;

  @override
  Widget build(BuildContext context) =>
      walletCardFor(context, a, onTap: () => context.go('/accounts/${a.id}'));
}

class _AccountsStrip extends StatelessWidget {
  const _AccountsStrip(this.accounts);
  final List<AccountSummary> accounts;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                'Accounts',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          TextButton(
            onPressed: () => context.go('/accounts'),
            child: const Text('See all'),
          ),
        ],
      ),
      // As tall as the tallest card, and wider cards at large text sizes,
      // so nothing is clipped at 200 % text.
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.md,
            children: [
              for (final a in accounts)
                SizedBox(
                  width: (168 * textGrowth(context)).clamp(168, 320),
                  child: _AccountCard(a),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _AccountsList extends StatelessWidget {
  const _AccountsList(this.accounts);
  final List<AccountSummary> accounts;

  @override
  Widget build(BuildContext context) => SectionCard(
    title: 'Accounts',
    trailing: TextButton(
      onPressed: () => context.go('/accounts'),
      child: const Text('See all'),
    ),
    padding: const EdgeInsets.fromLTRB(Space.lg, Space.lg, Space.lg, Space.sm),
    child: Column(
      children: [
        for (final a in accounts)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CategoryIcon(
              accountKindIcon(a.kind),
              tint: accountKindTint(context.centsy, a.kind),
            ),
            title: Text(a.name),
            subtitle: Text(
              a.isLiability
                  ? 'Owed · ${accountKindLabel(a.kind)}'
                  : accountKindLabel(a.kind),
            ),
            trailing: MoneyText(a.balance),
            onTap: () => context.go('/accounts/${a.id}'),
          ),
      ],
    ),
  );
}

class _BudgetsCard extends StatelessWidget {
  const _BudgetsCard(this.lines);
  final List<BudgetLine> lines;

  @override
  Widget build(BuildContext context) => SectionCard(
    title: 'Budgets',
    trailing: TextButton(
      onPressed: () => context.go('/budgets'),
      child: const Text('See all'),
    ),
    child: Column(
      children: [
        for (final (i, l) in lines.indexed) ...[
          if (i > 0) const SizedBox(height: Space.lg),
          BudgetProgressBar(label: l.category, spent: l.spent, limit: l.limit),
        ],
      ],
    ),
  );
}

class _UpcomingCard extends StatelessWidget {
  const _UpcomingCard(this.vm);
  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    // Recurring templates exist only with real data (not the prototype).
    final live = vm.upcoming.any((b) => b.templateId != null);
    return SectionCard(
      title: 'Coming up',
      trailing: live
          ? TextButton(
              onPressed: () => context.go('/recurring'),
              child: const Text('See all'),
            )
          : null,
      padding: const EdgeInsets.fromLTRB(
        Space.lg,
        Space.lg,
        Space.lg,
        Space.sm,
      ),
      child: Column(
        children: [
          for (final b in vm.upcoming)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CategoryIcon(categoryIcon(b.icon)),
              title: Text(b.title),
              subtitle: Text(
                b.caption ??
                    '${shortDate(b.dueOn)} · ${relativeDays(b.dueOn, vm.today)}',
                style: b.needsAction
                    ? TextStyle(color: c.primary, fontWeight: FontWeight.w600)
                    : null,
              ),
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
      ),
    );
  }
}

class _RecentCard extends StatelessWidget {
  const _RecentCard(this.vm);
  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) => SectionCard(
    title: 'Recent',
    trailing: TextButton(
      onPressed: () => context.go('/transactions'),
      child: const Text('See all'),
    ),
    padding: const EdgeInsets.fromLTRB(Space.lg, Space.lg, Space.sm, Space.sm),
    child: vm.recent.isEmpty
        ? EmptyState(
            icon: Symbols.receipt_long_rounded,
            title: 'No transactions yet',
            message: 'Record what you spend or receive; it shows up here.',
            action: FilledButton.icon(
              onPressed: () =>
                  context.push(addTransactionLocation(TxKind.expense)),
              icon: const Icon(Symbols.add_rounded),
              label: const Text('Add a transaction'),
            ),
          )
        : Column(
            children: [
              for (final t in vm.recent)
                TransactionRow(
                  item: t,
                  onTap: () => context.go('/transactions?selected=${t.id}'),
                ),
            ],
          ),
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
