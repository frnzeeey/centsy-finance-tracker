import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../goals/presentation/goal_sheets.dart' show runUndo;
import '../../ledger/data/activity_query_repository.dart';
import '../../reconciliation/presentation/reconciled_change.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/widgets.dart';
import '../data/debt_repository.dart';
import 'debt_view_model.dart';

/// Accounts money for [item] can come from or go to: live, not archived,
/// in the debt's currency, not the debt's own account. Spendable ones
/// first (cash, bank, e-wallet).
List<AccountState> debtMoneyAccounts(
  List<AccountState> accounts,
  Currency currency, {
  String? exceptAccountId,
}) {
  final usable = [
    for (final a in accounts)
      if (!a.row.isArchived &&
          a.currency == currency &&
          a.id != exceptAccountId)
        a,
  ];
  return [
    ...usable.where((a) => a.row.isSpendable),
    ...usable.where((a) => !a.row.isSpendable),
  ];
}

/// Interest categories as picker entries: top-level categories and their
/// children ("Parent › Child").
List<(String, String)> categoryEntries(List<CategoryChoice> choices) => [
  for (final c in choices) ...[
    (c.id, c.name),
    for (final (i, id) in c.childIds.indexed)
      (id, '${c.name} › ${c.childNames[i]}'),
  ],
];

/// The category interest goes to by default: the first whose name says
/// "interest" (the starter "Interest & Finance Charges" or "Interest &
/// Rewards"), else the first one.
String? defaultInterestCategory(List<(String, String)> entries) => entries
    .where((e) => e.$2.toLowerCase().contains('interest'))
    .followedBy(entries)
    .firstOrNull
    ?.$1;

/// Picks a date for a debt form: up to today's year + 50, from 2000.
Future<CalendarDate?> pickDebtDate(
  BuildContext context,
  CalendarDate initial, {
  required String help,
  CalendarDate? first,
}) async {
  final picked = await showDatePicker(
    context: context,
    initialDate: DateTime(initial.year, initial.month, initial.day),
    firstDate: first == null
        ? DateTime(2000)
        : DateTime(first.year, first.month, first.day),
    lastDate: DateTime(initial.year + 50, 12, 31),
    helpText: help,
  );
  return picked == null
      ? null
      : CalendarDate(picked.year, picked.month, picked.day);
}

/// Records a repayment of [item], or edits [existing]: principal, the
/// account, interest on top (an expense or income) and the date. Warns
/// when it pays back more than is owed. Offers undo.
Future<void> showDebtPaymentSheet(
  BuildContext context, {
  required DebtItem item,
  DebtPayment? existing,
}) => showCentsySheet<void>(
  context: context,
  glass: true,
  isScrollControlled: true,
  builder: (_) => _PaymentSheet(
    item: item,
    existing: existing,
    messenger: ScaffoldMessenger.of(context),
  ),
);

/// Opens repayment [transactionId] of [item] for editing.
Future<void> editDebtPayment(
  BuildContext context,
  WidgetRef ref, {
  required DebtItem item,
  required String transactionId,
}) async {
  final payment = await ref
      .read(debtRepositoryProvider)
      .findPayment(ref.read(profileIdProvider), item.accountId, transactionId);
  if (!context.mounted) return;
  if (payment == null) {
    showToast(
      context,
      debtViolationText(DebtViolation.notFound),
      tone: ToastTone.problem,
    );
    return;
  }
  await showDebtPaymentSheet(context, item: item, existing: payment);
}

class _PaymentSheet extends ConsumerStatefulWidget {
  const _PaymentSheet({
    required this.item,
    required this.messenger,
    this.existing,
  });

  final DebtItem item;
  final DebtPayment? existing;

  /// The page's messenger: toasts outlive the sheet.
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends ConsumerState<_PaymentSheet> {
  late final _note = TextEditingController(text: widget.existing?.memo);
  late Money? _principal = widget.existing?.principal;
  late Money? _interest = widget.existing?.interest;
  late bool _withInterest = widget.existing?.interest != null;
  late String? _accountId = widget.existing?.accountId;
  late String? _categoryId = widget.existing?.interestCategoryId;
  late CalendarDate _date =
      widget.existing?.occurredOn ?? ref.read(todayProvider);

  /// Bumped by "Pay it all" so the amount field takes the new value.
  var _fill = 0;
  var _busy = false;

  bool get _isEdit => widget.existing != null;
  bool get _owedToMe => widget.item.direction == DebtDirection.owedToMe;

  /// What this payment can pay back: what is owed now, plus the payment
  /// being edited (it is replaced).
  Money get _owedBefore {
    final owed = widget.item.progress.outstanding;
    return widget.existing == null ? owed : owed + widget.existing!.principal;
  }

  Money? get _overpayment {
    final p = _principal;
    if (p == null || !p.isPositive) return null;
    return DebtCalculator.overpayment(outstanding: _owedBefore, payment: p);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save(String accountId, String? categoryId) async {
    final principal = _principal;
    if (principal == null || !principal.isPositive) return;
    final interest = _withInterest && (_interest?.isPositive ?? false)
        ? _interest
        : null;
    setState(() => _busy = true);
    final service = ref.read(debtServiceProvider);
    final ledger = ref.read(ledgerServiceProvider);
    final profile = ref.read(profileIdProvider);
    final debt = widget.item.debt;
    final text = MoneyFormatter().format(principal);
    try {
      final old = widget.existing;
      if (old != null) {
        Future<void> edit() => service.editPayment(
          profileId: profile,
          debtId: debt.id,
          transactionId: old.transactionId,
          principal: principal,
          accountId: accountId,
          occurredOn: _date,
          interest: interest,
          interestCategoryId: interest == null ? null : categoryId,
          memo: _noteOrNull(_note.text),
        );
        try {
          await edit();
        } on LedgerValidationException catch (e) {
          // A reconciled payment changes only once the user confirms
          // (M4.3b): its reconciliation is reopened in the same write.
          if (e.violation != LedgerViolation.reconciledLocked || !mounted) {
            rethrow;
          }
          if (!await confirmReconciledChange(context, deleting: false)) {
            if (mounted) setState(() => _busy = false);
            return;
          }
          await ref
              .read(reconciliationServiceProvider)
              .unlockThen(profile, old.transactionId, edit);
        }
        if (!mounted) return;
        Navigator.of(context).pop();
        showToastWith(
          widget.messenger,
          'Payment saved',
          tone: ToastTone.success,
          actionLabel: 'Undo',
          onAction: () => runUndo(
            widget.messenger,
            () => service.editPayment(
              profileId: profile,
              debtId: debt.id,
              transactionId: old.transactionId,
              principal: old.principal,
              accountId: old.accountId,
              occurredOn: old.occurredOn,
              interest: old.interest,
              interestCategoryId: old.interestCategoryId,
              memo: old.memo,
            ),
          ),
        );
      } else {
        final id = await service.recordPayment(
          profileId: profile,
          debtId: debt.id,
          principal: principal,
          accountId: accountId,
          occurredOn: _date,
          interest: interest,
          interestCategoryId: interest == null ? null : categoryId,
          memo: _noteOrNull(_note.text),
        );
        if (!mounted) return;
        Navigator.of(context).pop();
        final settled = principal == _owedBefore;
        showToastWith(
          widget.messenger,
          settled
              ? '$text recorded. ${debt.counterparty} is paid back!'
              : _owedToMe
              ? '$text received from ${debt.counterparty}'
              : '$text paid to ${debt.counterparty}',
          tone: ToastTone.success,
          actionLabel: 'Undo',
          onAction: () =>
              runUndo(widget.messenger, () => ledger.delete(profile, id)),
        );
      }
    } on DebtValidationException catch (e) {
      _fail(debtViolationText(e.violation));
    } catch (_) {
      _fail("Couldn't save. Nothing was changed; try again.");
    }
  }

  Future<void> _delete() async {
    final old = widget.existing!;
    setState(() => _busy = true);
    final ledger = ref.read(ledgerServiceProvider);
    final profile = ref.read(profileIdProvider);
    try {
      // A reconciled payment is deleted only once the user confirms.
      final reconciled = await ref
          .read(ledgerRepositoryProvider)
          .hasReconciledEntries(old.transactionId);
      if (reconciled) {
        if (!mounted) return;
        if (!await confirmReconciledChange(context, deleting: true)) {
          if (mounted) setState(() => _busy = false);
          return;
        }
        await ref
            .read(reconciliationServiceProvider)
            .deleteReconciled(profile, old.transactionId);
      } else {
        await ledger.delete(profile, old.transactionId);
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      showToastWith(
        widget.messenger,
        'Payment deleted',
        actionLabel: 'Undo',
        onAction: () => runUndo(
          widget.messenger,
          () => ledger.restore(profile, old.transactionId),
        ),
      );
    } catch (_) {
      _fail("Couldn't delete. Nothing was changed; try again.");
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() => _busy = false);
    showToastWith(widget.messenger, message, tone: ToastTone.problem);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final f = MoneyFormatter();
    final debt = widget.item.debt;
    final today = ref.watch(todayProvider);
    final accounts = debtMoneyAccounts(
      ref.watch(accountStatesProvider).value ?? const [],
      debt.currency,
      exceptAccountId: debt.accountId,
    );
    // The account of the payment being edited stays pickable even if it
    // was archived since.
    final accountId = accounts.any((a) => a.id == _accountId)
        ? _accountId
        : accounts.firstOrNull?.id;
    final categories = categoryEntries(
      ref
              .watch(
                categoryChoicesProvider(
                  _owedToMe ? CategoryKind.income : CategoryKind.expense,
                ),
              )
              .value ??
          const [],
    );
    final categoryId = categories.any((e) => e.$1 == _categoryId)
        ? _categoryId
        : defaultInterestCategory(categories);
    final over = _overpayment;
    final interestOk =
        !_withInterest ||
        ((_interest?.isPositive ?? false) && categoryId != null);
    final canSave =
        !_busy &&
        (_principal?.isPositive ?? false) &&
        accountId != null &&
        interestOk;
    final owed = _owedBefore;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          Space.lg,
          0,
          Space.lg,
          Space.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                _isEdit
                    ? 'Edit payment'
                    : _owedToMe
                    ? 'Money received from ${debt.counterparty}'
                    : 'Pay back ${debt.counterparty}',
                style: t.titleMedium,
              ),
            ),
            const SizedBox(height: Space.xs),
            Row(
              children: [
                Expanded(
                  child: Text(
                    owed.isPositive
                        ? 'Still owed: ${f.format(owed)}'
                        : 'Nothing is owed.',
                    style: t.bodyMedium?.copyWith(color: c.textSecondary),
                  ),
                ),
                if (owed.isPositive && _principal != owed)
                  TextButton(
                    onPressed: () => setState(() {
                      _principal = owed;
                      _fill++;
                    }),
                    child: const Text('Pay it all'),
                  ),
              ],
            ),
            const SizedBox(height: Space.sm),
            AmountInput(
              key: ValueKey(('principal', _fill)),
              currency: debt.currency,
              label: _owedToMe ? 'Amount received' : 'Amount paid back',
              plain: true,
              autofocus: !_isEdit,
              initialValue: _principal,
              onChanged: (m) => setState(() => _principal = m),
            ),
            if (over != null) ...[
              const SizedBox(height: Space.xs),
              Semantics(
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Symbols.warning_rounded,
                      size: IconSizes.sm,
                      color: c.warning,
                    ),
                    const SizedBox(width: Space.xs),
                    Expanded(
                      child: Text(
                        "That's ${f.format(over)} more than is owed. The "
                        'debt will show as overpaid.',
                        style: t.bodySmall?.copyWith(color: c.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: Space.lg),
            if (accounts.isEmpty)
              Text(
                'Add an account in ${debt.currency.code} first.',
                style: t.bodyMedium?.copyWith(color: c.error),
              )
            else
              DropdownMenu<String>(
                key: ValueKey(('account', accounts.length)),
                expandedInsets: EdgeInsets.zero,
                label: Text(_owedToMe ? 'Received into' : 'Paid from'),
                initialSelection: accountId,
                onSelected: (v) => setState(() => _accountId = v),
                dropdownMenuEntries: [
                  for (final a in accounts)
                    DropdownMenuEntry(value: a.id, label: a.row.name),
                ],
              ),
            const SizedBox(height: Space.md),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Includes interest'),
              subtitle: Text(
                _owedToMe
                    ? 'Received on top. Counted as income, not as paying '
                          'back the debt.'
                    : 'Paid on top. Counted as spending, not as paying '
                          'back the debt.',
              ),
              value: _withInterest,
              onChanged: (v) => setState(() => _withInterest = v),
            ),
            if (_withInterest) ...[
              AmountInput(
                currency: debt.currency,
                label: 'Interest',
                compact: true,
                initialValue: _interest,
                onChanged: (m) => setState(() => _interest = m),
              ),
              const SizedBox(height: Space.md),
              if (categories.isEmpty)
                Text(
                  _owedToMe
                      ? 'Add an income category first.'
                      : 'Add an expense category first.',
                  style: t.bodyMedium?.copyWith(color: c.error),
                )
              else
                DropdownMenu<String>(
                  key: ValueKey(('category', categories.length)),
                  expandedInsets: EdgeInsets.zero,
                  label: const Text('Interest category'),
                  initialSelection: categoryId,
                  onSelected: (v) => setState(() => _categoryId = v),
                  dropdownMenuEntries: [
                    for (final (id, name) in categories)
                      DropdownMenuEntry(value: id, label: name),
                  ],
                ),
            ],
            const SizedBox(height: Space.md),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionChip(
                avatar: Icon(
                  Symbols.event_rounded,
                  size: 18,
                  color: c.textSecondary,
                ),
                label: Text(dayLabel(_date, today)),
                tooltip: 'Change date',
                onPressed: () async {
                  final d = await pickDebtDate(
                    context,
                    _date,
                    help: _owedToMe ? 'Received on' : 'Paid on',
                  );
                  if (d != null) setState(() => _date = d);
                },
              ),
            ),
            const SizedBox(height: Space.md),
            TextField(
              controller: _note,
              maxLength: 1000,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                counterText: '',
              ),
            ),
            const SizedBox(height: Space.lg),
            FilledButton(
              onPressed: canSave ? () => _save(accountId, categoryId) : null,
              child: Text(
                over != null
                    ? 'Record anyway'
                    : _isEdit
                    ? 'Save'
                    : 'Record payment',
              ),
            ),
            if (_isEdit) ...[
              const SizedBox(height: Space.sm),
              TextButton(
                onPressed: _busy ? null : _delete,
                child: const Text('Delete payment'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Lends (owed to you) or borrows (you owe) more on [item] through an
/// account. Offers undo.
Future<void> showDebtMoreSheet(
  BuildContext context, {
  required DebtItem item,
}) => showCentsySheet<void>(
  context: context,
  glass: true,
  isScrollControlled: true,
  builder: (_) =>
      _MoreSheet(item: item, messenger: ScaffoldMessenger.of(context)),
);

class _MoreSheet extends ConsumerStatefulWidget {
  const _MoreSheet({required this.item, required this.messenger});

  final DebtItem item;
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_MoreSheet> createState() => _MoreSheetState();
}

class _MoreSheetState extends ConsumerState<_MoreSheet> {
  final _note = TextEditingController();
  Money? _amount;
  String? _accountId;
  late CalendarDate _date = ref.read(todayProvider);
  var _busy = false;

  bool get _owedToMe => widget.item.direction == DebtDirection.owedToMe;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save(String accountId) async {
    final amount = _amount;
    if (amount == null || !amount.isPositive) return;
    setState(() => _busy = true);
    final service = ref.read(debtServiceProvider);
    final ledger = ref.read(ledgerServiceProvider);
    final profile = ref.read(profileIdProvider);
    final debt = widget.item.debt;
    final text = MoneyFormatter().format(amount);
    try {
      final id = await service.addMore(
        profileId: profile,
        debtId: debt.id,
        amount: amount,
        accountId: accountId,
        occurredOn: _date,
        memo: _noteOrNull(_note.text),
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      showToastWith(
        widget.messenger,
        _owedToMe
            ? '$text more lent to ${debt.counterparty}'
            : '$text more borrowed from ${debt.counterparty}',
        tone: ToastTone.success,
        actionLabel: 'Undo',
        onAction: () =>
            runUndo(widget.messenger, () => ledger.delete(profile, id)),
      );
    } on DebtValidationException catch (e) {
      _fail(debtViolationText(e.violation));
    } catch (_) {
      _fail("Couldn't save. Nothing was changed; try again.");
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() => _busy = false);
    showToastWith(widget.messenger, message, tone: ToastTone.problem);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final debt = widget.item.debt;
    final today = ref.watch(todayProvider);
    final accounts = debtMoneyAccounts(
      ref.watch(accountStatesProvider).value ?? const [],
      debt.currency,
      exceptAccountId: debt.accountId,
    );
    final accountId = accounts.any((a) => a.id == _accountId)
        ? _accountId
        : accounts.firstOrNull?.id;
    final canSave =
        !_busy && (_amount?.isPositive ?? false) && accountId != null;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          Space.lg,
          0,
          Space.lg,
          Space.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                _owedToMe
                    ? 'Lend more to ${debt.counterparty}'
                    : 'Borrow more from ${debt.counterparty}',
                style: t.titleMedium,
              ),
            ),
            const SizedBox(height: Space.md),
            AmountInput(
              currency: debt.currency,
              label: 'Amount',
              autofocus: true,
              plain: true,
              onChanged: (m) => setState(() => _amount = m),
            ),
            const SizedBox(height: Space.xs),
            Text(
              'Moves money between your accounts and the debt. It is never '
              'counted as spending or income.',
              style: t.bodySmall?.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: Space.lg),
            if (accounts.isEmpty)
              Text(
                'Add an account in ${debt.currency.code} first.',
                style: t.bodyMedium?.copyWith(color: c.error),
              )
            else
              DropdownMenu<String>(
                key: ValueKey(('account', accounts.length)),
                expandedInsets: EdgeInsets.zero,
                label: Text(_owedToMe ? 'Lent from' : 'Received into'),
                initialSelection: accountId,
                onSelected: (v) => setState(() => _accountId = v),
                dropdownMenuEntries: [
                  for (final a in accounts)
                    DropdownMenuEntry(value: a.id, label: a.row.name),
                ],
              ),
            const SizedBox(height: Space.md),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ActionChip(
                avatar: Icon(
                  Symbols.event_rounded,
                  size: 18,
                  color: c.textSecondary,
                ),
                label: Text(dayLabel(_date, today)),
                tooltip: 'Change date',
                onPressed: () async {
                  final d = await pickDebtDate(
                    context,
                    _date,
                    help: _owedToMe ? 'Lent on' : 'Borrowed on',
                  );
                  if (d != null) setState(() => _date = d);
                },
              ),
            ),
            const SizedBox(height: Space.md),
            TextField(
              controller: _note,
              maxLength: 1000,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                counterText: '',
              ),
            ),
            const SizedBox(height: Space.lg),
            FilledButton(
              onPressed: canSave ? () => _save(accountId) : null,
              child: Text(_owedToMe ? 'Lend' : 'Borrow'),
            ),
          ],
        ),
      ),
    );
  }
}

String? _noteOrNull(String text) => text.trim().isEmpty ? null : text.trim();
