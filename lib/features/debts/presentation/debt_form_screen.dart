import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../shared/presentation/account_style.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/widgets.dart';
import '../data/debt_repository.dart';
import 'debt_sheets.dart';
import 'debt_view_model.dart';

/// Where the new-debt form opens; `?direction=i_owe` starts on "I owe".
const newDebtPath = '/accounts/debts/new';

String editDebtPath(String debtId) => '/accounts/debts/$debtId/edit';

/// Adds a debt (who, how much, how it started) or edits one (who, rate,
/// due date, notes). Amounts change only through payments and lending or
/// borrowing more, so the history explains every figure.
class DebtFormScreen extends ConsumerWidget {
  const DebtFormScreen({this.debtId, this.initialDirection, super.key});

  /// Null to add a new debt.
  final String? debtId;
  final DebtDirection? initialDirection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = debtId;
    if (id == null) return _DebtForm(initialDirection: initialDirection);
    Widget page(Widget body) => Scaffold(
      appBar: AppBar(title: const Text('Edit debt')),
      body: body,
    );
    return ref
        .watch(debtStatesProvider)
        .when(
          data: (debts) => switch (debts.where((d) => d.id == id).firstOrNull) {
            final debt? => _DebtForm(existing: debt),
            null => page(
              const Center(
                child: EmptyState(
                  icon: Symbols.help_rounded,
                  title: 'Debt not found',
                  message: 'It may have been deleted.',
                ),
              ),
            ),
          },
          loading: () => page(const PageBody(child: SkeletonRows(count: 3))),
          error: (_, _) => page(
            Center(
              child: ErrorState(
                title: "Couldn't load this debt",
                message: 'Your data is safe. Try again.',
                onRetry: () => ref.invalidate(debtStatesProvider),
              ),
            ),
          ),
        );
  }
}

class _DebtForm extends ConsumerStatefulWidget {
  const _DebtForm({this.existing, this.initialDirection});

  final DebtState? existing;
  final DebtDirection? initialDirection;

  @override
  ConsumerState<_DebtForm> createState() => _DebtFormState();
}

class _DebtFormState extends ConsumerState<_DebtForm> {
  /// Height the floating save bar takes at the bottom of the form.
  static const _saveBarClearance = Heights.button + Space.sm * 2 + Space.lg;

  late final _existing = widget.existing;
  late DebtDirection _direction =
      _existing?.direction ?? widget.initialDirection ?? DebtDirection.owedToMe;
  late final _name = TextEditingController(text: _existing?.counterparty);
  late final _rate = TextEditingController(
    text: _existing?.interestRateBps == null
        ? ''
        : formatRatePercent(_existing!.interestRateBps!),
  );
  late final _notes = TextEditingController(text: _existing?.notes);
  Money? _amount;

  /// The money moved through an account (false: it was owed from before).
  var _throughAccount = true;
  String? _accountId;
  late CalendarDate _date = ref.read(todayProvider);
  late CalendarDate? _dueOn = _existing?.dueOn;
  String? _nameError;
  var _saving = false;

  bool get _isEdit => _existing != null;
  bool get _owedToMe => _direction == DebtDirection.owedToMe;

  @override
  void dispose() {
    _name.dispose();
    _rate.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save({required Currency currency, String? accountId}) async {
    final name = _name.text.trim();
    final rate = parseRatePercent(_rate.text);
    if (name.isEmpty) {
      setState(
        () =>
            _nameError = _owedToMe ? 'Enter who owes you' : 'Enter who you owe',
      );
      return;
    }
    if (!rate.valid) {
      setState(() {});
      return;
    }
    final amount = _amount;
    if (!_isEdit && (amount == null || !amount.isPositive)) return;
    setState(() {
      _nameError = null;
      _saving = true;
    });
    final service = ref.read(debtServiceProvider);
    final profile = ref.read(profileIdProvider);
    final router = GoRouter.of(context);
    try {
      if (_existing case final old?) {
        await service.update(
          profileId: profile,
          debtId: old.id,
          counterparty: name,
          interestRateBps: rate.bps,
          dueOn: _dueOn,
          notes: _notes.text,
        );
        if (!mounted) return;
        showToast(context, '$name saved', tone: ToastTone.success);
        context.pop();
      } else {
        final id = await service.create(
          profileId: profile,
          direction: _direction,
          counterparty: name,
          amount: amount!,
          occurredOn: _date,
          viaAccountId: _throughAccount ? accountId : null,
          interestRateBps: rate.bps,
          dueOn: _dueOn,
          notes: _notes.text,
        );
        final debt = await ref.read(debtRepositoryProvider).find(profile, id);
        if (!mounted) return;
        showToast(context, 'Debt with $name added', tone: ToastTone.success);
        context.pop();
        if (debt != null) router.go('/accounts/${debt.accountId}');
      }
    } on DebtValidationException catch (e) {
      _fail(debtViolationText(e.violation));
    } catch (_) {
      _fail("Couldn't save. Nothing was changed; try again.");
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() => _saving = false);
    showToast(context, message, tone: ToastTone.problem);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    final base =
        ref.watch(baseCurrencyProvider).value ?? Currencies.defaultBase;
    final allAccounts = ref.watch(accountStatesProvider).value ?? const [];
    // Any currency the user holds: the debt takes the account's currency.
    final accounts =
        [
          for (final a in allAccounts)
            if (!a.row.isArchived &&
                a.kind != AccountKind.receivable &&
                a.kind != AccountKind.loan)
              a,
        ]..sort(
          (a, b) => (b.row.isSpendable ? 1 : 0) - (a.row.isSpendable ? 1 : 0),
        );
    final accountId = accounts.any((a) => a.id == _accountId)
        ? _accountId
        : accounts.firstOrNull?.id;
    final viaAccount = _throughAccount && accounts.isNotEmpty;
    final account = accounts.where((a) => a.id == accountId).firstOrNull;
    final currency =
        _existing?.currency ?? (viaAccount ? account?.currency : null) ?? base;
    final rate = parseRatePercent(_rate.text);

    final dueRow = Row(
      children: [
        Expanded(
          child: Text(
            _dueOn == null ? 'No due date' : 'Due ${longDate(_dueOn!)}',
            style: t.bodyMedium,
          ),
        ),
        TextButton(
          onPressed: () async {
            final d = await pickDebtDate(
              context,
              _dueOn ?? today,
              help: 'Due on',
            );
            if (d != null) setState(() => _dueOn = d);
          },
          child: Text(_dueOn == null ? 'Add a due date' : 'Change'),
        ),
        if (_dueOn != null)
          IconButton(
            onPressed: () => setState(() => _dueOn = null),
            icon: const Icon(Symbols.close_rounded),
            tooltip: 'Remove due date',
          ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit debt' : 'New debt'),
        leading: IconButton(
          icon: const Icon(Symbols.close_rounded),
          tooltip: 'Close',
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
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
                    if (_isEdit)
                      Row(
                        children: [
                          CategoryIcon(
                            accountKindIcon(_direction.accountKind),
                            tint: accountKindTint(c, _direction.accountKind),
                          ),
                          const SizedBox(width: Space.md),
                          Expanded(
                            child: Text(
                              '${debtDirectionLabel(_direction)} · '
                              '${currency.code}. Amounts change through '
                              'payments and by lending or borrowing more.',
                              style: t.bodyMedium?.copyWith(
                                color: c.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      CentsySegmented<DebtDirection>(
                        segments: const [
                          CentsySegment(
                            value: DebtDirection.owedToMe,
                            icon: Icon(Symbols.call_received_rounded),
                            label: Text('Owed to me'),
                          ),
                          CentsySegment(
                            value: DebtDirection.iOwe,
                            icon: Icon(Symbols.call_made_rounded),
                            label: Text('I owe'),
                          ),
                        ],
                        selected: {_direction},
                        onSelectionChanged: (s) =>
                            setState(() => _direction = s.single),
                      ),
                    const SizedBox(height: Space.lg),
                    TextField(
                      controller: _name,
                      autofocus: !_isEdit,
                      maxLength: 100,
                      buildCounter: nearLimitCounter,
                      textCapitalization: TextCapitalization.words,
                      decoration: InputDecoration(
                        labelText: _owedToMe ? 'Who owes you' : 'Who you owe',
                        hintText: _owedToMe
                            ? 'e.g. Juan'
                            : 'e.g. Mom, or a lending company',
                        errorText: _nameError,
                      ),
                    ),
                    if (!_isEdit) ...[
                      const SizedBox(height: Space.lg),
                      Text('How it started', style: t.labelMedium),
                      const SizedBox(height: Space.sm),
                      CentsySegmented<bool>(
                        segments: [
                          CentsySegment(
                            value: true,
                            label: Text(
                              _owedToMe ? 'I lent it now' : 'I borrowed it now',
                            ),
                          ),
                          const CentsySegment(
                            value: false,
                            label: Text('Owed from before'),
                          ),
                        ],
                        selected: {_throughAccount},
                        onSelectionChanged: (s) =>
                            setState(() => _throughAccount = s.single),
                      ),
                      const SizedBox(height: Space.xs),
                      Text(
                        _throughAccount
                            ? 'Moves money between your account and the '
                                  'debt. Never counted as spending or income.'
                            : 'For a debt that started before you used '
                                  'Centsy: no account changes. Never counted '
                                  'as spending or income.',
                        style: t.bodySmall?.copyWith(color: c.textSecondary),
                      ),
                      const SizedBox(height: Space.lg),
                      AmountInput(
                        key: ValueKey(currency.code),
                        plain: true,
                        currency: currency,
                        label: _throughAccount
                            ? (_owedToMe ? 'Amount lent' : 'Amount borrowed')
                            : (_owedToMe
                                  ? 'Amount owed to you now'
                                  : 'Amount you owe now'),
                        initialValue: _amount?.currency == currency
                            ? _amount
                            : null,
                        onChanged: (m) => setState(() => _amount = m),
                      ),
                      if (_throughAccount) ...[
                        const SizedBox(height: Space.lg),
                        if (accounts.isEmpty)
                          Text(
                            'Add an account first, or choose "Owed from '
                            'before".',
                            style: t.bodyMedium?.copyWith(color: c.error),
                          )
                        else
                          DropdownMenu<String>(
                            key: ValueKey(('account', accounts.length)),
                            expandedInsets: EdgeInsets.zero,
                            label: Text(
                              _owedToMe ? 'Lent from' : 'Received into',
                            ),
                            initialSelection: accountId,
                            onSelected: (v) => setState(() => _accountId = v),
                            dropdownMenuEntries: [
                              for (final a in accounts)
                                DropdownMenuEntry(
                                  value: a.id,
                                  label: a.row.name,
                                ),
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
                              help: _throughAccount
                                  ? (_owedToMe ? 'Lent on' : 'Borrowed on')
                                  : 'Owed as of',
                            );
                            if (d != null) setState(() => _date = d);
                          },
                        ),
                      ),
                    ],
                    const SizedBox(height: Space.lg),
                    TextField(
                      controller: _rate,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Yearly interest rate (optional)',
                        suffixText: '%',
                        helperText:
                            'For your reference. Record interest with each '
                            'payment.',
                        helperMaxLines: 2,
                        errorText: rate.valid
                            ? null
                            : 'Enter a rate up to 1000, with up to 2 '
                                  'decimals.',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: Space.md),
                    dueRow,
                    const SizedBox(height: Space.md),
                    TextField(
                      controller: _notes,
                      maxLength: 1000,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                        hintText: 'e.g. Agreed to pay ₱1,000 every payday',
                      ),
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
                            onPressed:
                                _saving ||
                                    (!_isEdit &&
                                        (!(_amount?.isPositive ?? false) ||
                                            _amount!.currency != currency ||
                                            (viaAccount && accountId == null) ||
                                            (_throughAccount &&
                                                accounts.isEmpty)))
                                ? null
                                : () => _save(
                                    currency: currency,
                                    accountId: accountId,
                                  ),
                            child: Text(_isEdit ? 'Save' : 'Add debt'),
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
