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
        child: Column(
          children: [
            Expanded(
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
                      Wrap(
                        spacing: Space.sm,
                        runSpacing: Space.sm,
                        children: [
                          for (final cat in _categories)
                            ChoiceChip(
                              avatar: Icon(categoryIcon(cat.icon), size: 18),
                              label: Text(cat.name),
                              selected: _categoryKey == cat.key,
                              showCheckmark: false,
                              onSelected: (_) => setState(() {
                                _categoryKey = cat.key;
                                _errors.remove('category');
                              }),
                            ),
                        ],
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
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.lg,
                Space.sm,
                Space.lg,
                Space.lg,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _save,
                    child: const Text('Save'),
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
