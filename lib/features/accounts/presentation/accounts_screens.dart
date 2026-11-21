import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../dashboard/presentation/dashboard_screen.dart'
    show accountKindIcon, accountKindLabel;
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/view_models.dart';
import '../../shared/presentation/widgets.dart';

/// Accounts grouped into what you have and what you owe.
class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(accountsProvider);
    final assets = [
      for (final a in accounts)
        if (!a.isLiability) a,
    ];
    final liabilities = [
      for (final a in accounts)
        if (a.isLiability) a,
    ];
    Money total(List<AccountSummary> xs) =>
        Money.sum(xs.map((a) => a.balance), Currencies.php);

    Widget group(String title, String caption, List<AccountSummary> xs) =>
        SectionCard(
          title: title,
          trailing: MoneyText(total(xs), size: MoneySize.title),
          padding: const EdgeInsets.fromLTRB(
            Space.lg,
            Space.lg,
            Space.lg,
            Space.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(caption, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: Space.xs),
              for (final a in xs)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(accountKindIcon(a.kind)),
                  title: Text(a.name),
                  subtitle: Text(accountKindLabel(a.kind)),
                  trailing: MoneyText(a.balance),
                  onTap: () => context.go('/accounts/${a.id}'),
                ),
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Accounts'),
        actions: const [SampleDataTag()],
      ),
      body: PageBody(
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            group('What you have', 'Cash, e-wallets and bank accounts', assets),
            const SizedBox(height: Space.lg),
            group('What you owe', 'Credit cards and loans', liabilities),
            const SizedBox(height: Space.lg),
            OutlinedButton.icon(
              onPressed: () => showPrototypeNotice(context, 'Adding accounts'),
              icon: const Icon(Icons.add),
              label: const Text('Add account'),
            ),
          ],
        ),
      ),
    );
  }
}

/// One account: balance, card details, register with running balance.
class AccountDetailScreen extends ConsumerWidget {
  const AccountDetailScreen({required this.accountId, super.key});

  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vm = ref.watch(accountDetailProvider(accountId));
    if (vm == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Account')),
        body: const Center(
          child: EmptyState(
            icon: Icons.help_outline,
            title: 'Account not found',
            message: 'It may have been deleted.',
          ),
        ),
      );
    }
    final a = vm.account;
    final theme = Theme.of(context);
    final today = ref.watch(dashboardProvider).today;

    return Scaffold(
      appBar: AppBar(title: Text(a.name), actions: const [SampleDataTag()]),
      body: PageBody(
        maxWidth: 760,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StatTile(
                    label: a.isLiability ? 'Amount owed' : 'Balance',
                    value: a.balance,
                    icon: accountKindIcon(a.kind),
                    large: true,
                    caption: [
                      accountKindLabel(a.kind),
                      ?a.institution,
                    ].join(' · '),
                  ),
                  if (a.creditLimit != null) ...[
                    const SizedBox(height: Space.lg),
                    _CreditCardSummary(account: a, today: today),
                  ],
                  const SizedBox(height: Space.lg),
                  Wrap(
                    spacing: Space.sm,
                    runSpacing: Space.sm,
                    children: [
                      FilledButton.icon(
                        onPressed: () => context.push('/add'),
                        icon: const Icon(Icons.add),
                        label: const Text('Add'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            showPrototypeNotice(context, 'Transfers'),
                        icon: const Icon(Icons.swap_horiz),
                        label: Text(a.isLiability ? 'Pay' : 'Transfer'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            showPrototypeNotice(context, 'Reconciliation'),
                        icon: const Icon(Icons.fact_check_outlined),
                        label: const Text('Reconcile'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.lg),
            SectionCard(
              title: 'History',
              padding: const EdgeInsets.fromLTRB(
                Space.lg,
                Space.lg,
                Space.sm,
                Space.sm,
              ),
              child: vm.register.isEmpty
                  ? const EmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'No transactions yet',
                      message: 'Transactions in this account will appear here.',
                    )
                  : Column(
                      children: [
                        for (final r in vm.register)
                          TransactionRow(
                            item: r.transaction,
                            showAccount: false,
                            trailingCaption: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  a.isLiability ? 'owed ' : 'bal. ',
                                  style: theme.textTheme.bodySmall,
                                ),
                                MoneyText(
                                  r.balanceAfter,
                                  size: MoneySize.small,
                                  role: MoneyRole.muted,
                                ),
                              ],
                            ),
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

class _CreditCardSummary extends StatelessWidget {
  const _CreditCardSummary({required this.account, required this.today});

  final AccountSummary account;
  final CalendarDate today;

  @override
  Widget build(BuildContext context) {
    final limit = account.creditLimit!;
    final available = limit - account.balance;
    final used = budgetPercent(account.balance, limit) ?? 0;
    final c = context.centsy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: 'Credit used: $used percent of limit',
          excludeSemantics: true,
          child: ClipRRect(
            borderRadius: Radii.smAll,
            child: LinearProgressIndicator(
              value: (used.clamp(0, 100)) / 100,
              minHeight: 8,
              color: used >= 80 ? c.warning : c.primary,
              backgroundColor: c.surfaceMuted,
            ),
          ),
        ),
        const SizedBox(height: Space.md),
        Row(
          children: [
            Expanded(
              child: StatTile(label: 'Available credit', value: available),
            ),
            Expanded(
              child: StatTile(
                label: 'Credit limit',
                value: limit,
                role: MoneyRole.muted,
              ),
            ),
          ],
        ),
        if (account.dueOn != null) ...[
          const SizedBox(height: Space.md),
          Text(
            'Payment due ${shortDate(account.dueOn!)} (${relativeDays(account.dueOn!, today)})',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ],
    );
  }
}
