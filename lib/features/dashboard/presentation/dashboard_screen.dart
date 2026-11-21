import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/view_models.dart';
import '../../shared/presentation/widgets.dart';

String accountKindLabel(AccountKind k) => switch (k) {
  AccountKind.cash => 'Cash',
  AccountKind.bank => 'Bank',
  AccountKind.ewallet => 'E-wallet',
  AccountKind.savings => 'Savings',
  AccountKind.investment => 'Investment',
  AccountKind.receivable => 'Owed to you',
  AccountKind.otherAsset => 'Other asset',
  AccountKind.creditCard => 'Credit card',
  AccountKind.loan => 'Loan',
  AccountKind.otherLiability => 'Other liability',
};

IconData accountKindIcon(AccountKind k) => switch (k) {
  AccountKind.cash => Icons.payments_outlined,
  AccountKind.bank || AccountKind.savings => Icons.account_balance_outlined,
  AccountKind.ewallet => Icons.phone_android,
  AccountKind.creditCard => Icons.credit_card,
  AccountKind.loan => Icons.request_quote_outlined,
  AccountKind.receivable => Icons.handshake_outlined,
  _ => Icons.account_balance_wallet_outlined,
};

/// Dashboard (DESIGN_SYSTEM §4–5). One column on phones, two on wide
/// windows. Figures are labelled distinctly (PRODUCT_REQUIREMENTS §6).
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vm = ref.watch(dashboardProvider);
    return Scaffold(
      appBar: AppBar(
        title: const CentsyLogo(height: 22),
        actions: const [SampleDataTag()],
      ),
      body: PageBody(
        child: LayoutBuilder(
          builder: (context, box) {
            const gap = SizedBox(height: Space.lg, width: Space.lg);
            if (box.maxWidth < 900) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _HeroCard(vm),
                  gap,
                  _ThisMonthCard(vm),
                  gap,
                  _AccountsStrip(vm.accounts),
                  gap,
                  _BudgetsCard(vm.budgets.take(3).toList()),
                  gap,
                  _UpcomingCard(vm),
                  gap,
                  _RecentCard(vm),
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HeroCard(vm),
                      gap,
                      _ThisMonthCard(vm),
                      gap,
                      _RecentCard(vm),
                    ],
                  ),
                ),
                gap,
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _AccountsList(vm.accounts),
                      gap,
                      _BudgetsCard(vm.budgets.take(4).toList()),
                      gap,
                      _UpcomingCard(vm),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard(this.vm);
  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) => SectionCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StatTile(
          label: 'Available to spend',
          value: vm.availableToSpend,
          icon: Icons.account_balance_wallet_outlined,
          large: true,
          caption: 'Cash, e-wallets and bank accounts',
        ),
        const SizedBox(height: Space.lg),
        Row(
          children: [
            Expanded(
              child: StatTile(label: 'Net worth', value: vm.netWorth),
            ),
            Expanded(
              child: StatTile(label: 'Owed on cards & loans', value: vm.owed),
            ),
          ],
        ),
      ],
    ),
  );
}

class _ThisMonthCard extends StatelessWidget {
  const _ThisMonthCard(this.vm);
  final DashboardViewModel vm;

  @override
  Widget build(BuildContext context) => SectionCard(
    title: 'This month',
    trailing: Text(
      monthLabel(vm.today.year, vm.today.month),
      style: Theme.of(context).textTheme.bodySmall,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatGroup(
          items: [
            StatItem('Money in', vm.monthIncome, role: MoneyRole.income),
            StatItem('Spent', vm.monthExpenses, role: MoneyRole.expense),
            StatItem(
              'Cash flow',
              vm.monthNet,
              role: vm.monthNet.isNegative
                  ? MoneyRole.problem
                  : MoneyRole.balance,
            ),
          ],
        ),
        const SizedBox(height: Space.lg),
        Text('Where it went', style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: Space.sm),
        CategoryBreakdownBar(
          slices: [
            for (final s in vm.spendingByCategory) (s.category, s.amount),
          ],
        ),
      ],
    ),
  );
}

class _AccountCard extends StatelessWidget {
  const _AccountCard(this.a);
  final AccountSummary a;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.centsy;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/accounts/${a.id}'),
        child: Padding(
          padding: const EdgeInsets.all(Space.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    accountKindIcon(a.kind),
                    size: 18,
                    color: c.textSecondary,
                  ),
                  const SizedBox(width: Space.xs),
                  Expanded(
                    child: Text(
                      a.name,
                      style: theme.textTheme.labelLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MoneyText(a.balance, size: MoneySize.title),
                  Text(
                    a.isLiability ? 'owed' : accountKindLabel(a.kind),
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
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
      SizedBox(
        height: 112,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: accounts.length,
          separatorBuilder: (_, _) => const SizedBox(width: Space.md),
          itemBuilder: (context, i) =>
              SizedBox(width: 148, child: _AccountCard(accounts[i])),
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
            leading: Icon(accountKindIcon(a.kind)),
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
  Widget build(BuildContext context) => SectionCard(
    title: 'Coming up',
    padding: const EdgeInsets.fromLTRB(Space.lg, Space.lg, Space.lg, Space.sm),
    child: Column(
      children: [
        for (final b in vm.upcoming)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(categoryIcon(b.icon)),
            title: Text(b.title),
            subtitle: Text(
              '${shortDate(b.dueOn)} · ${relativeDays(b.dueOn, vm.today)}',
            ),
            trailing: MoneyText(b.amount, role: MoneyRole.expense),
          ),
      ],
    ),
  );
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
    child: Column(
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
