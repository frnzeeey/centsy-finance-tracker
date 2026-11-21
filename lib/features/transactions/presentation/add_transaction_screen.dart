import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/design_system.dart';
import '../../categories/domain/default_categories.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/view_models.dart';
import '../../shared/presentation/widgets.dart';

/// Add transaction (DESIGN_SYSTEM §4: amount first, then category, Save;
/// optional fields stay out of the way). Prototype: validates but does not
/// save; M3.2 connects it to `LedgerService`.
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

class AddTransactionScreen extends ConsumerStatefulWidget {
  const AddTransactionScreen({this.initialKind = TxKind.expense, super.key});

  /// Preselected type (quick actions open it as income or transfer).
  final TxKind initialKind;

  @override
  ConsumerState<AddTransactionScreen> createState() =>
      _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  late TxKind _kind = widget.initialKind;
  Money? _amount;
  String? _categoryKey;
  late String _accountId = ref.read(accountsProvider).first.id;
  String? _toAccountId;
  late CalendarDate _date = ref.read(dashboardProvider).today;
  final _note = TextEditingController();
  final _errors = <String, String>{};

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  List<DefaultCategory> get _categories => DefaultCategories.of(
    _kind == TxKind.income ? CategoryKind.income : CategoryKind.expense,
  );

  bool _validate() {
    _errors.clear();
    if (_amount == null || !_amount!.isPositive) {
      _errors['amount'] = 'Enter an amount';
    }
    if (_kind == TxKind.transfer) {
      if (_toAccountId == null) {
        _errors['to'] = 'Choose where the money goes';
      } else if (_toAccountId == _accountId) {
        _errors['to'] = 'Choose a different account';
      }
    } else if (_categoryKey == null) {
      _errors['category'] = 'Choose a category';
    }
    setState(() {});
    return _errors.isEmpty;
  }

  void _save() {
    if (!_validate()) return;
    // The toast belongs to the screen underneath, so show it before
    // this route (and its context) goes away.
    showToast(
      context,
      'Prototype: transaction checked but not saved yet.',
      tone: ToastTone.success,
    );
    Navigator.of(context).maybePop();
  }

  Future<void> _pickDate() async {
    final today = ref.read(dashboardProvider).today;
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
    final accounts = ref.watch(accountsProvider);
    final today = ref.watch(dashboardProvider).today;
    final theme = Theme.of(context);
    final c = context.centsy;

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
        title: const Text('New transaction'),
        leading: IconButton(
          icon: const Icon(Symbols.close_rounded),
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: const [SampleDataTag()],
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
                        _categoryKey = null;
                        _errors.clear();
                      }),
                    ),
                    const SizedBox(height: Space.lg),
                    AmountInput(
                      currency: Currencies.php,
                      label: 'Amount',
                      autofocus: true,
                      onChanged: (m) => _amount = m,
                    ),
                    if (_errors['amount'] != null)
                      _ErrorText(_errors['amount']!),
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
                          ref.watch(transactionsProvider),
                          _categories,
                        ),
                        selectedKey: _categoryKey,
                        onSelected: (key) => setState(() {
                          _categoryKey = key;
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
                            onPressed: _save,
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
/// category counts for its parent); ties keep the starter order.
List<DefaultCategory> categoriesByUse(
  List<TransactionListItem> transactions,
  List<DefaultCategory> categories,
) {
  final uses = <String, int>{};
  for (final t in transactions) {
    for (final cat in categories) {
      if (cat.name == t.category ||
          cat.children.any((child) => child.name == t.category)) {
        uses[cat.key] = (uses[cat.key] ?? 0) + 1;
        break;
      }
    }
  }
  final ranked = categories.indexed.toList()
    ..sort((a, b) {
      final byUse = (uses[b.$2.key] ?? 0) - (uses[a.$2.key] ?? 0);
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
    required this.selectedKey,
    required this.onSelected,
  });

  final List<DefaultCategory> categories;
  final String? selectedKey;
  final ValueChanged<String> onSelected;

  CategoryTile _tile(DefaultCategory cat, VoidCallback onTap) => CategoryTile(
    icon: categoryIcon(cat.icon),
    label: cat.name,
    selected: cat.key == selectedKey,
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
                    onSelected(cat.key);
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
      final picked = categories.where((c) => c.key == selectedKey).firstOrNull;
      if (picked != null && !shown.contains(picked)) {
        shown[shown.length - 1] = picked;
      }
      return CategoryGrid(
        children: [
          for (final cat in shown) _tile(cat, () => onSelected(cat.key)),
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
