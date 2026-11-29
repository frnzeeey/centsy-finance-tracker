import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../entitlements/entitlement_service.dart';
import '../../entitlements/presentation/upgrade_sheet.dart';
import '../../ledger/data/activity_query_repository.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/widgets.dart';
import '../data/goal_repository.dart';
import 'goals_view_model.dart';

/// What to tell the user when a goal write is refused.
String goalViolationText(GoalViolation v, {int? freeLimit}) => switch (v) {
  GoalViolation.invalidName => 'Give the goal a name (up to 100 characters).',
  GoalViolation.invalidTarget => 'Enter a target above zero.',
  GoalViolation.invalidAccount =>
    'Pick an account you save in (not a card or loan).',
  GoalViolation.notFound => 'This goal no longer exists.',
  GoalViolation.limitReached =>
    'The free plan includes ${freeLimit ?? 3} active goals. Mark one done '
        'or archive it first.',
  GoalViolation.invalidAllocation =>
    "You can't take back more than is set aside.",
};

/// Runs an undo from a toast; says so if it could not be done.
void runUndo(
  ScaffoldMessengerState messenger,
  Future<void> Function() undo, {
  String failed = "Couldn't undo. Nothing was changed.",
}) {
  undo().catchError((Object _) {
    showToastWith(messenger, failed, tone: ToastTone.problem);
  });
}

/// Creates a goal, or edits [goal] (name, target, date; how it saves stays
/// as created). Saving offers undo.
Future<void> showGoalFormSheet(BuildContext context, {GoalItem? goal}) =>
    showCentsySheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _GoalForm(goal: goal, messenger: ScaffoldMessenger.of(context)),
    );

class _GoalForm extends ConsumerStatefulWidget {
  const _GoalForm({required this.messenger, this.goal});

  final GoalItem? goal;

  /// The page's messenger: toasts outlive the sheet.
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends ConsumerState<_GoalForm> {
  late final _name = TextEditingController(text: widget.goal?.name);
  late Money? _target = widget.goal?.goal.target;
  late CalendarDate? _targetOn = widget.goal?.goal.targetOn;
  late GoalMode _mode = widget.goal?.goal.mode ?? GoalMode.allocations;
  String? _accountId;
  var _busy = false;

  bool get _isEdit => widget.goal != null;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetOn == null
          ? DateTime(today.year + 1, today.month, today.day)
          : DateTime(_targetOn!.year, _targetOn!.month, _targetOn!.day),
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: DateTime(today.year + 50, 12, 31),
      helpText: 'Reach it by',
    );
    if (picked != null) {
      setState(
        () => _targetOn = CalendarDate(picked.year, picked.month, picked.day),
      );
    }
  }

  Future<void> _save() async {
    final target = _target;
    if (target == null || !target.isPositive) return;
    setState(() => _busy = true);
    final repo = ref.read(goalRepositoryProvider);
    final profile = ref.read(profileIdProvider);
    final freeLimit = ref
        .read(entitlementServiceProvider)
        .limit(Feature.activeGoals);
    final name = _name.text.trim();
    try {
      final old = widget.goal?.goal;
      if (old != null) {
        await repo.update(
          profileId: profile,
          id: old.id,
          name: name,
          target: target,
          targetOn: _targetOn,
          icon: old.icon,
        );
        if (!mounted) return;
        Navigator.of(context).pop();
        showToastWith(
          widget.messenger,
          '$name saved',
          tone: ToastTone.success,
          actionLabel: 'Undo',
          onAction: () => runUndo(
            widget.messenger,
            () => repo.update(
              profileId: profile,
              id: old.id,
              name: old.name,
              target: old.target,
              targetOn: old.targetOn,
              icon: old.icon,
            ),
          ),
        );
      } else {
        final id = await repo.create(
          profileId: profile,
          name: name,
          target: target,
          mode: _mode,
          linkedAccountId: _mode == GoalMode.linkedAccount ? _accountId : null,
          targetOn: _targetOn,
        );
        if (!mounted) return;
        Navigator.of(context).pop();
        showToastWith(
          widget.messenger,
          'Goal created: $name',
          tone: ToastTone.success,
          actionLabel: 'Undo',
          onAction: () =>
              runUndo(widget.messenger, () => repo.delete(profile, id)),
        );
      }
    } on GoalValidationException catch (e) {
      final text = goalViolationText(e.violation, freeLimit: freeLimit);
      if (e.violation == GoalViolation.limitReached && mounted) {
        // What Pro adds, over the sheet kept as typed (M6.5).
        setState(() => _busy = false);
        await showUpgradeSheet(context, reason: text);
        return;
      }
      _fail(text);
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
    final base = ref.watch(baseCurrencyProvider).value;
    // Accounts a goal can follow: live, not archived, money you hold.
    final accounts = [
      for (final a
          in ref.watch(accountStatesProvider).value ?? const <AccountState>[])
        if (!a.isLiability && !a.row.isArchived) a,
    ];
    final account = accounts.where((a) => a.id == _accountId).firstOrNull;
    final linked = _mode == GoalMode.linkedAccount;
    final currency = _isEdit
        ? widget.goal!.goal.currency
        : linked
        ? account?.currency
        : base;
    final canSave =
        !_busy &&
        _name.text.trim().isNotEmpty &&
        (_target?.isPositive ?? false) &&
        _target!.currency == currency &&
        (_isEdit || !linked || account != null);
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
                _isEdit ? 'Edit goal' : 'New goal',
                style: t.titleMedium,
              ),
            ),
            const SizedBox(height: Space.md),
            TextField(
              controller: _name,
              autofocus: !_isEdit,
              maxLength: 100,
              textCapitalization: TextCapitalization.sentences,
              buildCounter: nearLimitCounter,
              decoration: const InputDecoration(
                labelText: 'Name',
                hintText: 'e.g. Emergency fund',
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: Space.lg),
            Text('How you save', style: t.labelMedium),
            const SizedBox(height: Space.sm),
            if (_isEdit)
              Text(
                widget.goal!.linked
                    ? 'Follows ${widget.goal!.goal.linkedAccountName ?? 'an account'}'
                    : 'Set aside by hand',
                style: t.bodyLarge,
              )
            else
              CentsySegmented<GoalMode>(
                segments: const [
                  CentsySegment(
                    value: GoalMode.allocations,
                    icon: Icon(Symbols.savings_rounded),
                    label: Text('Set aside'),
                  ),
                  CentsySegment(
                    value: GoalMode.linkedAccount,
                    icon: Icon(Symbols.account_balance_rounded),
                    label: Text('Follow an account'),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (s) => setState(() => _mode = s.single),
              ),
            const SizedBox(height: Space.xs),
            Text(
              linked
                  ? "Progress is the account's balance, so it is always up "
                        'to date.'
                  : 'Earmark money as you save. It stays in your accounts '
                        'and never changes your balances.',
              style: t.bodySmall?.copyWith(color: c.textSecondary),
            ),
            if (linked && !_isEdit) ...[
              const SizedBox(height: Space.md),
              if (accounts.isEmpty)
                Text(
                  'Add an account you save in first.',
                  style: t.bodyMedium?.copyWith(color: c.textSecondary),
                )
              else
                Wrap(
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  children: [
                    for (final a in accounts)
                      ChoiceChip(
                        label: Text(a.row.name),
                        selected: a.id == _accountId,
                        onSelected: (_) => setState(() => _accountId = a.id),
                      ),
                  ],
                ),
            ],
            const SizedBox(height: Space.lg),
            if (currency != null)
              AmountInput(
                // A new currency (another account) starts a fresh field.
                key: ValueKey(currency.code),
                currency: currency,
                label: 'Target',
                plain: true,
                initialValue: _target?.currency == currency ? _target : null,
                onChanged: (m) => setState(() => _target = m),
              ),
            const SizedBox(height: Space.md),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _targetOn == null
                        ? 'No target date'
                        : 'Reach it by ${longDate(_targetOn!)}',
                    style: t.bodyMedium,
                  ),
                ),
                TextButton(
                  onPressed: _pickDate,
                  child: Text(_targetOn == null ? 'Add a date' : 'Change'),
                ),
                if (_targetOn != null)
                  IconButton(
                    onPressed: () => setState(() => _targetOn = null),
                    icon: const Icon(Symbols.close_rounded),
                    tooltip: 'Remove target date',
                  ),
              ],
            ),
            const SizedBox(height: Space.lg),
            FilledButton(
              onPressed: canSave ? _save : null,
              child: Text(_isEdit ? 'Save' : 'Create goal'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sets money aside for an allocations [goal], or takes some back
/// ([takeBack]). Offers undo.
Future<void> showGoalAmountSheet(
  BuildContext context, {
  required GoalItem goal,
  bool takeBack = false,
}) => showCentsySheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) => _AmountSheet(
    goal: goal,
    takeBack: takeBack,
    messenger: ScaffoldMessenger.of(context),
  ),
);

class _AmountSheet extends ConsumerStatefulWidget {
  const _AmountSheet({
    required this.goal,
    required this.takeBack,
    required this.messenger,
  });

  final GoalItem goal;
  final bool takeBack;
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_AmountSheet> createState() => _AmountSheetState();
}

class _AmountSheetState extends ConsumerState<_AmountSheet> {
  final _note = TextEditingController();
  Money? _amount;
  var _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Money get _saved => widget.goal.goal.saved;

  bool get _tooMuch => widget.takeBack && _amount != null && _amount! > _saved;

  Future<void> _save() async {
    final amount = _amount;
    if (amount == null || !amount.isPositive || _tooMuch) return;
    setState(() => _busy = true);
    final repo = ref.read(goalRepositoryProvider);
    final profile = ref.read(profileIdProvider);
    final goal = widget.goal.goal;
    final text = MoneyFormatter().format(amount);
    try {
      final id = await repo.allocate(
        profileId: profile,
        goalId: goal.id,
        amount: widget.takeBack ? -amount : amount,
        on: ref.read(todayProvider),
        note: _note.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      final nowReached = !widget.takeBack && !widget.goal.progress.reached
          ? _saved + amount >= goal.target
          : false;
      showToastWith(
        widget.messenger,
        widget.takeBack
            ? '$text taken back from ${goal.name}'
            : nowReached
            ? '$text set aside. ${goal.name} is reached!'
            : '$text set aside for ${goal.name}',
        tone: ToastTone.success,
        actionLabel: 'Undo',
        onAction: () => runUndo(
          widget.messenger,
          () => repo.removeAllocation(profile, id),
          failed: widget.takeBack
              ? "Couldn't undo. Nothing was changed."
              : "Couldn't undo: money was taken back since. Nothing was "
                    'changed.',
        ),
      );
    } on GoalValidationException catch (e) {
      _fail(goalViolationText(e.violation));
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
    final goal = widget.goal.goal;
    final saved = MoneyFormatter().format(_saved);
    final canSave = !_busy && (_amount?.isPositive ?? false) && !_tooMuch;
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
                widget.takeBack
                    ? 'Take back from ${goal.name}'
                    : 'Set aside for ${goal.name}',
                style: t.titleMedium,
              ),
            ),
            const SizedBox(height: Space.md),
            AmountInput(
              currency: goal.currency,
              label: 'Amount',
              autofocus: true,
              plain: true,
              onChanged: (m) => setState(() => _amount = m),
            ),
            const SizedBox(height: Space.xs),
            Text(
              _tooMuch
                  ? 'Only $saved is set aside.'
                  : widget.takeBack
                  ? 'Up to $saved. Your account balances stay the same.'
                  : 'Your account balances stay the same: this only '
                        'earmarks money for the goal.',
              style: t.bodySmall?.copyWith(
                color: _tooMuch ? c.error : c.textSecondary,
              ),
            ),
            const SizedBox(height: Space.md),
            TextField(
              controller: _note,
              maxLength: 200,
              buildCounter: nearLimitCounter,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            const SizedBox(height: Space.lg),
            FilledButton(
              onPressed: canSave ? _save : null,
              child: Text(widget.takeBack ? 'Take back' : 'Set aside'),
            ),
          ],
        ),
      ),
    );
  }
}
