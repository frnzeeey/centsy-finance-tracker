import 'dart:async';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../attachments/data/attachment_file_picker.dart';
import '../../attachments/presentation/attachments_section.dart';
import '../../budgets/presentation/budget_alerts.dart';
import '../../exchange_rates/application/currency_exchange_service.dart';
import '../../exchange_rates/data/exchange_rate_repository.dart';
import '../../exchange_rates/presentation/rate_label.dart';
import '../../ledger/data/activity_query_repository.dart';
import '../../reconciliation/presentation/reconciled_change.dart';
import '../../shared/presentation/live_view_models.dart'
    show listItemOf, txKindOf;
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

/// The add screen as a transfer into [toAccountId] (paying a card), with
/// [amount] filled in when given.
String payIntoLocation(String toAccountId, {Money? amount}) => Uri(
  path: '/add',
  queryParameters: {
    'kind': 'transfer',
    'to': toAccountId,
    if (amount != null && amount.isPositive) ...{
      'amount': '${amount.minorUnits}',
      'currency': amount.currency.code,
    },
  },
).toString();

/// The amount a location of [payIntoLocation] carries; null when absent
/// or not valid.
Money? amountFromQuery(Map<String, String> query) {
  final minor = int.tryParse(query['amount'] ?? '');
  final code = query['currency'];
  if (minor == null || minor <= 0 || code == null) return null;
  try {
    return Money(minor, Currencies.byCode(code));
  } on Object {
    return null;
  }
}

/// New transaction, editing an existing one ([transactionId]), or a
/// refund of an expense ([refundOfId]).
class AddTransactionScreen extends ConsumerWidget {
  const AddTransactionScreen({
    this.initialKind = TxKind.expense,
    this.transactionId,
    this.refundOfId,
    this.initialToAccountId,
    this.initialAmount,
    super.key,
  });

  /// Preselected type (quick actions open it as income or transfer).
  final TxKind initialKind;

  /// A new transfer's preselected destination (Pay on a card) and amount.
  final String? initialToAccountId;
  final Money? initialAmount;

  /// The transaction to edit; null for a new one.
  final String? transactionId;

  /// The expense being refunded (a new refund).
  final String? refundOfId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = transactionId ?? refundOfId;
    if (id == null) {
      return _TransactionForm(
        initialKind: initialKind,
        initialToAccountId: initialToAccountId,
        initialAmount: initialAmount,
      );
    }
    final refund = refundOfId != null;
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
              : refund
              ? _TransactionForm(initialKind: TxKind.refund, refundOf: a)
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
                onRetry: () => ref.invalidate(activityByIdProvider(id)),
              ),
            ),
          ),
        );
  }
}

class _TransactionForm extends ConsumerStatefulWidget {
  const _TransactionForm({
    required this.initialKind,
    this.existing,
    this.refundOf,
    this.initialToAccountId,
    this.initialAmount,
  });

  final TxKind initialKind;
  final String? initialToAccountId;
  final Money? initialAmount;
  final Activity? existing;

  /// For a new refund: the expense it refunds.
  final Activity? refundOf;

  @override
  ConsumerState<_TransactionForm> createState() => _TransactionFormState();
}

/// One line of a split: a category and its share of the total.
final class _SplitLine {
  _SplitLine({this.categoryId, this.amount});
  String? categoryId;
  Money? amount;
  final key = UniqueKey();
}

class _TransactionFormState extends ConsumerState<_TransactionForm> {
  late TxKind _kind = widget.initialKind;
  Money? _amount;
  String? _categoryId;

  /// Split lines; null when the transaction has a single category.
  List<_SplitLine>? _lines;

  /// Chosen account; until the user picks, the first spendable one.
  String? _accountId;
  String? _toAccountId;

  /// A currency exchange's amount in the destination's currency (M4.4b).
  Money? _received;

  /// Whether a currency exchange keeps its rate for converting totals.
  var _keepRate = true;
  late CalendarDate _date = ref.read(todayProvider);
  final _note = TextEditingController();
  final _payee = TextEditingController();
  final _errors = <String, String>{};
  var _saving = false;

  /// Files picked for a new transaction, attached once it is saved
  /// (M4.6b). An edited transaction's files are saved at once instead.
  final _files = <PickedAttachment>[];

  bool get _isEdit => widget.existing != null;
  bool get _isRefund => _kind == TxKind.refund;

  /// The expense a refund refunds: given for a new refund, looked up for
  /// an edited one.
  Activity? get _refundOf {
    final given = widget.refundOf;
    if (given != null) return given;
    final id = widget.existing?.refundOfId;
    return id == null ? null : ref.watch(activityByIdProvider(id)).value;
  }

  /// Total of an expense or refund (its category lines).
  static Money? _categoryTotal(Activity a) {
    final lines = [
      for (final e in a.entries)
        if (e.categoryId != null) e.amount.abs,
    ];
    return lines.isEmpty ? null : Money.sum(lines, lines.first.currency);
  }

  @override
  void initState() {
    super.initState();
    // Prefill from the stored postings (debit-positive ledger amounts): the
    // transaction being edited, or the expense being refunded.
    final a = widget.existing ?? widget.refundOf;
    if (a == null) {
      _toAccountId = widget.initialToAccountId;
      _amount = widget.initialAmount;
      return;
    }
    final accounts = [
      for (final e in a.entries)
        if (e.accountId != null) e,
    ];
    final categories = [
      for (final e in a.entries)
        if (e.categoryId != null) e,
    ];
    if (widget.existing != null) {
      _date = a.occurredOn;
      _note.text = a.memo ?? '';
    }
    _payee.text = a.payee ?? '';
    if (_kind == TxKind.transfer) {
      final from = accounts.where((e) => e.amount.isNegative).firstOrNull;
      final to = accounts.where((e) => e.amount.isPositive).firstOrNull;
      _accountId = from?.accountId;
      _toAccountId = to?.accountId;
      _amount = to?.amount.abs;
      return;
    }
    _accountId = accounts.firstOrNull?.accountId;
    _amount = _categoryTotal(a);
    if (categories.length > 1) {
      _lines = [
        for (final e in categories)
          _SplitLine(categoryId: e.categoryId, amount: e.amount.abs),
      ];
    } else {
      _categoryId = categories.firstOrNull?.categoryId;
    }
  }

  void _startSplit() => setState(() {
    _lines = [_SplitLine(categoryId: _categoryId), _SplitLine()];
    _errors.remove('category');
  });

  void _endSplit() => setState(() {
    _categoryId = _lines?.firstOrNull?.categoryId ?? _categoryId;
    _lines = null;
    _errors.remove('category');
  });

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
    // Every category in use: the single one, or each split line's.
    final ids = {
      ?_categoryId,
      for (final l in _lines ?? const <_SplitLine>[]) ?l.categoryId,
    };
    final byId = ref.watch(categoriesByIdProvider).value ?? const {};
    return [
      ...choices,
      for (final id in ids)
        if (!choices.any((c) => c.id == id))
          if (byId[id] case final row? when row.kind == _categoryKind)
            CategoryChoice(
              id: row.id,
              name: row.name,
              kind: row.kind,
              icon: row.icon,
            ),
    ];
  }

  /// One row per line (category, amount, remove), then what is left to
  /// assign. The lines must add up to the total before saving.
  Widget _splitEditor(
    BuildContext context,
    List<_SplitLine> lines,
    Currency currency,
  ) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final choices = _withCurrent(
      ref.watch(categoryChoicesProvider(_categoryKind)).value ?? const [],
    );
    final assigned = Money.sum(
      lines.map((l) => l.amount).whereType<Money>(),
      currency,
    );
    final left = (_amount ?? Money.zero(currency)) - assigned;
    final format = MoneyFormatter();
    final (status, color) = left.isZero
        ? ('All assigned', c.success)
        : left.isNegative
        ? ('Over by ${format.format(-left)}', c.error)
        : ('Left to assign ${format.format(left)}', c.textSecondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, line) in lines.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.sm),
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: _LineCategoryButton(
                    index: i,
                    choice: choices
                        .where((x) => x.id == line.categoryId)
                        .firstOrNull,
                    onTap: () async {
                      final id = await showCategorySheet(
                        context,
                        choices,
                        line.categoryId,
                      );
                      if (id != null) setState(() => line.categoryId = id);
                    },
                  ),
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  flex: 4,
                  child: AmountInput(
                    key: line.key,
                    compact: true,
                    currency: currency,
                    label: 'Amount',
                    initialValue: line.amount,
                    onChanged: (m) => setState(() => line.amount = m),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove line ${i + 1}',
                  icon: const Icon(Symbols.close_rounded),
                  onPressed: lines.length > 2
                      ? () => setState(() => lines.remove(line))
                      : null,
                ),
              ],
            ),
          ),
        Row(
          children: [
            TextButton.icon(
              onPressed: () => setState(() => lines.add(_SplitLine())),
              icon: const Icon(Symbols.add_rounded),
              label: const Text('Add a line'),
            ),
            const Spacer(),
            Flexible(
              child: Text(
                status,
                style: t.labelLarge?.copyWith(color: color),
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            onPressed: _endSplit,
            child: const Text('Use one category'),
          ),
        ),
      ],
    );
  }

  /// The destination's currency when this transfer is a currency exchange
  /// (its two accounts hold different currencies); null otherwise.
  Currency? _exchangeInto(List<AccountSummary> accounts) {
    if (_kind != TxKind.transfer) return null;
    final from = accounts.where((a) => a.id == _accountId).firstOrNull;
    final to = accounts.where((a) => a.id == _toAccountId).firstOrNull;
    if (from == null || to == null) return null;
    final into = to.balance.currency;
    return into == from.balance.currency ? null : into;
  }

  /// What arrived in the other currency, the rate that makes, and whether
  /// to keep it for converting totals.
  List<Widget> _exchangeFields(
    BuildContext context,
    Currency from,
    Currency into,
    CalendarDate today,
  ) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final received = _received?.currency == into ? _received : null;
    final rate = _amount == null || received == null
        ? null
        : ExchangeRate.implied(_amount!, received);
    final future = _date.isAfter(today);
    return [
      const SizedBox(height: Space.md),
      AmountInput(
        key: ValueKey(('received', into)),
        currency: into,
        label: 'Amount received',
        // The other side of the transfer reads like the first (v2 audit B6).
        plain: true,
        initialValue: received,
        onChanged: (m) => setState(() {
          _received = m;
          _errors.remove('received');
        }),
      ),
      if (_errors['received'] != null) _ErrorText(_errors['received']!),
      const SizedBox(height: Space.xs),
      Text(
        rate == null
            ? 'A currency exchange: what left one account and what arrived '
                  'in the other. Never counted as spending or income.'
            : 'Rate ${rateLabel(rate)}. Never counted as spending or income.',
        style: t.bodySmall?.copyWith(color: c.textSecondary),
      ),
      const SizedBox(height: Space.sm),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: _keepRate && !future,
        onChanged: future ? null : (on) => setState(() => _keepRate = on),
        title: const Text('Keep this rate'),
        subtitle: Text(
          future
              ? 'Rates are kept from today or earlier: this exchange is '
                    'dated later.'
              : 'Totals convert between ${from.code} and ${into.code} at '
                    'it from ${longDate(_date)} on, until a newer rate.',
        ),
      ),
    ];
  }

  bool _validate(List<AccountSummary> accounts) {
    _errors.clear();
    if (_amount == null || !_amount!.isPositive) {
      _errors['amount'] = 'Enter an amount';
    }
    if (_kind == TxKind.transfer) {
      final to = accounts.where((a) => a.id == _toAccountId).firstOrNull;
      if (to == null) {
        _errors['to'] = 'Choose where the money goes';
      } else if (to.id == _accountId) {
        _errors['to'] = 'Choose a different account';
      } else if (_exchangeInto(accounts) case final into?) {
        if (_isEdit) {
          // A different kind of transaction: recorded anew, not edited.
          _errors['to'] =
              "A transfer can't become a currency exchange. Delete it and "
              'record the exchange instead';
        } else if (_received == null ||
            !_received!.isPositive ||
            _received!.currency != into) {
          _errors['received'] = 'Enter the amount received';
        }
      }
    } else if (_lines case final lines?) {
      final complete = lines.every(
        (l) => l.categoryId != null && (l.amount?.isPositive ?? false),
      );
      if (!complete) {
        _errors['category'] = 'Each line needs a category and an amount';
      } else if (_amount != null) {
        final assigned = Money.sum(
          lines.map((l) => l.amount!),
          _amount!.currency,
        );
        if (assigned != _amount) {
          _errors['category'] =
              'The lines add up to ${MoneyFormatter().format(assigned)}; '
              'the total is ${MoneyFormatter().format(_amount!)}';
        }
      }
    } else if (_categoryId == null) {
      _errors['category'] = 'Choose a category';
    }
    if (_isRefund && _errors['amount'] == null) {
      final original = _refundOf == null ? null : _categoryTotal(_refundOf!);
      if (original != null && _amount!.compareTo(original) > 0) {
        _errors['amount'] =
            "A refund can't be more than the original "
            '${MoneyFormatter().format(original)}';
      }
    }
    setState(() {});
    return _errors.isEmpty;
  }

  TransactionDraft _draft() {
    final note = _note.text.trim().isEmpty ? null : _note.text.trim();
    final payee = _payee.text.trim().isEmpty ? null : _payee.text.trim();
    final lines = switch (_lines) {
      final split? => [
        for (final l in split) CategoryLine(l.categoryId!, l.amount!),
      ],
      null => [CategoryLine(_categoryId ?? '', _amount!)],
    };
    return switch (_kind) {
      TxKind.refund => RefundDraft(
        accountId: _accountId!,
        lines: lines,
        refundOfId: widget.refundOf?.id ?? widget.existing?.refundOfId,
        occurredOn: _date,
        payee: payee,
        memo: note,
      ),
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
    // Budget limits this save crosses are mentioned in its toast (M3.4c).
    final watchBudget = _kind == TxKind.expense || _kind == TxKind.refund;
    final budgetBefore = watchBudget ? await _budgetMonth(profile) : null;
    try {
      final existing = widget.existing;
      if (existing != null) {
        if (!await _edit(profile, existing.id)) {
          if (mounted) setState(() => _saving = false);
          return;
        }
        final alert = watchBudget
            ? await _budgetAlert(profile, budgetBefore)
            : null;
        if (!mounted) return;
        showToast(
          context,
          alert == null ? 'Changes saved' : 'Changes saved. ${alert.$1}',
          tone: alert?.$2 ?? ToastTone.success,
        );
        unawaited(Navigator.of(context).maybePop());
        return;
      }
      if (_exchangeInto(accounts) != null) {
        await _recordExchange(profile);
        return;
      }
      final id = await ledger.record(profile, _draft());
      final failed = await _attachFiles(profile, id);
      final alert = watchBudget
          ? await _budgetAlert(profile, budgetBefore)
          : null;
      if (!mounted) return;
      // The toast belongs to the screen underneath, so show it before
      // this route (and its context) goes away.
      final saved = switch (_kind) {
        TxKind.income => 'Income saved',
        TxKind.transfer => 'Transfer saved',
        TxKind.refund => 'Refund saved',
        _ => 'Expense saved',
      };
      showToast(
        context,
        _withFiles(alert == null ? saved : '$saved. ${alert.$1}', failed),
        tone: failed > 0 ? ToastTone.problem : alert?.$2 ?? ToastTone.success,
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

  /// Adds a photo or PDF to [_files] (checked as it is picked).
  Future<void> _pickFile() async {
    final picked = await pickAttachment(context, ref);
    if (picked == null || !mounted) return;
    setState(() => _files.add(picked));
  }

  /// Attaches [_files] to the just-saved transaction [id]. Returns how many
  /// could not be: the transaction stays saved either way, and the toast
  /// says so.
  Future<int> _attachFiles(String profile, String id) async {
    var failed = 0;
    final repo = ref.read(attachmentRepositoryProvider);
    for (final f in _files) {
      try {
        await repo.add(profile, id, fileName: f.name, bytes: f.bytes);
      } on Exception {
        failed++;
      }
    }
    return failed;
  }

  /// [message], plus a note when [failed] files were not attached.
  static String _withFiles(String message, int failed) {
    if (failed == 0) return message;
    final note = failed == 1
        ? "1 file couldn't be attached"
        : "$failed files couldn't be attached";
    return message.endsWith('.') ? '$message $note.' : '$message. $note.';
  }

  /// A new currency exchange: what left [_accountId] and what arrived in
  /// [_toAccountId], with its rate kept when [_keepRate] (M4.4b, ADR-040).
  /// Undo removes both.
  Future<void> _recordExchange(String profile) async {
    final note = _note.text.trim();
    final draft = FxTransferDraft(
      fromAccountId: _accountId!,
      fromAmount: _amount!,
      toAccountId: _toAccountId!,
      toAmount: _received!,
      occurredOn: _date,
      memo: note.isEmpty ? null : note,
    );
    final ledger = ref.read(ledgerServiceProvider);
    final rates = ref.read(exchangeRateRepositoryProvider);
    final result = await ref
        .read(currencyExchangeServiceProvider)
        .record(
          profile,
          draft,
          rememberRate: _keepRate,
          today: ref.read(todayProvider),
        );
    final failed = await _attachFiles(profile, result.transactionId);
    if (!mounted) return;
    final rate = CurrencyExchangeService.rateOf(draft);
    showToast(
      context,
      _withFiles(
        result.rateId != null && rate != null
            ? 'Exchange saved. Rate kept: ${rateLabel(rate)}'
            : 'Exchange saved',
        failed,
      ),
      tone: failed > 0 ? ToastTone.problem : ToastTone.success,
      actionLabel: 'Undo',
      onAction: () => unawaited(() async {
        await ledger.delete(profile, result.transactionId);
        final rateId = result.rateId;
        if (rateId == null) return;
        try {
          await rates.delete(profile, rateId);
        } on ExchangeRateException {
          // Already replaced or deleted: nothing left to undo.
        }
      }()),
    );
    unawaited(Navigator.of(context).maybePop());
  }

  /// Saves the edit of transaction [id]. A reconciled one is saved only
  /// after the user confirms, reopening its reconciliation (M4.3b). False
  /// when they decline.
  Future<bool> _edit(String profile, String id) async {
    try {
      await ref.read(ledgerServiceProvider).edit(profile, id, _draft());
      return true;
    } on LedgerValidationException catch (e) {
      if (e.violation != LedgerViolation.reconciledLocked || !mounted) {
        rethrow;
      }
      if (!await confirmReconciledChange(context, deleting: false)) {
        return false;
      }
      await ref
          .read(reconciliationServiceProvider)
          .editReconciled(profile, id, _draft());
      return true;
    }
  }

  /// The budget for the month of the transaction's date; null without one,
  /// or if it cannot be read (alerts must never block a save).
  Future<BudgetProgress?> _budgetMonth(String profile) async {
    try {
      return await ref
          .read(budgetProgressServiceProvider)
          .monthOf(profile, _date);
    } catch (_) {
      return null;
    }
  }

  /// What the save did to the budget: the sentence and the toast tone
  /// (problem when a limit is now over), or null if no limit was crossed.
  Future<(String, ToastTone)?> _budgetAlert(
    String profile,
    BudgetProgress? before,
  ) async {
    final names = ref.read(categoriesByIdProvider).value ?? const {};
    final crossed = worsenedBudgetLines(before, await _budgetMonth(profile));
    final text = budgetAlertText(
      crossed,
      (id) => names[id]?.name ?? 'A category',
    );
    if (text == null) return null;
    return (text, anyOver(crossed) ? ToastTone.problem : ToastTone.success);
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
    final exchangeInto = _exchangeInto(accounts);

    DropdownMenu<String> accountMenu(
      String label,
      String? value,
      ValueChanged<String?> onSelected, {
      String? error,
    }) => DropdownMenu<String>(
      // Rebuilt once accounts load: DropdownMenu reads initialSelection
      // against its entries only when created or when the selection
      // changes, so a menu built while loading would stay blank.
      key: ValueKey((label, loaded != null)),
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
                    if (_isRefund)
                      _RefundHeader(original: _refundOf)
                    else
                      CentsySegmented<TxKind>(
                        segments: const [
                          CentsySegment(
                            value: TxKind.expense,
                            label: Text('Expense'),
                          ),
                          CentsySegment(
                            value: TxKind.income,
                            label: Text('Income'),
                          ),
                          CentsySegment(
                            value: TxKind.transfer,
                            label: Text('Transfer'),
                          ),
                        ],
                        selected: {_kind},
                        onSelectionChanged: (s) => setState(() {
                          _kind = s.first;
                          _categoryId = null;
                          _lines = null;
                          _errors.clear();
                        }),
                      ),
                    const SizedBox(height: Space.xl),
                    // The figure is the screen's centrepiece (redesign v2):
                    // hero size, no box; money coming in is green.
                    AmountInput(
                      key: ValueKey(currency),
                      plain: true,
                      color: _kind == TxKind.income || _isRefund
                          ? c.success
                          : null,
                      currency: currency,
                      label: exchangeInto == null ? 'Amount' : 'Amount sent',
                      autofocus: !_isEdit,
                      initialValue: _amount,
                      // A split shows what is left to assign, an exchange
                      // its rate: keep them current.
                      onChanged: (m) => _lines == null && exchangeInto == null
                          ? _amount = m
                          : setState(() => _amount = m),
                    ),
                    if (_errors['amount'] != null)
                      _ErrorText(_errors['amount']!),
                    const SizedBox(height: Space.xl),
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
                      if (exchangeInto != null && !_isEdit)
                        ..._exchangeFields(
                          context,
                          currency,
                          exchangeInto,
                          today,
                        )
                      else ...[
                        const SizedBox(height: Space.sm),
                        Text(
                          'Transfers move money between your accounts. They are never counted as spending or income.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ] else ...[
                      // What it was for comes before who it was with
                      // (redesign v2): the category is required and drives
                      // budgets; the payee is optional.
                      SectionHeader(
                        title: _lines == null ? 'Category' : 'Split between',
                      ),
                      if (_lines case final lines?)
                        _splitEditor(context, lines, currency)
                      else
                        CategoryPicker(
                          categories: categoriesByUse(
                            ref.watch(categoryUseProvider).value ?? const {},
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
                        switch (_kind) {
                          TxKind.income => 'Into account',
                          TxKind.refund => 'Refunded to',
                          _ => 'Paid from',
                        },
                        _accountId,
                        (v) => setState(() => _accountId = v ?? _accountId),
                      ),
                    ],
                    const SizedBox(height: Space.lg),
                    // An exchange has no payee (FxTransferDraft): its note
                    // says what it was.
                    if (exchangeInto == null) ...[
                      TextField(
                        controller: _payee,
                        decoration: const InputDecoration(
                          labelText: 'Payee or description (optional)',
                        ),
                        maxLength: payeeMaxLength,
                        buildCounter: nearLimitCounter,
                        textCapitalization: TextCapitalization.sentences,
                      ),
                      const SizedBox(height: Space.lg),
                    ],
                    // Date and split as rows that say what they are, not
                    // small chips (redesign v2).
                    ListGroup(
                      dividerIndent: _rowIndent,
                      children: [
                        _OptionRow(
                          icon: Symbols.event_rounded,
                          title: 'Date',
                          value: dayLabel(_date, today),
                          onTap: _pickDate,
                        ),
                        if (_kind != TxKind.transfer && _lines == null)
                          _OptionRow(
                            icon: Symbols.call_split_rounded,
                            title: 'Split',
                            subtitle: 'Share this amount between categories',
                            onTap: _startSplit,
                          ),
                      ],
                    ),
                    const SizedBox(height: Space.lg),
                    TextField(
                      controller: _note,
                      decoration: const InputDecoration(
                        labelText: 'Note (optional)',
                      ),
                      maxLength: noteMaxLength,
                      buildCounter: nearLimitCounter,
                      maxLines: 2,
                      minLines: 1,
                    ),
                    const SizedBox(height: Space.sm),
                    if (widget.existing case final existing?)
                      AttachmentsSection(transactionId: existing.id)
                    else
                      PendingAttachments(
                        files: _files,
                        busy: _saving,
                        onAttach: _pickFile,
                        onRemove: (i) => setState(() => _files.removeAt(i)),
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

/// The longest payee and note a transaction keeps (characters).
const payeeMaxLength = 200;
const noteMaxLength = 1000;

/// Where the dividers between [_OptionRow]s start: under the row's text,
/// past the group's and the row's padding and the 24 px icon.
const _rowIndent = Space.sm + Space.sm + 24 + Space.md;

/// A form option as a full-width row (date, split): icon, what it is,
/// its current value at the end, and a chevron. One spoken button.
class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.value,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: Space.sm),
      horizontalTitleGap: Space.md,
      minVerticalPadding: Space.sm,
      shape: RoundedRectangleBorder(borderRadius: Radii.mdAll),
      leading: Icon(icon, color: c.textSecondary),
      title: Text(title),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: t.bodySmall?.copyWith(color: c.textSecondary),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.xs,
        children: [
          if (value != null)
            ConstrainedBox(
              // The value never pushes the title off a narrow row.
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.4,
              ),
              child: Text(
                value!,
                style: t.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                textAlign: TextAlign.end,
              ),
            ),
          Icon(Symbols.chevron_right_rounded, color: c.textSecondary),
        ],
      ),
      onTap: onTap,
    );
  }
}

/// [categories] ordered by how often they are used ([postingsByCategory]:
/// live postings per category id; a child category counts for its parent);
/// ties keep their sort order.
List<CategoryChoice> categoriesByUse(
  Map<String, int> postingsByCategory,
  List<CategoryChoice> categories,
) {
  int uses(CategoryChoice c) =>
      (postingsByCategory[c.id] ?? 0) +
      c.childIds.fold(0, (sum, id) => sum + (postingsByCategory[id] ?? 0));
  final ranked = categories.indexed.toList()
    ..sort((a, b) {
      final byUse = uses(b.$2) - uses(a.$2);
      return byUse != 0 ? byUse : a.$1 - b.$1;
    });
  return [for (final (_, cat) in ranked) cat];
}

/// Two rows of the most-used categories plus "All categories", which
/// opens the full list in a sheet. A category picked from the sheet
/// takes the last visible slot so the choice stays in view.
class CategoryPicker extends StatelessWidget {
  const CategoryPicker({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
    super.key,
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

  static const _allLabel = 'All categories';

  Future<void> _showAll(BuildContext context) async {
    final id = await showCategorySheet(context, categories, selectedId);
    if (id != null) onSelected(id);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final picked = categories.where((c) => c.id == selectedId).firstOrNull;
      // Two rows of quick picks (the last slot is "All categories"). Start
      // from the most columns the width allows and drop one while a word
      // among the picks would not fit at full size (audit B7): users whose
      // picks are short keep 7 on a 390 px phone; "Transportation" among
      // them means 3 columns and 5 picks, every label at 13 px. The grid is given
      // this count: re-measuring the smaller set could add a column back.
      List<CategoryChoice> picksFor(int cols) {
        final shown = categories.take(cols * 2 - 1).toList();
        if (picked != null && !shown.contains(picked)) {
          shown[shown.length - 1] = picked;
        }
        return shown;
      }

      var cols = CategoryTile.columnsFor(box.maxWidth);
      var shown = picksFor(cols);
      while (cols > 3 &&
          CategoryTile.columnsFor(
                box.maxWidth,
                widestWord: CategoryTile.widestWordOf(context, [
                  for (final c in shown) c.name,
                  if (categories.length > shown.length) _allLabel,
                ]),
              ) <
              cols) {
        cols--;
        shown = picksFor(cols);
      }
      return CategoryGrid(
        columns: cols,
        children: [
          for (final cat in shown) _tile(cat, () => onSelected(cat.id)),
          if (categories.length > shown.length)
            CategoryTile(
              icon: Symbols.apps_rounded,
              label: _allLabel,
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

/// Every category of [categories] in a glass sheet; returns the chosen id
/// (null when dismissed).
Future<String?> showCategorySheet(
  BuildContext context,
  List<CategoryChoice> categories,
  String? selectedId,
) => showCentsySheet<String>(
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
                CategoryTile(
                  icon: categoryIcon(cat.icon),
                  label: cat.name,
                  selected: cat.id == selectedId,
                  onTap: () => Navigator.of(sheetContext).pop(cat.id),
                ),
            ],
          ),
        ],
      ),
    ),
  ),
);

/// Which expense a refund gives money back for.
class _RefundHeader extends StatelessWidget {
  const _RefundHeader({required this.original});

  final Activity? original;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final item = original == null ? null : listItemOf(original!);
    return Container(
      padding: const EdgeInsets.all(Space.md),
      decoration: BoxDecoration(
        color: tintContainer(c, c.success),
        borderRadius: Radii.mdAll,
      ),
      child: Row(
        children: [
          CategoryIcon(Symbols.undo_rounded, tint: c.success),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Refund', style: t.titleSmall),
                Text(
                  item == null
                      ? 'Money back for an expense'
                      : 'Money back for ${item.title} · '
                            '${shortDate(item.date)} · '
                            '${MoneyFormatter().format(item.amount)}',
                  style: t.bodySmall?.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The category of one split line: its icon and name, tap to change.
class _LineCategoryButton extends StatelessWidget {
  const _LineCategoryButton({
    required this.index,
    required this.choice,
    required this.onTap,
  });

  final int index;
  final CategoryChoice? choice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final name = choice?.name;
    return Semantics(
      button: true,
      label: 'Category for line ${index + 1}: ${name ?? 'not chosen'}',
      excludeSemantics: true,
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.smAll,
          side: BorderSide(color: c.borderStrong),
        ),
        child: InkWell(
          customBorder: RoundedRectangleBorder(borderRadius: Radii.smAll),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Heights.input),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.sm),
              child: Row(
                children: [
                  CategoryIcon(
                    categoryIcon(choice?.icon),
                    tint: name == null ? c.textSecondary : null,
                    size: 32,
                  ),
                  const SizedBox(width: Space.sm),
                  Expanded(
                    child: Text(
                      name ?? 'Category',
                      style: t.bodyMedium?.copyWith(
                        color: name == null ? c.textSecondary : c.textPrimary,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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
