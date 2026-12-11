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
/// open a sheet. Redesign v2 D5 (DESIGN_SYSTEM §22): a glass header with
/// the search, one segmented filter, and each day as a list group.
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

  /// The search text; kept here so it survives a rebuild of the list.
  final _searchText = TextEditingController();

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
    _searchText.dispose();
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
        appBar: AppBar(title: const Text('Activity')),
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

    // No app bar: the list's own glass header holds the title and search
    // (redesign v2 D5).
    return Scaffold(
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
            searchController: _searchText,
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
                    child: SingleChildScrollView(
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
                child: SafeArea(
                  left: false,
                  child: _SelectedDetails(id: _selectedId, today: today),
                ),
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

/// One day of the list: its date and its transactions, newest first.
typedef _DayItems = ({CalendarDate date, List<TransactionListItem> items});

/// [items] (newest first) cut into days.
List<_DayItems> _daysOf(List<TransactionListItem> items) {
  final days = <_DayItems>[];
  for (final t in items) {
    if (days.isEmpty || days.last.date != t.date) {
      days.add((date: t.date, items: [t]));
    } else {
      days.last.items.add(t);
    }
  }
  return days;
}

/// The list under its glass header (redesign v2 D5): the title collapses
/// and the search stays pinned; the filters scroll with the content, and
/// each day is one list group under its date and what was spent.
///
/// Days are built one at a time as they scroll into view, so very long
/// histories stay fast.
class _List extends StatelessWidget {
  const _List({
    required this.items,
    required this.hasMore,
    required this.files,
    required this.today,
    required this.table,
    required this.controller,
    required this.searchController,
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
  final TextEditingController searchController;
  final String? selectedId;
  final TxFilter filter;
  final ValueChanged<String> onQuery;
  final ValueChanged<TxFilter> onFilter;
  final ValueChanged<TransactionListItem> onTap;

  @override
  Widget build(BuildContext context) {
    // Grouped once per data change; days are built lazily as they scroll.
    final days = _daysOf(items);
    final side = PageBody.sidePadding(context);
    return CustomScrollView(
      controller: controller,
      slivers: [
        GlassHeader(
          title: 'Activity',
          titleSpacing: side,
          bottom: _SearchBar(
            controller: searchController,
            onChanged: onQuery,
            side: side,
            height: _SearchBar.heightFor(context),
          ),
        ),
        SliverToBoxAdapter(
          child: _Filters(filter: filter, onFilter: onFilter, side: side),
        ),
        if (items.isEmpty)
          const SliverToBoxAdapter(
            child: EmptyState(
              icon: Symbols.search_off_rounded,
              title: 'Nothing found',
              message: 'Try another word or filter.',
            ),
          )
        else ...[
          if (table)
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: side),
              sliver: const SliverToBoxAdapter(child: _TableHeading()),
            ),
          // The rows are one traversal group (D10): otherwise reading order
          // puts a row half under the pinned header in the search field's
          // band, and Shift+Tab from the top visible row jumps to the
          // search instead of revealing the rows above it.
          FocusTraversalGroup(
            child: SliverPadding(
              padding: EdgeInsets.fromLTRB(
                side,
                0,
                side,
                Space.xxl + MediaQuery.paddingOf(context).bottom,
              ),
              sliver: SliverList.builder(
                itemCount: days.length + (hasMore ? 1 : 0),
                itemBuilder: (context, i) {
                  if (i >= days.length) {
                    // More is loading (the list asks as the end comes near).
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: Space.lg),
                      child: SkeletonRows(count: 2),
                    );
                  }
                  final day = days[i];
                  return _Day(
                    label: dayLabel(day.date, today),
                    spent: spentOn(day.date, day.items),
                    first: i == 0,
                    table: table,
                    children: [
                      for (final item in day.items)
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
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The search field pinned in the glass header, with a clear button once
/// something is typed.
class _SearchBar extends StatelessWidget implements PreferredSizeWidget {
  const _SearchBar({
    required this.controller,
    required this.onChanged,
    required this.side,
    required this.height,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final double side;
  final double height;

  /// The field (a 24 px line inside 12 px padding, at least a 48 px
  /// target) and the space under it, at the current text size.
  static double heightFor(BuildContext context) {
    final field = MediaQuery.textScalerOf(context).scale(24) + 2 * Space.md;
    return (field < TouchTarget.min ? TouchTarget.min : field) + Space.sm;
  }

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(side, 0, side, Space.sm),
    child: ValueListenableBuilder(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          prefixIcon: const Icon(Symbols.search_rounded),
          hintText: 'Search payee, category or account',
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Symbols.close_rounded),
                  onPressed: () {
                    controller.clear();
                    onChanged('');
                  },
                ),
        ),
      ),
    ),
  );
}

/// The type filters: one segmented control (redesign v2 replaces the
/// pills). Full width on phones; if the labels need more room than that
/// (360 px, large text) the row scrolls sideways, using the page's side
/// padding before any segment is cut off.
class _Filters extends StatelessWidget {
  const _Filters({
    required this.filter,
    required this.onFilter,
    required this.side,
  });

  final TxFilter filter;
  final ValueChanged<TxFilter> onFilter;
  final double side;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.xs),
    child: LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: side),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              // Stretched on phones; its own width on wider windows.
              minWidth: box.maxWidth < 600 ? box.maxWidth - 2 * side : 0,
            ),
            child: CentsySegmented<TxFilter>(
              dense: true,
              segments: [
                for (final f in TxFilter.values)
                  CentsySegment(value: f, label: Text(f.label)),
              ],
              selected: {filter},
              onSelectionChanged: (s) => onFilter(s.single),
            ),
          ),
        ),
      ),
    ),
  );
}

/// One day: its date and what was spent as the header, then its
/// transactions as one list group (hairlines under the text, not the
/// icons).
class _Day extends StatelessWidget {
  const _Day({
    required this.label,
    required this.spent,
    required this.first,
    required this.table,
    required this.children,
  });

  final String label;
  final List<Money> spent;
  final bool first;
  final bool table;
  final List<Widget> children;

  /// Dividers start under the text of table rows (a 32 px icon).
  static const tableIndent = Space.sm + Space.sm + 32 + Space.md;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: first ? Space.lg : Space.xl),
    child: ListGroup(
      title: label,
      trailing: spent.isEmpty ? null : _Spent(spent),
      dividerIndent: table ? tableIndent : ListGroup.iconRowIndent,
      children: children,
    ),
  );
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
        // Over the columns of rows inside a day's list group (its own
        // padding plus the row's).
        padding: const EdgeInsets.fromLTRB(
          _Day.tableIndent,
          Space.lg,
          Space.sm + Space.sm,
          0,
        ),
        child: Row(
          children: [
            // Headings shrink rather than break inside a word in narrow
            // columns ("Categ / ory" at 200 % text, M7.5).
            for (final (flex, name) in [
              (4, 'Payee'),
              (3, 'Category'),
              (3, 'Account'),
            ])
              Expanded(
                flex: flex,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(name, style: t),
                ),
              ),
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

/// What was spent on a day, per currency, at the end of its header.
class _Spent extends StatelessWidget {
  const _Spent(this.spent);

  final List<Money> spent;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    return Wrap(
      alignment: WrapAlignment.end,
      spacing: Space.sm,
      children: [
        for (final m in spent)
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
    final c = context.centsy;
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        // What it was, then the figure as the sheet's centrepiece.
        Row(
          children: [
            CategoryIcon(
              categoryIcon(item.categoryIcon),
              tint: switch (item.kind) {
                TxKind.expense => c.primary,
                TxKind.income || TxKind.refund => c.success,
                TxKind.transfer || TxKind.balance => c.textSecondary,
              },
            ),
            const SizedBox(width: Space.md),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(item.title, style: theme.textTheme.titleLarge),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.lg),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: MoneyText(item.amount, role: role, size: MoneySize.display),
        ),
        const SizedBox(height: Space.lg),
        _Facts([
          ('Date', dayLabel(item.date, today)),
          ('Category', item.category),
          ('Account', item.account),
          ('Type', type),
          if (item.note != null) ('Note', item.note!),
        ]),
        const SizedBox(height: Space.lg),
        AttachmentsSection(transactionId: item.id),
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

/// A transaction's facts as label and value rows between hairlines
/// (redesign v2: a list on the canvas, not a box). Short values sit at the
/// end of their row; a note, which can be long, goes under its label.
/// Each row is heard as one: "Date, Today".
class _Facts extends StatelessWidget {
  const _Facts(this.facts);

  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final label = t.bodyMedium?.copyWith(color: c.textSecondary);
    final value = t.bodyLarge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (name, text)) in facts.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: c.border),
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Space.md),
              child: name == 'Note'
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: label),
                        const SizedBox(height: Space.xs),
                        Text(text, style: value),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: label),
                        const SizedBox(width: Space.lg),
                        Expanded(
                          child: Text(
                            text,
                            style: value,
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ],
    );
  }
}
