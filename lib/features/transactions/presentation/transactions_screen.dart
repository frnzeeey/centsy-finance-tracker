import 'dart:async';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../attachments/presentation/attachments_section.dart';
import '../../reconciliation/presentation/reconciled_change.dart';
import '../../shared/presentation/live_view_models.dart';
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

  /// Stored types shown under this filter (null: everything). Matches
  /// [txKindOf]: refunds count with expenses; card payments, FX and debt
  /// movements with transfers; balance entries only under All.
  Set<TransactionType>? get types => switch (this) {
    TxFilter.all => null,
    TxFilter.expenses => {TransactionType.expense, TransactionType.refund},
    TxFilter.income => {TransactionType.income},
    TxFilter.transfers => {
      TransactionType.transfer,
      TransactionType.cardPayment,
      TransactionType.fx,
      TransactionType.debtLend,
      TransactionType.debtCollect,
      TransactionType.debtBorrow,
      TransactionType.debtRepay,
    },
  };
}

/// What the list asks for: a filter, a search, and how many rows at least.
typedef TransactionPageKey = ({TxFilter filter, String search, int count});

/// One window of the transaction list (whole days, newest first).
final transactionPageProvider =
    StreamProvider.family<
      ({List<TransactionListItem> items, bool hasMore}),
      TransactionPageKey
    >(
      (ref, key) => ref
          .watch(activityQueryProvider)
          .watchActivityPage(
            ref.watch(profileIdProvider),
            minCount: key.count,
            types: key.filter.types,
            search: key.search,
          )
          .map(
            (p) => (
              items: [for (final a in p.items) listItemOf(a)],
              hasMore: p.hasMore,
            ),
          ),
    );

/// Rows loaded per step; more load as the end of the list comes near.
const transactionPageSize = 150;

/// Search + filters + day-grouped list, loaded a page at a time so very
/// long histories (tens of thousands) stay fast. Wide windows show a table
/// with a details pane beside it (master–detail, DESIGN_SYSTEM §5); phones
/// open a sheet.
class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({this.initialSelectedId, super.key});

  final String? initialSelectedId;

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  TxFilter _filter = TxFilter.all;
  String _search = '';
  int _count = transactionPageSize;
  Timer? _debounce;
  late String? _selectedId = widget.initialSelectedId;
  final _scroll = ScrollController();

  /// The last rows shown, kept while a bigger page loads (no flash).
  ({List<TransactionListItem> items, bool hasMore})? _shown;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
  }

  @override
  void didUpdateWidget(TransactionsScreen old) {
    super.didUpdateWidget(old);
    if (widget.initialSelectedId != old.initialSelectedId &&
        widget.initialSelectedId != null) {
      _selectedId = widget.initialSelectedId;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  TransactionPageKey get _key =>
      (filter: _filter, search: _search, count: _count);

  void _maybeLoadMore() {
    final shown = _shown;
    if (shown == null || !shown.hasMore || !_scroll.hasClients) return;
    // Ask for the next page well before the end is reached.
    if (_scroll.position.extentAfter < 1200 && shown.items.length >= _count) {
      setState(() => _count += transactionPageSize);
    }
  }

  void _onSearch(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() {
        _search = q;
        _count = transactionPageSize;
      });
    });
  }

  void _onFilter(TxFilter f) => setState(() {
    _filter = f;
    _count = transactionPageSize;
  });

  /// Arrow keys move the selection on wide windows.
  KeyEventResult _onKey(KeyEvent event, List<TransactionListItem> items) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => 1,
      LogicalKeyboardKey.arrowUp => -1,
      _ => 0,
    };
    if (step == 0 || items.isEmpty) return KeyEventResult.ignored;
    final at = items.indexWhere((t) => t.id == _selectedId);
    final next = (at < 0 ? 0 : at + step).clamp(0, items.length - 1);
    setState(() => _selectedId = items[next].id);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(transactionPageProvider(_key));
    final today = ref.watch(todayProvider);
    if (async.value case final page?) _shown = page;
    final shown = _shown;
    final unfiltered = _filter == TxFilter.all && _search.isEmpty;
    if (shown == null || (shown.items.isEmpty && unfiltered)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Transactions')),
        body: switch ((shown, async.hasError)) {
          (null, true) => Center(
            child: ErrorState(
              title: "Couldn't load your transactions",
              message: 'Your data is safe. Try again.',
              onRetry: () => ref.invalidate(transactionPageProvider(_key)),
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
    final items = shown.items;
    final files = ref.watch(attachmentCountsProvider).value ?? const {};

    return Scaffold(
      appBar: AppBar(title: const Text('Transactions')),
      body: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth >= 900;
          final list = _List(
            items: items,
            files: files,
            hasMore: shown.hasMore,
            today: today,
            table: wide,
            controller: _scroll,
            selectedId: wide ? _selectedId : null,
            filter: _filter,
            onQuery: _onSearch,
            onFilter: _onFilter,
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
              Expanded(
                child: Focus(
                  autofocus: true,
                  onKeyEvent: (_, e) => _onKey(e, items),
                  child: list,
                ),
              ),
              const VerticalDivider(width: 1),
              SizedBox(
                width: 380,
                child: _SelectedDetails(id: _selectedId, today: today),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The details pane: the selected transaction, loaded by id (it need not
/// be in the rows loaded so far).
class _SelectedDetails extends ConsumerWidget {
  const _SelectedDetails({required this.id, required this.today});

  final String? id;
  final CalendarDate today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activity = id == null
        ? null
        : ref.watch(activityByIdProvider(id!)).value;
    if (activity == null) {
      return const Center(
        child: EmptyState(
          icon: Symbols.receipt_long_rounded,
          title: 'No transaction selected',
          message: 'Choose one from the list to see its details.',
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Space.xl),
      child: TransactionDetails(item: listItemOf(activity), today: today),
    );
  }
}

/// One entry of the flattened list: a day header or a transaction.
sealed class _Row {}

final class _HeaderRow extends _Row {
  _HeaderRow(this.date, this.spent);
  final CalendarDate date;
  final List<Money> spent;
}

final class _TxRow extends _Row {
  _TxRow(this.item);
  final TransactionListItem item;
}

class _List extends StatelessWidget {
  const _List({
    required this.items,
    required this.hasMore,
    required this.files,
    required this.today,
    required this.table,
    required this.controller,
    required this.selectedId,
    required this.filter,
    required this.onQuery,
    required this.onFilter,
    required this.onTap,
  });

  final List<TransactionListItem> items;
  final bool hasMore;

  /// Files per transaction id (the paperclip mark).
  final Map<String, int> files;
  final CalendarDate today;

  /// Dense columns (wide windows) instead of two-line rows.
  final bool table;
  final ScrollController controller;
  final String? selectedId;
  final TxFilter filter;
  final ValueChanged<String> onQuery;
  final ValueChanged<TxFilter> onFilter;
  final ValueChanged<TransactionListItem> onTap;

  @override
  Widget build(BuildContext context) {
    // Flattened once per data change; built lazily as it scrolls.
    final rows = <_Row>[];
    CalendarDate? day;
    for (final t in items) {
      if (t.date != day) {
        day = t.date;
        rows.add(_HeaderRow(t.date, spentOn(t.date, items)));
      }
      rows.add(_TxRow(t));
    }
    // Leading widgets: search, filters, optional column headings.
    final lead = <Widget>[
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
      else if (table)
        const _TableHeading(),
    ];
    final total = lead.length + rows.length + (hasMore ? 1 : 0);

    return ListView.builder(
      controller: controller,
      padding: EdgeInsets.fromLTRB(
        Space.lg,
        Space.sm,
        Space.lg,
        Space.xxl + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: total,
      itemBuilder: (context, i) {
        if (i < lead.length) return lead[i];
        final r = i - lead.length;
        if (r >= rows.length) {
          // More is loading (the list asks as the end comes near).
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: Space.lg),
            child: SkeletonRows(count: 2),
          );
        }
        return switch (rows[r]) {
          _HeaderRow(:final date, :final spent) => _DayHeader(
            label: dayLabel(date, today),
            spent: spent,
          ),
          _TxRow(:final item) =>
            table
                ? _TableRow(
                    item: item,
                    hasFiles: files.containsKey(item.id),
                    selected: item.id == selectedId,
                    onTap: () => onTap(item),
                  )
                : TransactionRow(
                    item: item,
                    hasFiles: files.containsKey(item.id),
                    selected: item.id == selectedId,
                    onTap: () => onTap(item),
                  ),
        };
      },
    );
  }
}

/// The table's amount column: fixed (so columns line up row to row) and
/// wide enough for ₱9,999,999.99 at any text size.
double amountColumnWidth(BuildContext context) => 150 * textGrowth(context);

/// Column headings of the wide table.
class _TableHeading extends StatelessWidget {
  const _TableHeading();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(
      context,
    ).textTheme.labelMedium?.copyWith(color: context.centsy.textSecondary);
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Space.sm + 32 + Space.md,
          Space.lg,
          Space.sm,
          0,
        ),
        child: Row(
          children: [
            Expanded(flex: 4, child: Text('Payee', style: t)),
            Expanded(flex: 3, child: Text('Category', style: t)),
            Expanded(flex: 3, child: Text('Account', style: t)),
            SizedBox(
              width: amountColumnWidth(context),
              child: Text('Amount', style: t, textAlign: TextAlign.end),
            ),
          ],
        ),
      ),
    );
  }
}

/// One transaction as a dense table row (wide windows).
class _TableRow extends StatelessWidget {
  const _TableRow({
    required this.item,
    required this.selected,
    required this.onTap,
    this.hasFiles = false,
  });

  final TransactionListItem item;
  final bool selected;
  final VoidCallback onTap;
  final bool hasFiles;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final secondary = t.bodyMedium?.copyWith(color: c.textSecondary);
    final role = switch (item.kind) {
      TxKind.expense => MoneyRole.expense,
      TxKind.income || TxKind.refund => MoneyRole.income,
      TxKind.transfer || TxKind.balance => MoneyRole.muted,
    };
    Widget cell(String text, TextStyle? style) =>
        Text(text, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
    return MergeSemantics(
      child: Material(
        color: selected ? c.primaryContainer : Colors.transparent,
        borderRadius: Radii.mdAll,
        child: InkWell(
          borderRadius: Radii.mdAll,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: TouchTarget.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.sm,
                vertical: Space.xs,
              ),
              child: Row(
                children: [
                  CategoryIcon(
                    categoryIcon(item.categoryIcon),
                    tint: switch (item.kind) {
                      TxKind.expense => c.primary,
                      TxKind.income || TxKind.refund => c.success,
                      TxKind.transfer || TxKind.balance => c.textSecondary,
                    },
                    size: 32,
                  ),
                  const SizedBox(width: Space.md),
                  Expanded(
                    flex: 4,
                    child: Row(
                      children: [
                        Flexible(child: cell(item.title, t.bodyLarge)),
                        if (hasFiles) ...[
                          const SizedBox(width: Space.xs),
                          Icon(
                            Symbols.attach_file_rounded,
                            size: 16,
                            color: c.textSecondary,
                            semanticLabel: 'Has files',
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(flex: 3, child: cell(item.category, secondary)),
                  Expanded(flex: 3, child: cell(item.account, secondary)),
                  SizedBox(
                    width: amountColumnWidth(context),
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: MoneyText(item.amount, role: role),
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

/// Total spent on [date] among [items], per currency: expenses less
/// refunds; transfers and income are not spending. Only positive totals,
/// by currency code; empty when nothing was spent. Currencies are never
/// added together (a day can hold spending in two).
List<Money> spentOn(CalendarDate date, List<TransactionListItem> items) {
  final byCurrency = <Currency, Money>{};
  for (final t in items) {
    if (t.date != date) continue;
    final signed = switch (t.kind) {
      TxKind.expense => t.amount,
      TxKind.refund => -t.amount,
      _ => null,
    };
    if (signed == null) continue;
    byCurrency[signed.currency] =
        (byCurrency[signed.currency] ?? Money.zero(signed.currency)) + signed;
  }
  return [
    for (final m in byCurrency.values)
      if (m.isPositive) m,
  ]..sort((a, b) => a.currency.code.compareTo(b.currency.code));
}

/// Day group header: the day, and what was spent that day.
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label, required this.spent});

  final String label;
  final List<Money> spent;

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
          for (final (i, m) in spent.indexed) ...[
            if (i > 0) const SizedBox(width: Space.sm),
            Semantics(
              label: 'Spent that day',
              child: MoneyText(
                m,
                size: MoneySize.small,
                role: MoneyRole.expense,
                style: TextStyle(color: c.textSecondary),
              ),
            ),
          ],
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
    // A reconciled transaction is deleted only after the user confirms
    // (M4.3b); asked while the sheet is still open.
    final reconciled = await ref
        .read(ledgerRepositoryProvider)
        .hasReconciledEntries(item.id);
    if (!context.mounted) return;
    if (reconciled && !await confirmReconciledChange(context, deleting: true)) {
      return;
    }
    if (!context.mounted) return;
    if (inSheet) Navigator.of(context).pop();
    try {
      if (reconciled) {
        await ref
            .read(reconciliationServiceProvider)
            .deleteReconciled(profile, item.id);
      } else {
        await ledger.delete(profile, item.id);
      }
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
        const Divider(),
        const SizedBox(height: Space.xs),
        AttachmentsSection(transactionId: item.id),
        const SizedBox(height: Space.md),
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
