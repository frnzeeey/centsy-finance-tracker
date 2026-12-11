import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../debts/presentation/debt_screens.dart';
import '../../debts/presentation/debt_view_model.dart';
import '../../entitlements/entitlement_service.dart';
import '../../entitlements/presentation/upgrade_sheet.dart';
import '../../goals/presentation/goal_sheets.dart' show runUndo;
import '../../reconciliation/presentation/reconcile_providers.dart';
import '../../reconciliation/presentation/reconcile_screen.dart'
    show reconcilePath;
import '../../reconciliation/presentation/reconcile_view_model.dart';
import '../../shared/presentation/account_style.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/view_models.dart';
import '../../shared/presentation/widgets.dart';
import '../../transactions/presentation/add_transaction_screen.dart'
    show payIntoLocation;
import '../data/account_repository.dart';
import 'account_limit.dart';
import 'card_view_model.dart';

/// Accounts grouped into what you have and what you owe, each account a
/// wallet card. Groups sit side by side on wide windows.
class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Accounts')),
    // Previous values stay on screen while they reload after a change.
    body: switch ((
      ref.watch(accountListProvider),
      ref.watch(debtsViewModelProvider),
    )) {
      (AsyncValue(value: final all?), AsyncValue(value: final debts?)) =>
        _AccountsBody(
          all,
          debts,
          limit: ref
              .watch(entitlementServiceProvider)
              .limit(Feature.activeAccounts),
          base: ref.watch(baseCurrencyProvider).value,
          // Group totals count other currencies at today's rates (M4.4b).
          rates: (ref.watch(rateBookProvider).value ?? RateBook.empty).on(
            ref.watch(todayProvider),
          ),
        ),
      (AsyncValue(hasError: true), _) ||
      (_, AsyncValue(hasError: true)) => Center(
        child: ErrorState(
          title: "Couldn't load your accounts",
          message: 'Your data is safe. Try again.',
          onRetry: () {
            ref
              ..invalidate(accountStatesProvider)
              ..invalidate(debtStatesProvider);
          },
        ),
      ),
      _ => const PageBody(child: SkeletonRows()),
    },
  );
}

class _AccountsBody extends StatelessWidget {
  const _AccountsBody(
    this.all,
    this.debts, {
    required this.limit,
    required this.base,
    required this.rates,
  });
  final List<AccountSummary> all;

  /// The plan's limit of active asset accounts; null when unlimited.
  final int? limit;

  /// The main currency group totals are in; null while it loads (no
  /// totals shown).
  final Currency? base;
  final RateProvider rates;

  /// Open debts: their accounts are shown in the Debts section instead of
  /// the account groups.
  final DebtsViewModel debts;

  @override
  Widget build(BuildContext context) {
    final addButton = OutlinedButton.icon(
      onPressed: () => context.push('/accounts/new'),
      icon: const Icon(Symbols.add_rounded),
      label: const Text('Add account'),
    );
    if (all.isEmpty) {
      return Center(
        child: EmptyState(
          icon: Symbols.account_balance_wallet_rounded,
          title: 'No accounts yet',
          message:
              'Add your first account. Start with the cash in your wallet.',
          action: FilledButton.icon(
            onPressed: () => context.push('/accounts/new'),
            icon: const Icon(Symbols.add_rounded),
            label: const Text('Add account'),
          ),
        ),
      );
    }
    final debtAccounts = debts.accountIds;
    final active = [
      for (final a in all)
        if (!a.isArchived && !debtAccounts.contains(a.id)) a,
    ];
    final counter = AccountPlanCounter(LimitUsage(countedAccounts(all), limit));
    final debtsSection = DebtsSection(debts);
    final archived = [
      for (final a in all)
        if (a.isArchived) a,
    ];
    final assets = [
      for (final a in active)
        if (!a.isLiability) a,
    ];
    final liabilities = [
      for (final a in active)
        if (a.isLiability) a,
    ];
    final archivedSection = archived.isEmpty
        ? null
        : _AccountGroup(
            title: 'Archived',
            caption: 'Hidden from lists and pickers; history kept',
            accounts: archived,
            base: null,
            rates: rates,
          );

    return PageBody(
      child: LayoutBuilder(
        builder: (context, box) {
          final have = _AccountGroup(
            title: 'What you have',
            caption: 'Cash, e-wallets and bank accounts',
            accounts: assets,
            base: base,
            rates: rates,
          );
          final owe = _AccountGroup(
            title: 'What you owe',
            caption: 'Credit cards and loans',
            accounts: liabilities,
            base: base,
            rates: rates,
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
                if (limit != null) ...[
                  const SizedBox(height: Space.md),
                  counter,
                ],
                const SizedBox(height: Space.xxl),
                debtsSection,
                if (archivedSection != null) ...[
                  const SizedBox(height: Space.xxl),
                  archivedSection,
                ],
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
              if (limit != null) ...[const SizedBox(height: Space.md), counter],
              const SizedBox(height: Space.xxl),
              debtsSection,
              if (archivedSection != null) ...[
                const SizedBox(height: Space.xxl),
                archivedSection,
              ],
            ],
          );
        },
      ),
    );
  }
}

/// A titled group of wallet cards with its total in [base]: other
/// currencies count at [rates]; those without a rate are named under it,
/// never added one to one (FINANCIAL_ENGINE §6).
class _AccountGroup extends StatelessWidget {
  const _AccountGroup({
    required this.title,
    required this.caption,
    required this.accounts,
    required this.base,
    required this.rates,
  });

  final String title;
  final String caption;
  final List<AccountSummary> accounts;

  /// The total's currency; null for no total (while it loads, and for
  /// Archived, which mixes assets and liabilities).
  final Currency? base;
  final RateProvider rates;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final currency = base;
    final total = currency == null
        ? null
        : CurrencyTotals.of(
            accounts.map((a) => a.balance),
          ).convert(currency, rates);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: title,
          caption: caption,
          trailing: total == null
              ? null
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: MoneyText(total.known, size: MoneySize.title),
                ),
        ),
        if (total != null && total.unconverted.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              start: Space.xs,
              bottom: Space.sm,
            ),
            child: Text(
              'Plus '
              '${total.unconverted.map(MoneyFormatter().format).join(', ')}'
              ' (no exchange rate yet)',
              style: t.bodySmall,
            ),
          ),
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
/// The summary sits beside the history on wide windows. An account that
/// holds a debt shows the debt instead (ADR-037: one page per account).
///
/// The register shows the newest [registerPageSize] transactions (whole
/// days) and loads more with "Show earlier" (M7.3).
class AccountDetailScreen extends ConsumerStatefulWidget {
  const AccountDetailScreen({required this.accountId, super.key});

  final String accountId;

  @override
  ConsumerState<AccountDetailScreen> createState() =>
      _AccountDetailScreenState();
}

class _AccountDetailScreenState extends ConsumerState<AccountDetailScreen> {
  int _count = registerPageSize;

  /// The register shown before "Show earlier": kept on screen while the
  /// longer one loads.
  AccountDetailViewModel? _shown;

  String get accountId => widget.accountId;

  @override
  void didUpdateWidget(AccountDetailScreen old) {
    super.didUpdateWidget(old);
    if (old.accountId != widget.accountId) {
      _count = registerPageSize;
      _shown = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final debt = ref.watch(debtOfAccountProvider(accountId));
    // The previous value is kept while it reloads after a change.
    if (debt.value case final item?) return DebtDetailScreen(item);
    return _plainAccount(
      context,
      loadingDebt: !debt.hasValue && !debt.hasError,
    );
  }

  Widget _plainAccount(BuildContext context, {required bool loadingDebt}) {
    var detail = ref.watch(
      accountDetailLiveProvider((accountId: accountId, count: _count)),
    );
    if (detail.isLoading && !detail.hasValue && _shown != null) {
      detail = AsyncData(_shown);
    } else if (detail.hasValue) {
      _shown = detail.value;
    }
    return detail.when(
      data: (vm) => loadingDebt
          ? Scaffold(
              appBar: AppBar(),
              body: const PageBody(child: SkeletonRows()),
            )
          : vm == null
          ? Scaffold(
              appBar: AppBar(title: const Text('Account')),
              body: const Center(
                child: EmptyState(
                  icon: Symbols.help_rounded,
                  title: 'Account not found',
                  message: 'It may have been deleted.',
                ),
              ),
            )
          : _AccountDetail(
              vm,
              onShowEarlier: () => setState(() => _count += registerPageSize),
            ),
      loading: () => Scaffold(
        appBar: AppBar(),
        body: const PageBody(child: SkeletonRows()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('Account')),
        body: Center(
          child: ErrorState(
            title: "Couldn't load this account",
            message: 'Your data is safe. Try again.',
            onRetry: () => ref.invalidate(accountStatesProvider),
          ),
        ),
      ),
    );
  }
}

enum _AccountAction { edit, archive, unarchive, delete }

class _AccountDetail extends ConsumerWidget {
  const _AccountDetail(this.vm, {required this.onShowEarlier});
  final AccountDetailViewModel vm;

  /// Loads older register rows (shown while [vm] has more).
  final VoidCallback onShowEarlier;

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    _AccountAction action,
  ) async {
    final a = vm.account;
    final repo = ref.read(accountRepositoryProvider);
    final profile = ref.read(profileIdProvider);
    final limit = ref
        .read(entitlementServiceProvider)
        .limit(Feature.activeAccounts);
    final messenger = ScaffoldMessenger.of(context);
    switch (action) {
      case _AccountAction.edit:
        await context.push('/accounts/${a.id}/edit');
      case _AccountAction.archive:
        await repo.setArchived(profile, a.id, archived: true);
        if (!context.mounted) return;
        showToast(
          context,
          '${a.name} archived',
          tone: ToastTone.success,
          actionLabel: 'Undo',
          onAction: () => runUndo(
            messenger,
            () => repo.setArchived(profile, a.id, archived: false),
            failed: limit == null
                ? "Couldn't undo. Nothing was changed."
                : "Couldn't bring it back. ${accountLimitText(limit)}",
          ),
        );
      case _AccountAction.unarchive:
        try {
          await repo.setArchived(profile, a.id, archived: false);
        } on AccountValidationException catch (e) {
          if (!context.mounted) return;
          if (e.violation == AccountViolation.limitReached) {
            await showUpgradeSheet(context, reason: accountLimitText(limit));
            return;
          }
          showToast(
            context,
            "Couldn't bring it back. Nothing was changed.",
            tone: ToastTone.problem,
          );
          return;
        }
        if (!context.mounted) return;
        showToast(context, '${a.name} is back in your lists');
      case _AccountAction.delete:
        if (await repo.isUsed(a.id)) {
          if (!context.mounted) return;
          final archive = await showGlassDialog<bool>(
            context: context,
            builder: (d) => GlassDialog(
              title: '${a.name} has history',
              message:
                  "Accounts with transactions can't be deleted, so your "
                  'history stays complete. Archive it to hide it instead.',
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(d, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(d, true),
                  child: const Text('Archive'),
                ),
              ],
            ),
          );
          if (archive ?? false) {
            if (!context.mounted) return;
            await _act(context, ref, _AccountAction.archive);
          }
          return;
        }
        if (!context.mounted) return;
        final confirmed = await showGlassDialog<bool>(
          context: context,
          builder: (d) => GlassDialog(
            title: 'Delete ${a.name}?',
            message: 'It has no transactions. This cannot be undone.',
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(d, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
        if (!(confirmed ?? false) || !context.mounted) return;
        await repo.delete(profile, a.id);
        if (!context.mounted) return;
        context.go('/accounts');
        showToast(context, '${a.name} deleted');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = vm.account;
    final theme = Theme.of(context);
    final c = context.centsy;
    final tint = accountKindTint(c, a.kind);
    // A card's statement, due date and credit (M4.2b); null while it
    // loads, or for other accounts.
    final card = a.kind == AccountKind.creditCard
        ? (ref.watch(cardStatusesProvider).value?[a.id])
        : null;
    // In progress or last finished (M4.3b); nothing while it loads.
    final reconciliation =
        ref.watch(accountReconciliationProvider(a.id)).value ??
        const AccountReconciliation();

    // The page's one figure (redesign v2 D6): what is in the account, or
    // owed on it; a card's credit and statement below it. The type's
    // icon and tint come before it, like its wallet card; actions stay
    // outside it on the canvas.
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: Space.xs,
            bottom: Space.md,
          ),
          child: Row(
            children: [
              CategoryIcon(accountKindIcon(a.kind), tint: tint, size: 32),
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
        ),
        HeroStage(
          label: a.isLiability ? 'Amount owed' : 'Balance',
          amount: a.balance,
          footer:
              a.kind == AccountKind.creditCard &&
                  (card != null || a.creditLimit != null)
              ? _CreditCardSummary(account: a, status: card)
              : null,
        ),
      ],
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
          onPressed: a.isLiability
              ? () => context.push(
                  payIntoLocation(a.id, amount: cardPayAmount(card)),
                )
              : () => showPrototypeNotice(context, 'Transfers'),
          icon: const Icon(Symbols.swap_horiz_rounded),
          label: Text(a.isLiability ? 'Pay' : 'Transfer'),
        ),
        OutlinedButton.icon(
          onPressed: () => context.push(reconcilePath(a.id)),
          icon: const Icon(Symbols.fact_check_rounded),
          label: Text(reconcileButtonLabel(reconciliation)),
        ),
      ],
    );
    final reconcileNote = reconcileCaption(reconciliation);

    // The register as one list group, rows separated under their text.
    final group = ListGroup(
      title: 'History',
      dividerIndent: ListGroup.iconRowIndent,
      children: vm.register.isEmpty
          ? const [
              Padding(
                padding: EdgeInsets.symmetric(vertical: Space.lg),
                child: EmptyState(
                  icon: Symbols.receipt_long_rounded,
                  title: 'No transactions yet',
                  message: 'Transactions in this account will appear here.',
                ),
              ),
            ]
          : [
              for (final r in vm.register)
                TransactionRow(
                  item: r.transaction,
                  showAccount: false,
                  // Wraps rather than overflowing on a narrow phone at 200 %
                  // text (M7.5).
                  trailingCaption: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        a.isLiability ? 'owed ' : 'bal. ',
                        // Not "bal" (M7.5).
                        semanticsLabel: a.isLiability
                            ? 'owed after'
                            : 'balance after',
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
    );

    // Older rows load on request: an account can hold tens of thousands.
    final history = vm.hasMore
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              group,
              const SizedBox(height: Space.sm),
              Center(
                child: TextButton.icon(
                  onPressed: onShowEarlier,
                  icon: const Icon(Symbols.expand_more_rounded),
                  label: const Text('Show earlier transactions'),
                ),
              ),
            ],
          )
        : group;

    return Scaffold(
      appBar: AppBar(
        title: Text(a.name),
        actions: [
          PopupMenuButton<_AccountAction>(
            tooltip: 'Account actions',
            icon: const Icon(Symbols.more_vert_rounded),
            onSelected: (action) => _act(context, ref, action),
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: _AccountAction.edit,
                child: Text('Edit'),
              ),
              if (a.isArchived)
                const PopupMenuItem(
                  value: _AccountAction.unarchive,
                  child: Text('Unarchive'),
                )
              else
                const PopupMenuItem(
                  value: _AccountAction.archive,
                  child: Text('Archive'),
                ),
              const PopupMenuItem(
                value: _AccountAction.delete,
                child: Text('Delete'),
              ),
            ],
          ),
        ],
      ),
      body: PageBody(
        child: LayoutBuilder(
          builder: (context, box) {
            final summary = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                const SizedBox(height: Space.md),
                actions,
                if (reconcileNote != null) ...[
                  const SizedBox(height: Space.sm),
                  Text(
                    reconcileNote,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                ],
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

/// A credit card's credit, statement and payment (M4.2b, ADR-038):
/// available credit against the limit, the last statement and what is left
/// to pay of it, and when it is due. [status] is null while it loads.
class _CreditCardSummary extends StatelessWidget {
  const _CreditCardSummary({required this.account, required this.status});

  final AccountSummary account;
  final CardStatus? status;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final s = status;
    final limit = account.creditLimit;
    final used = limit == null
        ? null
        : s?.usedBasisPoints == null
        ? budgetPercent(account.balance, limit) ?? 0
        : s!.usedBasisPoints! ~/ 100;
    final available =
        s?.availableCredit ?? (limit == null ? null : limit - account.balance);
    final over = s?.overLimit;
    final statement = s?.statement;
    final payment = s == null ? null : cardPaymentText(s);
    final caption = s == null ? null : cardStatementCaption(s);
    final overdue = s?.overdue ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (limit != null && used != null && available != null) ...[
          // The card's credit as the split (redesign v2 D6): used against
          // still available, the cent at the seam. Over the limit, the
          // used side fills the bar.
          Semantics(
            label: 'Credit used: $used percent of limit',
            excludeSemantics: true,
            child: SplitBar(
              first: limit - available,
              second: available,
              firstLabel: 'Used',
              secondLabel: 'Available',
              firstColor: used >= 80 ? c.warning : c.primary,
            ),
          ),
          const SizedBox(height: Space.md),
          StatGroup(
            items: [
              StatItem(
                'Available credit',
                available,
                role: available.isNegative
                    ? MoneyRole.problem
                    : MoneyRole.balance,
              ),
              StatItem('Credit limit', limit, role: MoneyRole.muted),
            ],
          ),
          if (over != null) ...[
            const SizedBox(height: Space.xs),
            Text(
              'Over the limit by ${MoneyFormatter().format(over)}',
              style: t.bodyMedium?.copyWith(color: c.error),
            ),
          ],
        ],
        if (statement != null) ...[
          if (limit != null) const SizedBox(height: Space.lg),
          StatGroup(
            items: [
              StatItem('Statement balance', statement.balance),
              StatItem(
                'Left to pay',
                statement.remaining,
                role: overdue ? MoneyRole.problem : MoneyRole.balance,
              ),
            ],
          ),
        ],
        if (payment != null) ...[
          const SizedBox(height: Space.md),
          Text(
            payment,
            style: t.bodyMedium?.copyWith(color: overdue ? c.error : null),
          ),
        ],
        if (caption != null) ...[
          const SizedBox(height: Space.xs),
          Text(caption, style: t.bodySmall?.copyWith(color: c.textSecondary)),
        ],
      ],
    );
  }
}
