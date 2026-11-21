import 'dart:async';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../ledger/data/activity_query_repository.dart';
import '../../shared/presentation/live_view_models.dart' show txKindOf;
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/view_models.dart';
import '../../shared/presentation/widgets.dart';

/// Location of the add screen preset to [kind] (`/add?kind=income`).
String addTransactionLocation(TxKind kind) =>
    kind == TxKind.expense ? '/add' : '/add?kind=${kind.name}';

/// The add screen's type from its `kind` query value; anything unknown
/// (or a refund, which is recorded from the original expense) is an
/// expense.
TxKind addKindFromQuery(String? value) => switch (value) {
  'income' => TxKind.income,
  'transfer' => TxKind.transfer,
  _ => TxKind.expense,
};

/// New transaction, or editing an existing one ([transactionId]).
class AddTransactionScreen extends ConsumerWidget {
  const AddTransactionScreen({
    this.initialKind = TxKind.expense,
    this.transactionId,
    super.key,
  });

  /// Preselected type (quick actions open it as income or transfer).
  final TxKind initialKind;

  /// The transaction to edit; null for a new one.
  final String? transactionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = transactionId;
    if (id == null) return _TransactionForm(initialKind: initialKind);
    return ref
        .watch(activityByIdProvider(id))
        .when(
          data: (a) => a == null
              ? Scaffold(
                  appBar: AppBar(title: const Text('Edit transaction')),
                  body: const Center(
                    child: EmptyState(
                      icon: Symbols.help_rounded,
                      title: 'Transaction not found',
                      message: 'It may have been deleted.',
                    ),
                  ),
                )
              : _TransactionForm(initialKind: txKindOf(a.type), existing: a),
          loading: () => Scaffold(
            appBar: AppBar(title: const Text('Edit transaction')),
            body: const PageBody(child: SkeletonRows(count: 3)),
          ),
          error: (_, _) => Scaffold(
            appBar: AppBar(title: const Text('Edit transaction')),
            body: Center(
              child: ErrorState(
                title: "Couldn't load this transaction",
                message: 'Your data is safe. Try again.',
                onRetry: () => ref.invalidate(allActivityProvider),
              ),
            ),
          ),
        );
  }
}

class _TransactionForm extends ConsumerStatefulWidget {
  const _TransactionForm({required this.initialKind, this.existing});

  final TxKind initialKind;
  final Activity? existing;

  @override
  ConsumerState<_TransactionForm> createState() => _TransactionFormState();
}

class _TransactionFormState extends ConsumerState<_TransactionForm> {
  late TxKind _kind = widget.initialKind;
  Money? _amount;
  String? _categoryId;

  /// Chosen account; until the user picks, the first spendable one.
  String? _accountId;
  String? _toAccountId;
  late CalendarDate _date = ref.read(todayProvider);
  final _note = TextEditingController();
  final _payee = TextEditingController();
  final _errors = <String, String>{};
  var _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final a = widget.existing;
    if (a == null) return;
    // Prefill from the stored postings (debit-positive ledger amounts).
    final accounts = [
      for (final e in a.entries)
        if (e.accountId != null) e,
    ];
    final category = a.entries.where((e) => e.categoryId != null).firstOrNull;
    _date = a.occurredOn;
    _note.text = a.memo ?? '';
    _payee.text = a.payee ?? '';
    if (_kind == TxKind.transfer) {
      final from = accounts.where((e) => e.amount.isNegative).firstOrNull;
      final to = accounts.where((e) => e.amount.isPositive).firstOrNull;
      _accountId = from?.accountId;
      _toAccountId = to?.accountId;
      _amount = to?.amount.abs;
    } else {
      _accountId = accounts.firstOrNull?.accountId;
      _categoryId = category?.categoryId;
      _amount = category?.amount.abs;
    }
  }

  @override
  void dispose() {
    _note.dispose();
    _payee.dispose();
    super.dispose();
  }

  CategoryKind get _categoryKind =>
      _kind == TxKind.income ? CategoryKind.income : CategoryKind.expense;

  /// [choices] plus the transaction's current category when it is not
  /// among them (a subcategory such as "Dining Out"), so editing shows
  /// it selected and never silently moves it to the parent.
  List<CategoryChoice> _withCurrent(List<CategoryChoice> choices) {
    final id = _categoryId;
    if (id == null || choices.any((c) => c.id == id)) return choices;
    final row = ref.watch(categoriesByIdProvider).value?[id];
    if (row == null || row.kind != _categoryKind) return choices;
    return [
      ...choices,
      CategoryChoice(
        id: row.id,
        name: row.name,
        kind: row.kind,
        icon: row.icon,
      ),
    ];
  }

  bool _validate(List<AccountSummary> accounts) {
    _errors.clear();
    if (_amount == null || !_amount!.isPositive) {
      _errors['amount'] = 'Enter an amount';
    }
    if (_kind == TxKind.transfer) {
      final from = accounts.where((a) => a.id == _accountId).firstOrNull;
      final to = accounts.where((a) => a.id == _toAccountId).firstOrNull;
      if (to == null) {
        _errors['to'] = 'Choose where the money goes';
      } else if (to.id == _accountId) {
        _errors['to'] = 'Choose a different account';
      } else if (from != null && to.balance.currency != from.balance.currency) {
        _errors['to'] = 'Transfers between currencies come in an update';
      }
    } else if (_categoryId == null) {
      _errors['category'] = 'Choose a category';
    }
    setState(() {});
    return _errors.isEmpty;
  }

  TransactionDraft _draft() {
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    final payee = _payee.text.trim().isEmpty ? null : _payee.text.trim();
    final lines = [CategoryLine(_categoryId ?? '', _amount!)];
    return switch (_kind) {
      TxKind.income => IncomeDraft(
        accountId: _accountId!,
        lines: lines,
        occurredOn: _date,
        payee: payee,
        memo: note,
      ),
      TxKind.transfer => TransferDraft(
        fromAccountId: _accountId!,
        toAccountId: _toAccountId!,
        amount: _amount!,
        occurredOn: _date,
        payee: payee,
        memo: note,
      ),
      _ => ExpenseDraft(
        accountId: _accountId!,
        lines: lines,
        occurredOn: _date,
        payee: payee,
        memo: note,
      ),
    };
  }

  Future<void> _save(List<AccountSummary> accounts) async {
    if (_saving || !_validate(accounts)) return;
    setState(() => _saving = true);
    final ledger = ref.read(ledgerServiceProvider);
    final profile = ref.read(profileIdProvider);
    try {
      final existing = widget.existing;
      if (existing != null) {
        await ledger.edit(profile, existing.id, _draft());
        if (!mounted) return;
        showToast(context, 'Changes saved', tone: ToastTone.success);
        unawaited(Navigator.of(context).maybePop());
        return;
      }
      final id = await ledger.record(profile, _draft());
      if (!mounted) return;
      // The toast belongs to the screen underneath, so show it before
      // this route (and its context) goes away.
      showToast(
        context,
        switch (_kind) {
          TxKind.income => 'Income saved',
          TxKind.transfer => 'Transfer saved',
          _ => 'Expense saved',
        },
        tone: ToastTone.success,
        actionLabel: 'Undo',
        onAction: () => unawaited(ledger.delete(profile, id)),
      );
      unawaited(Navigator.of(context).maybePop());
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showToast(
        context,
        _isEdit
            ? "Couldn't save the changes. Nothing was changed; try again."
            : "Couldn't save. Nothing was recorded; try again.",
        tone: ToastTone.problem,
      );
    }
  }

  Future<void> _pickDate() async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_date.year, _date.month, _date.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year + 1, 12, 31),
    );
    if (picked != null) {
      setState(
        () => _date = CalendarDate(picked.year, picked.month, picked.day),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final theme = Theme.of(context);
    final c = context.centsy;
    final loaded = ref.watch(accountListProvider).value;
    final accounts = [
      for (final a in loaded ?? const <AccountSummary>[])
        if (!a.isArchived) a,
    ];
    if (loaded != null && accounts.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('New transaction')),
        body: Center(
          child: EmptyState(
            icon: Symbols.account_balance_wallet_rounded,
            title: 'Add an account first',
            message: 'Transactions are recorded in an account.',
            action: FilledButton.icon(
              onPressed: () => context.push('/accounts/new'),
              icon: const Icon(Symbols.add_rounded),
              label: const Text('Add account'),
            ),
          ),
        ),
      );
    }
    _accountId ??= accounts
        .where((a) => a.kind.spendableByDefault)
        .followedBy(accounts)
        .firstOrNull
        ?.id;
    final account = accounts.where((a) => a.id == _accountId).firstOrNull;
    final currency = account?.balance.currency ?? Currencies.defaultBase;

    DropdownMenu<String> accountMenu(
      String label,
      String? value,
      ValueChanged<String?> onSelected, {
      String? error,
    }) => DropdownMenu<String>(
      expandedInsets: EdgeInsets.zero,
      label: Text(label),
      initialSelection: value,
      errorText: error,
      onSelected: onSelected,
      dropdownMenuEntries: [
        for (final a in accounts) DropdownMenuEntry(value: a.id, label: a.name),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit transaction' : 'New transaction'),
        leading: IconButton(
          icon: const Icon(Symbols.close_rounded),
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // The form scrolls under the floating save bar; its end
            // clears the bar.
            MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: MediaQuery.paddingOf(
                  context,
                ).copyWith(bottom: _saveBarClearance),
              ),
              child: PageBody(
                maxWidth: 560,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<TxKind>(
                      segments: const [
                        ButtonSegment(
                          value: TxKind.expense,
                          label: Text('Expense'),
                        ),
                        ButtonSegment(
                          value: TxKind.income,
                          label: Text('Income'),
                        ),
                        ButtonSegment(
                          value: TxKind.transfer,
                          label: Text('Transfer'),
                        ),
                      ],
                      selected: {_kind},
                      showSelectedIcon: false,
                      onSelectionChanged: (s) => setState(() {
                        _kind = s.first;
                        _categoryId = null;
                        _errors.clear();
                      }),
                    ),
                    const SizedBox(height: Space.lg),
                    AmountInput(
                      key: ValueKey(currency),
                      currency: currency,
                      label: 'Amount',
                      autofocus: !_isEdit,
                      initialValue: _amount,
                      onChanged: (m) => _amount = m,
                    ),
                    if (_errors['amount'] != null)
                      _ErrorText(_errors['amount']!),
                    const SizedBox(height: Space.md),
                    TextField(
                      controller: _payee,
                      decoration: const InputDecoration(
                        labelText: 'Payee or description (optional)',
                      ),
                      maxLength: 200,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    const SizedBox(height: Space.lg),
                    if (_kind == TxKind.transfer) ...[
                      accountMenu(
                        'From',
                        _accountId,
                        (v) => setState(() => _accountId = v ?? _accountId),
                      ),
                      const SizedBox(height: Space.md),
                      accountMenu(
                        'To',
                        _toAccountId,
                        (v) => setState(() => _toAccountId = v),
                        error: _errors['to'],
                      ),
                      const SizedBox(height: Space.sm),
                      Text(
                        'Transfers move money between your accounts. They are never counted as spending or income.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ] else ...[
                      Text('Category', style: theme.textTheme.labelMedium),
                      const SizedBox(height: Space.sm),
                      _CategoryPicker(
                        categories: categoriesByUse(
                          ref.watch(transactionListProvider).value ?? const [],
                          _withCurrent(
                            ref
                                    .watch(
                                      categoryChoicesProvider(_categoryKind),
                                    )
                                    .value ??
                                const [],
                          ),
                        ),
                        selectedId: _categoryId,
                        onSelected: (id) => setState(() {
                          _categoryId = id;
                          _errors.remove('category');
                        }),
                      ),
                      if (_errors['category'] != null)
                        _ErrorText(_errors['category']!),
                      const SizedBox(height: Space.lg),
                      accountMenu(
                        _kind == TxKind.income ? 'Into account' : 'Paid from',
                        _accountId,
                        (v) => setState(() => _accountId = v ?? _accountId),
                      ),
                    ],
                    const SizedBox(height: Space.lg),
                    Wrap(
                      spacing: Space.sm,
                      children: [
                        ActionChip(
                          avatar: Icon(
                            Symbols.event_rounded,
                            size: 18,
                            color: c.textSecondary,
                          ),
                          label: Text(dayLabel(_date, today)),
                          onPressed: _pickDate,
                        ),
                        ActionChip(
                          avatar: Icon(
                            Symbols.call_split_rounded,
                            size: 18,
                            color: c.textSecondary,
                          ),
                          label: const Text('Split'),
                          onPressed: () =>
                              showPrototypeNotice(context, 'Splitting'),
                        ),
                      ],
                    ),
                    const SizedBox(height: Space.md),
                    TextField(
                      controller: _note,
                      decoration: const InputDecoration(
                        labelText: 'Note (optional)',
                      ),
                      maxLength: 1000,
                      maxLines: 2,
                      minLines: 1,
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 560 + Space.lg * 2,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Space.lg,
                      0,
                      Space.lg,
                      Space.lg,
                    ),
                    child: GlassToolbar(
                      expand: true,
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: _saving ? null : () => _save(accounts),
                            child: const Text('Save'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Height the floating save bar takes at the bottom of the form.
const _saveBarClearance = Heights.button + Space.sm * 2 + Space.lg;

/// [categories] ordered by how often [transactions] used them (a child
/// category counts for its parent); ties keep their sort order.
List<CategoryChoice> categoriesByUse(
  List<TransactionListItem> transactions,
  List<CategoryChoice> categories,
) {
  final uses = <String, int>{};
  for (final t in transactions) {
    for (final cat in categories) {
      if (cat.name == t.category || cat.childNames.contains(t.category)) {
        uses[cat.id] = (uses[cat.id] ?? 0) + 1;
        break;
      }
    }
  }
  final ranked = categories.indexed.toList()
    ..sort((a, b) {
      final byUse = (uses[b.$2.id] ?? 0) - (uses[a.$2.id] ?? 0);
      return byUse != 0 ? byUse : a.$1 - b.$1;
    });
  return [for (final (_, cat) in ranked) cat];
}

/// Two rows of the most-used categories plus "All categories", which
/// opens the full list in a sheet. A category picked from the sheet
/// takes the last visible slot so the choice stays in view.
class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
  });

  final List<CategoryChoice> categories;
  final String? selectedId;
  final ValueChanged<String> onSelected;

  CategoryTile _tile(CategoryChoice cat, VoidCallback onTap) => CategoryTile(
    icon: categoryIcon(cat.icon),
    label: cat.name,
    selected: cat.id == selectedId,
    onTap: onTap,
  );

  Future<void> _showAll(BuildContext context) => showCentsySheet<void>(
    context: context,
    glass: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(Space.lg, 0, Space.lg, Space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'All categories',
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: Space.md),
            CategoryGrid(
              children: [
                for (final cat in categories)
                  _tile(cat, () {
                    Navigator.of(sheetContext).pop();
                    onSelected(cat.id);
                  }),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final slots = CategoryTile.columnsFor(box.maxWidth) * 2 - 1;
      final shown = categories.take(slots).toList();
      final picked = categories.where((c) => c.id == selectedId).firstOrNull;
      if (picked != null && !shown.contains(picked)) {
        shown[shown.length - 1] = picked;
      }
      return CategoryGrid(
        children: [
          for (final cat in shown) _tile(cat, () => onSelected(cat.id)),
          if (categories.length > shown.length)
            CategoryTile(
              icon: Symbols.apps_rounded,
              label: 'All categories',
              tint: context.centsy.textSecondary,
              onTap: () => _showAll(context),
            ),
        ],
      );
    },
  );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Space.xs, left: Space.md),
    child: Text(
      message,
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: context.centsy.error),
    ),
  );
}
