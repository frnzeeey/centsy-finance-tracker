import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../shared/presentation/account_style.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/view_models.dart';
import '../../shared/presentation/widgets.dart';

/// Accounts grouped into what you have and what you owe, each account a
/// wallet card. Groups sit side by side on wide windows.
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
    final addButton = OutlinedButton.icon(
      onPressed: () => showPrototypeNotice(context, 'Adding accounts'),
      icon: const Icon(Symbols.add_rounded),
      label: const Text('Add account'),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Accounts'),
        actions: const [SampleDataTag()],
      ),
      body: PageBody(
        child: LayoutBuilder(
          builder: (context, box) {
            final have = _AccountGroup(
              title: 'What you have',
              caption: 'Cash, e-wallets and bank accounts',
              accounts: assets,
            );
            final owe = _AccountGroup(
              title: 'What you owe',
              caption: 'Credit cards and loans',
              accounts: liabilities,
            );
            if (box.maxWidth < 900) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  have,
                  const SizedBox(height: Space.xl),
                  owe,
                  const SizedBox(height: Space.xl),
                  addButton,
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: have),
                    const SizedBox(width: Space.xl),
                    Expanded(child: owe),
                  ],
                ),
                const SizedBox(height: Space.xl),
                Align(alignment: Alignment.centerLeft, child: addButton),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// A titled group of wallet cards with its total.
class _AccountGroup extends StatelessWidget {
  const _AccountGroup({
    required this.title,
    required this.caption,
    required this.accounts,
  });

  final String title;
  final String caption;
  final List<AccountSummary> accounts;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final total = Money.sum(accounts.map((a) => a.balance), Currencies.php);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(title, style: t.titleMedium),
              ),
            ),
            MoneyText(total, size: MoneySize.title),
          ],
        ),
        Text(caption, style: t.bodySmall),
        const SizedBox(height: Space.md),
        LayoutBuilder(
          builder: (context, box) {
            // Cards of at least 160 px: two per row on phones.
            final minWidth = 160 * textGrowth(context);
            final cols = (box.maxWidth / minWidth).floor().clamp(1, 4);
            final width = (box.maxWidth - Space.md * (cols - 1)) / cols;
            return Wrap(
              spacing: Space.md,
              runSpacing: Space.md,
              children: [
                for (final a in accounts)
                  SizedBox(
                    width: width,
                    child: walletCardFor(
                      context,
                      a,
                      onTap: () => context.go('/accounts/${a.id}'),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// One account: balance, card details, register with running balance.
/// The summary sits beside the history on wide windows.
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
            icon: Symbols.help_rounded,
            title: 'Account not found',
            message: 'It may have been deleted.',
          ),
        ),
      );
    }
    final a = vm.account;
    final theme = Theme.of(context);
    final c = context.centsy;
    final today = ref.watch(dashboardProvider).today;
    final tint = accountKindTint(c, a.kind);

    // Tinted like the account's wallet card; actions stay outside it on
    // the plain background.
    final header = Container(
      padding: const EdgeInsets.all(Space.xl),
      decoration: BoxDecoration(
        color: tintContainer(c, tint),
        borderRadius: Radii.lgAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(accountKindIcon(a.kind), size: IconSizes.md, color: tint),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Text(
                  [accountKindLabel(a.kind), ?a.institution].join(' · '),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: c.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.lg),
          Text(
            a.isLiability ? 'Amount owed' : 'Balance',
            style: theme.textTheme.labelLarge,
          ),
          MoneyText(a.balance, size: MoneySize.display),
          if (a.creditLimit != null) ...[
            const SizedBox(height: Space.lg),
            _CreditCardSummary(account: a, today: today),
          ],
        ],
      ),
    );

    final actions = Wrap(
      spacing: Space.sm,
      runSpacing: Space.sm,
      children: [
        FilledButton.icon(
          onPressed: () => context.push('/add'),
          icon: const Icon(Symbols.add_rounded),
          label: const Text('Add'),
        ),
        OutlinedButton.icon(
          onPressed: () => showPrototypeNotice(context, 'Transfers'),
          icon: const Icon(Symbols.swap_horiz_rounded),
          label: Text(a.isLiability ? 'Pay' : 'Transfer'),
        ),
        OutlinedButton.icon(
          onPressed: () => showPrototypeNotice(context, 'Reconciliation'),
          icon: const Icon(Symbols.fact_check_rounded),
          label: const Text('Reconcile'),
        ),
      ],
    );

    final history = SectionCard(
      title: 'History',
      padding: const EdgeInsets.fromLTRB(
        Space.lg,
        Space.lg,
        Space.sm,
        Space.sm,
      ),
      child: vm.register.isEmpty
          ? const EmptyState(
              icon: Symbols.receipt_long_rounded,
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
    );

    return Scaffold(
      appBar: AppBar(title: Text(a.name), actions: const [SampleDataTag()]),
      body: PageBody(
        child: LayoutBuilder(
          builder: (context, box) {
            final summary = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                const SizedBox(height: Space.md),
                actions,
              ],
            );
            if (box.maxWidth < 900) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  summary,
                  const SizedBox(height: Space.xl),
                  history,
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 2, child: summary),
                const SizedBox(width: Space.xl),
                Expanded(flex: 3, child: history),
              ],
            );
          },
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
              backgroundColor: c.surface,
            ),
          ),
        ),
        const SizedBox(height: Space.md),
        StatGroup(
          items: [
            StatItem('Available credit', available),
            StatItem('Credit limit', limit, role: MoneyRole.muted),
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
