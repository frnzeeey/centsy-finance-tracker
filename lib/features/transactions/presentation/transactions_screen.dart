import 'dart:async';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/view_models.dart';
import '../../shared/presentation/widgets.dart';

enum TxFilter { all, expenses, income, transfers }

extension on TxFilter {
  String get label => switch (this) {
    TxFilter.all => 'All',
    TxFilter.expenses => 'Expenses',
    TxFilter.income => 'Income',
    TxFilter.transfers => 'Transfers',
  };

  bool matches(TxKind k) => switch (this) {
    TxFilter.all => true,
    TxFilter.expenses => k == TxKind.expense || k == TxKind.refund,
    TxFilter.income => k == TxKind.income,
    TxFilter.transfers => k == TxKind.transfer,
  };
}

/// Search + filters + day-grouped list. Wide windows show a details pane
/// beside the list (master–detail, DESIGN_SYSTEM §5); phones open a sheet.
class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({this.initialSelectedId, super.key});

  final String? initialSelectedId;

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  String _query = '';
  TxFilter _filter = TxFilter.all;
  late String? _selectedId = widget.initialSelectedId;

  @override
  void didUpdateWidget(TransactionsScreen old) {
    super.didUpdateWidget(old);
    if (widget.initialSelectedId != old.initialSelectedId &&
        widget.initialSelectedId != null) {
      _selectedId = widget.initialSelectedId;
    }
  }

  List<TransactionListItem> _visible(List<TransactionListItem> all) {
    final q = _query.trim().toLowerCase();
    return [
      for (final t in all)
        if (_filter.matches(t.kind) &&
            (q.isEmpty ||
                t.title.toLowerCase().contains(q) ||
                t.category.toLowerCase().contains(q) ||
                t.account.toLowerCase().contains(q)))
          t,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(transactionListProvider);
    final today = ref.watch(todayProvider);
    final all = async.value;
    if (all == null || all.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Transactions')),
        body: switch ((all, async.hasError)) {
          (null, true) => Center(
            child: ErrorState(
              title: "Couldn't load your transactions",
              message: 'Your data is safe. Try again.',
              onRetry: () => ref.invalidate(allActivityProvider),
            ),
          ),
          (null, _) => const PageBody(child: SkeletonRows(count: 8)),
          _ => Center(
            child: EmptyState(
              icon: Symbols.receipt_long_rounded,
              title: 'No transactions yet',
              message: 'Everything you record appears here, newest first.',
              action: FilledButton.icon(
                onPressed: () => context.push('/add'),
                icon: const Icon(Symbols.add_rounded),
                label: const Text('Add a transaction'),
              ),
            ),
          ),
        },
      );
    }
    final items = _visible(all);
    final selected = all.where((t) => t.id == _selectedId).firstOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Transactions')),
      body: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 900;
          final list = _List(
            items: items,
            today: today,
            selectedId: wide ? _selectedId : null,
            query: _query,
            filter: _filter,
            onQuery: (q) => setState(() => _query = q),
            onFilter: (f) => setState(() => _filter = f),
            onTap: (t) {
              if (wide) {
                setState(() => _selectedId = t.id);
              } else {
                showCentsySheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Space.xl,
                        0,
                        Space.xl,
                        Space.xl,
                      ),
                      child: TransactionDetails(
                        item: t,
                        today: today,
                        inSheet: true,
                      ),
                    ),
                  ),
                );
              }
            },
          );
          if (!wide) return list;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: list),
              const VerticalDivider(width: 1),
              SizedBox(
                width: 380,
                child: selected == null
                    ? const Center(
                        child: EmptyState(
                          icon: Symbols.receipt_long_rounded,
                          title: 'No transaction selected',
                          message:
                              'Choose one from the list to see its details.',
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(Space.xl),
                        child: TransactionDetails(item: selected, today: today),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _List extends StatelessWidget {
  const _List({
    required this.items,
    required this.today,
    required this.selectedId,
    required this.query,
    required this.filter,
    required this.onQuery,
    required this.onFilter,
    required this.onTap,
  });

  final List<TransactionListItem> items;
  final CalendarDate today;
  final String? selectedId;
  final String query;
  final TxFilter filter;
  final ValueChanged<String> onQuery;
  final ValueChanged<TxFilter> onFilter;
  final ValueChanged<TransactionListItem> onTap;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    CalendarDate? day;
    for (final t in items) {
      if (t.date != day) {
        day = t.date;
        rows.add(
          _DayHeader(
            label: dayLabel(t.date, today),
            spent: spentOn(t.date, items),
          ),
        );
      }
      rows.add(
        TransactionRow(
          item: t,
          selected: t.id == selectedId,
          onTap: () => onTap(t),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(
        Space.lg,
        Space.sm,
        Space.lg,
        Space.xxl + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Symbols.search_rounded),
            hintText: 'Search payee, category or account',
          ),
          onChanged: onQuery,
        ),
        const SizedBox(height: Space.md),
        FilterPills<TxFilter>(
          values: TxFilter.values,
          selected: filter,
          labelOf: (f) => f.label,
          onSelected: onFilter,
        ),
        if (items.isEmpty)
          const EmptyState(
            icon: Symbols.search_off_rounded,
            title: 'Nothing found',
            message: 'Try another word or filter.',
          )
        else
          ...rows,
      ],
    );
  }
}

/// Total spent on [date] among [items]: expenses less refunds; transfers
/// and income are not spending. Null when nothing was spent.
Money? spentOn(CalendarDate date, List<TransactionListItem> items) {
  var total = Money.zero(Currencies.php);
  var any = false;
  for (final t in items) {
    if (t.date != date) continue;
    if (t.kind == TxKind.expense) {
      total += t.amount;
      any = true;
    } else if (t.kind == TxKind.refund) {
      total -= t.amount;
      any = true;
    }
  }
  return any && total.isPositive ? total : null;
}

/// Day group header: the day, and what was spent that day.
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label, required this.spent});

  final String label;
  final Money? spent;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Space.sm,
        Space.xl,
        Space.sm,
        Space.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                label,
                style: t.titleSmall?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ),
          if (spent != null)
            Semantics(
              label: 'Spent that day',
              child: MoneyText(
                spent!,
                size: MoneySize.small,
                role: MoneyRole.expense,
                style: TextStyle(color: c.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}

/// Details of one transaction (pane on desktop, sheet on phones).
class TransactionDetails extends ConsumerWidget {
  const TransactionDetails({
    required this.item,
    required this.today,
    this.inSheet = false,
    super.key,
  });

  final TransactionListItem item;
  final CalendarDate today;

  /// Shown in a bottom sheet (phones): actions close it first, so it never
  /// shows a stale copy.
  final bool inSheet;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ledger = ref.read(ledgerServiceProvider);
    final profile = ref.read(profileIdProvider);
    final messenger = ScaffoldMessenger.of(context);
    if (inSheet) Navigator.of(context).pop();
    try {
      await ledger.delete(profile, item.id);
      if (!messenger.mounted) return;
      showToastWith(
        messenger,
        'Transaction deleted',
        actionLabel: 'Undo',
        onAction: () => unawaited(ledger.restore(profile, item.id)),
      );
    } on LedgerValidationException catch (e) {
      if (!messenger.mounted) return;
      showToastWith(
        messenger,
        e.violation == LedgerViolation.reconciledLocked
            ? "Reconciled transactions can't be deleted."
            : "Couldn't delete it. Nothing was changed.",
        tone: ToastTone.problem,
      );
    }
  }

  /// Opens [path] above everything, closing the sheet first on phones.
  void _open(BuildContext context, String path) {
    final router = GoRouter.of(context);
    if (inSheet) Navigator.of(context).pop();
    unawaited(router.push(path));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final role = switch (item.kind) {
      TxKind.expense => MoneyRole.expense,
      TxKind.income || TxKind.refund => MoneyRole.income,
      TxKind.transfer || TxKind.balance => MoneyRole.balance,
    };
    final type = switch (item.kind) {
      TxKind.expense => 'Expense',
      TxKind.income => 'Income',
      TxKind.transfer => 'Transfer (not spending)',
      TxKind.refund => 'Refund',
      TxKind.balance => 'Balance (not income or spending)',
    };
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(label, style: theme.textTheme.bodySmall),
          ),
          Expanded(child: Text(value, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(item.title, style: theme.textTheme.titleLarge),
        const SizedBox(height: Space.xs),
        MoneyText(item.amount, role: role, size: MoneySize.display),
        const SizedBox(height: Space.md),
        const Divider(),
        row('Date', dayLabel(item.date, today)),
        row('Category', item.category),
        row('Account', item.account),
        row('Type', type),
        if (item.note != null) row('Note', item.note!),
        const SizedBox(height: Space.lg),
        Row(
          children: [
            if (item.editable) ...[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      _open(context, '/transactions/${item.id}/edit'),
                  icon: const Icon(Symbols.edit_rounded),
                  label: const Text('Edit'),
                ),
              ),
              const SizedBox(width: Space.md),
            ],
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _delete(context, ref),
                icon: const Icon(Symbols.delete_rounded),
                label: const Text('Delete'),
              ),
            ),
          ],
        ),
        if (item.kind == TxKind.expense) ...[
          const SizedBox(height: Space.sm),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () =>
                  _open(context, '/transactions/${item.id}/refund'),
              icon: const Icon(Symbols.undo_rounded),
              label: const Text('Record a refund'),
            ),
          ),
        ],
      ],
    );
  }
}
