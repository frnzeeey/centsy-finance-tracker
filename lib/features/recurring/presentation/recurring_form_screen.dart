import 'dart:async';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../app_lock/application/app_lock.dart';
import '../../entitlements/entitlement_service.dart';
import '../../entitlements/presentation/upgrade_sheet.dart';
import '../../ledger/data/activity_query_repository.dart';
import '../../settings/application/preferences.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/view_models.dart';
import '../../shared/presentation/widgets.dart';
import '../../transactions/presentation/add_transaction_screen.dart'
    show CategoryPicker, categoriesByUse;
import '../application/reminders.dart';
import '../data/recurring_repository.dart';
import 'recurring_view_model.dart';

/// Where new recurring transactions are created.
const newRecurringPath = '/recurring/new';

/// What to tell the user when a recurring write is refused.
String recurringViolationText(RecurringViolation v, {int? freeLimit}) =>
    switch (v) {
      RecurringViolation.invalidName =>
        'Give it a name (up to 100 characters).',
      RecurringViolation.invalidAmount =>
        "Enter an amount above zero, in the account's currency.",
      RecurringViolation.invalidDetails =>
        'Its account or category was deleted or no longer fits. Edit it '
            'to choose another.',
      RecurringViolation.invalidSchedule =>
        'It never repeats between these dates. Check the start and end.',
      RecurringViolation.notFound => 'This recurring item no longer exists.',
      RecurringViolation.limitReached =>
        'The free plan includes ${freeLimit ?? 3} active recurring items. '
            'Pause or delete one first.',
      RecurringViolation.notDue =>
        'That one was already recorded or skipped, perhaps in another '
            'window.',
    };

/// Creates a recurring transaction, or edits [templateId].
class RecurringFormScreen extends ConsumerWidget {
  const RecurringFormScreen({this.templateId, super.key});
  final String? templateId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = templateId;
    if (id == null) return const _RecurringForm();
    final templates = ref.watch(recurringTemplatesProvider);
    return switch (templates) {
      AsyncData(:final value) => switch (value
          .where((t) => t.id == id)
          .firstOrNull) {
        final t? => _RecurringForm(existing: t),
        null => Scaffold(
          appBar: AppBar(title: const Text('Edit recurring')),
          body: const Center(
            child: EmptyState(
              icon: Symbols.event_repeat_rounded,
              title: 'Not found',
              message: 'It may have been deleted.',
            ),
          ),
        ),
      },
      AsyncError() => Scaffold(
        appBar: AppBar(title: const Text('Edit recurring')),
        body: ErrorState(
          title: "Couldn't load it",
          message: 'Your data is safe. Try again.',
          onRetry: () => ref.invalidate(recurringTemplatesProvider),
        ),
      ),
      _ => Scaffold(
        appBar: AppBar(title: const Text('Edit recurring')),
        body: const SkeletonRows(count: 4),
      ),
    };
  }
}

class _RecurringForm extends ConsumerStatefulWidget {
  const _RecurringForm({this.existing});
  final RecurringTemplate? existing;

  @override
  ConsumerState<_RecurringForm> createState() => _RecurringFormState();
}

/// Height the floating save bar takes at the bottom of the form.
const _saveBarClearance = Heights.button + Space.sm * 2 + Space.lg;

class _RecurringFormState extends ConsumerState<_RecurringForm> {
  late final RecurringInput? _old = widget.existing?.input;
  late TransactionType _type = _old?.type ?? TransactionType.expense;
  late final _name = TextEditingController(text: _old?.name);
  late final _payee = TextEditingController(text: _old?.payee);
  late final _memo = TextEditingController(text: _old?.memo);
  late Money? _amount = _old?.amount;
  late String? _categoryId = _old?.categoryId;
  late String? _accountId = _old?.accountId;
  late String? _toAccountId = _old?.toAccountId;
  late RecurrenceFrequency _frequency =
      _old?.rule.frequency ?? RecurrenceFrequency.monthly;
  late int _interval = _old?.rule.interval ?? 1;

  /// Null: the start date's weekday / day of the month.
  late Set<int>? _weekdays = _old?.rule.weekdays;
  late int? _monthDay = _old?.rule.monthDay;
  late CalendarDate _startsOn = _old?.startsOn ?? ref.read(todayProvider);
  late CalendarDate? _endsOn = _old?.endsOn;
  late bool _autoPost = _old?.autoPost ?? false;
  late int? _remindDaysBefore = _old?.remindDaysBefore;
  final _errors = <String, String>{};
  var _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void dispose() {
    _name.dispose();
    _payee.dispose();
    _memo.dispose();
    super.dispose();
  }

  RecurrenceRule get _rule => switch (_frequency) {
    RecurrenceFrequency.weekly => RecurrenceRule.weekly(
      interval: _interval,
      weekdays: _weekdays,
    ),
    RecurrenceFrequency.monthly => RecurrenceRule.monthly(
      interval: _interval,
      day: _monthDay,
    ),
    _ => RecurrenceRule(frequency: _frequency, interval: _interval),
  };

  RecurringSchedule get _schedule =>
      RecurringSchedule(rule: _rule, startsOn: _startsOn, endsOn: _endsOn);

  bool get _sameSchedule {
    final old = _old;
    return old != null &&
        old.rule == _rule &&
        old.startsOn == _startsOn &&
        old.endsOn == _endsOn;
  }

  /// The next few dates it will be due, as saving would leave it.
  List<CalendarDate> _preview(CalendarDate today) {
    final existing = widget.existing;
    if (_sameSchedule && existing != null) {
      final next = existing.nextDueOn;
      return next == null ? const [] : _schedule.upcoming(next);
    }
    final first = RecurringCalculator.firstDue(_schedule, today: today);
    return first == null ? const [] : _schedule.upcoming(first);
  }

  CategoryKind get _categoryKind => _type == TransactionType.income
      ? CategoryKind.income
      : CategoryKind.expense;

  /// [choices] plus the current category when it is not among them (a
  /// subcategory), so editing shows it selected.
  List<CategoryChoice> _withCurrent(List<CategoryChoice> choices) {
    final id = _categoryId;
    if (id == null || choices.any((c) => c.id == id)) return choices;
    final row = (ref.watch(categoriesByIdProvider).value ?? const {})[id];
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

  bool _validate(List<AccountSummary> accounts, CalendarDate today) {
    _errors.clear();
    if (_name.text.trim().isEmpty) _errors['name'] = 'Give it a name';
    if (_amount == null || !_amount!.isPositive) {
      _errors['amount'] = 'Enter an amount';
    }
    if (_type == TransactionType.transfer) {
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
    if (_endsOn != null && _endsOn!.isBefore(_startsOn)) {
      _errors['schedule'] = 'The end date is before the start';
    } else if (_preview(today).isEmpty) {
      _errors['schedule'] = 'It never repeats between these dates';
    }
    setState(() {});
    return _errors.isEmpty;
  }

  RecurringInput _input() => RecurringInput(
    name: _name.text.trim(),
    type: _type,
    accountId: _accountId!,
    toAccountId: _type == TransactionType.transfer ? _toAccountId : null,
    categoryId: _type == TransactionType.transfer ? null : _categoryId,
    amount: _amount!,
    payee: _payee.text,
    memo: _memo.text,
    rule: _rule,
    startsOn: _startsOn,
    endsOn: _endsOn,
    autoPost: _autoPost,
    remindDaysBefore: _remindDaysBefore,
  );

  Future<void> _save(List<AccountSummary> accounts) async {
    final today = ref.read(todayProvider);
    if (_saving || !_validate(accounts, today)) return;
    setState(() => _saving = true);
    final repo = ref.read(recurringRepositoryProvider);
    final profile = ref.read(profileIdProvider);
    final freeLimit = ref
        .read(entitlementServiceProvider)
        .limit(Feature.activeRecurring);
    final messenger = ScaffoldMessenger.of(context);
    final input = _input();
    // Asked when a reminder is set, where it makes sense to the user.
    final remindersOff =
        input.remindDaysBefore != null &&
        (ref.read(preferencesProvider).value?.remindersOn ?? true) &&
        !await ref
            .read(appLockProvider.notifier)
            .whileOwnDialog(
              ref.read(reminderSchedulerProvider).requestPermission,
            );
    if (!mounted) return;
    String saved(String message) => remindersOff
        ? "$message. Reminders won't show until you allow notifications "
              'for Centsy in system settings'
        : message;
    try {
      final existing = widget.existing;
      if (existing != null) {
        final old = await repo.update(
          profile,
          existing.id,
          input,
          today: today,
        );
        if (!mounted) return;
        showToastWith(
          messenger,
          saved('Changes saved'),
          tone: ToastTone.success,
          actionLabel: 'Undo',
          onAction: () => _undo(messenger, () => repo.restore(profile, old)),
        );
      } else {
        final id = await repo.create(profile, input, today: today);
        if (!mounted) return;
        showToastWith(
          messenger,
          saved('${input.name} added'),
          tone: ToastTone.success,
          actionLabel: 'Undo',
          onAction: () => _undo(messenger, () => repo.delete(profile, id)),
        );
      }
      unawaited(Navigator.of(context).maybePop());
    } on RecurringValidationException catch (e) {
      final text = recurringViolationText(e.violation, freeLimit: freeLimit);
      if (e.violation == RecurringViolation.limitReached && mounted) {
        // What Pro adds, with the form kept as typed (M6.5).
        setState(() => _saving = false);
        await showUpgradeSheet(context, reason: text);
        return;
      }
      _fail(text);
    } catch (_) {
      _fail("Couldn't save. Nothing was changed; try again.");
    }
  }

  static void _undo(
    ScaffoldMessengerState messenger,
    Future<void> Function() undo,
  ) {
    undo().catchError((Object _) {
      showToastWith(
        messenger,
        "Couldn't undo. Nothing was changed.",
        tone: ToastTone.problem,
      );
    });
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() => _saving = false);
    showToast(context, message, tone: ToastTone.problem);
  }

  Future<CalendarDate?> _pickDate(
    CalendarDate initial, {
    required CalendarDate first,
    required String help,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(first.year, first.month, first.day),
      lastDate: DateTime(initial.year + 50, 12, 31),
      helpText: help,
    );
    return picked == null
        ? null
        : CalendarDate(picked.year, picked.month, picked.day);
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final c = context.centsy;
    final loaded = ref.watch(accountListProvider).value;
    final accounts = [
      for (final a in loaded ?? const <AccountSummary>[])
        if (!a.isArchived) a,
    ];
    if (loaded != null && accounts.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('New recurring')),
        body: Center(
          child: EmptyState(
            icon: Symbols.account_balance_wallet_rounded,
            title: 'Add an account first',
            message: 'Recurring transactions are recorded in an account.',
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
    final currency =
        account?.balance.currency ??
        _old?.amount.currency ??
        Currencies.defaultBase;
    final preview = _preview(today);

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

    Widget error(String key) => _errors[key] == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: Space.xs, left: Space.md),
            child: Text(
              _errors[key]!,
              style: t.bodySmall?.copyWith(color: c.error),
            ),
          );

    final unit = switch (_frequency) {
      RecurrenceFrequency.daily => _interval == 1 ? 'day' : 'days',
      RecurrenceFrequency.weekly => _interval == 1 ? 'week' : 'weeks',
      RecurrenceFrequency.monthly => _interval == 1 ? 'month' : 'months',
      RecurrenceFrequency.yearly => _interval == 1 ? 'year' : 'years',
    };
    final weekdays = _weekdays ?? {_startsOn.weekday};
    final monthDay = _monthDay ?? _startsOn.day;

    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CentsySegmented<TransactionType>(
          segments: const [
            CentsySegment(
              value: TransactionType.expense,
              label: Text('Expense'),
            ),
            CentsySegment(value: TransactionType.income, label: Text('Income')),
            CentsySegment(
              value: TransactionType.transfer,
              label: Text('Transfer'),
            ),
          ],
          selected: {_type},
          onSelectionChanged: (s) => setState(() {
            _type = s.first;
            _categoryId = null;
            _errors.clear();
          }),
        ),
        const SizedBox(height: Space.lg),
        TextField(
          controller: _name,
          autofocus: !_isEdit,
          maxLength: 100,
          textCapitalization: TextCapitalization.sentences,
          buildCounter: nearLimitCounter,
          decoration: InputDecoration(
            labelText: 'Name',
            hintText: switch (_type) {
              TransactionType.income => 'e.g. Salary',
              TransactionType.transfer => 'e.g. Monthly savings',
              _ => 'e.g. Rent',
            },
            errorText: _errors['name'],
          ),
        ),
        const SizedBox(height: Space.lg),
        AmountInput(
          key: ValueKey(currency),
          plain: true,
          currency: currency,
          label: 'Amount',
          initialValue: _amount?.currency == currency ? _amount : null,
          onChanged: (m) => _amount = m,
        ),
        error('amount'),
        const SizedBox(height: Space.lg),
        if (_type == TransactionType.transfer) ...[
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
        ] else ...[
          Text('Category', style: t.labelMedium),
          const SizedBox(height: Space.sm),
          CategoryPicker(
            categories: categoriesByUse(
              ref.watch(categoryUseProvider).value ?? const {},
              _withCurrent(
                ref.watch(categoryChoicesProvider(_categoryKind)).value ??
                    const [],
              ),
            ),
            selectedId: _categoryId,
            onSelected: (id) => setState(() {
              _categoryId = id;
              _errors.remove('category');
            }),
          ),
          error('category'),
          const SizedBox(height: Space.lg),
          accountMenu(
            _type == TransactionType.income ? 'Into account' : 'Paid from',
            _accountId,
            (v) => setState(() => _accountId = v ?? _accountId),
          ),
        ],
        const SizedBox(height: Space.md),
        TextField(
          controller: _payee,
          maxLength: 200,
          textCapitalization: TextCapitalization.sentences,
          buildCounter: nearLimitCounter,
          decoration: const InputDecoration(
            labelText: 'Payee or description (optional)',
          ),
        ),
        const SizedBox(height: Space.xl),
        Semantics(header: true, child: Text('Repeats', style: t.titleSmall)),
        const SizedBox(height: Space.sm),
        CentsySegmented<RecurrenceFrequency>(
          segments: const [
            CentsySegment(
              value: RecurrenceFrequency.daily,
              label: Text('Daily'),
            ),
            CentsySegment(
              value: RecurrenceFrequency.weekly,
              label: Text('Weekly'),
            ),
            CentsySegment(
              value: RecurrenceFrequency.monthly,
              label: Text('Monthly'),
            ),
            CentsySegment(
              value: RecurrenceFrequency.yearly,
              label: Text('Yearly'),
            ),
          ],
          selected: {_frequency},
          onSelectionChanged: (s) => setState(() {
            _frequency = s.first;
            _weekdays = null;
            _monthDay = null;
            _errors.remove('schedule');
          }),
        ),
        const SizedBox(height: Space.md),
        MergeSemantics(
          child: Row(
            children: [
              Text('Every', style: t.bodyLarge),
              IconButton(
                onPressed: _interval > 1
                    ? () => setState(() => _interval--)
                    : null,
                icon: const Icon(Symbols.remove_rounded),
                tooltip: 'Less often',
              ),
              Text('$_interval $unit', style: t.bodyLarge),
              IconButton(
                onPressed: _interval < RecurrenceRule.maxInterval
                    ? () => setState(() => _interval++)
                    : null,
                icon: const Icon(Symbols.add_rounded),
                tooltip: 'More apart',
              ),
            ],
          ),
        ),
        if (_frequency == RecurrenceFrequency.weekly) ...[
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xs,
            children: [
              for (final (i, name) in const [
                'Mon',
                'Tue',
                'Wed',
                'Thu',
                'Fri',
                'Sat',
                'Sun',
              ].indexed)
                FilterChip(
                  label: Text(name),
                  selected: weekdays.contains(i + 1),
                  // At least one day stays chosen.
                  onSelected: weekdays.length == 1 && weekdays.contains(i + 1)
                      ? null
                      : (on) => setState(() {
                          final days = {...weekdays};
                          on ? days.add(i + 1) : days.remove(i + 1);
                          _weekdays = days;
                        }),
                ),
            ],
          ),
        ],
        if (_frequency == RecurrenceFrequency.monthly) ...[
          const SizedBox(height: Space.sm),
          DropdownMenu<int>(
            key: ValueKey(monthDay),
            label: const Text('On day'),
            initialSelection: monthDay,
            menuHeight: 320,
            onSelected: (d) => setState(() => _monthDay = d),
            dropdownMenuEntries: [
              for (var d = 1; d <= 31; d++)
                DropdownMenuEntry(value: d, label: ordinal(d)),
            ],
          ),
        ],
        const SizedBox(height: Space.md),
        _DateRow(
          label: _isEdit ? 'Started' : 'Starts',
          value: longDate(_startsOn),
          action: 'Change',
          onPressed: () async {
            final d = await _pickDate(
              _startsOn,
              first: CalendarDate(2000, 1, 1),
              help: 'Starts on',
            );
            if (d != null) setState(() => _startsOn = d);
          },
        ),
        _DateRow(
          label: 'Ends',
          value: _endsOn == null ? 'Never' : longDate(_endsOn!),
          action: _endsOn == null ? 'Set an end' : 'Change',
          onPressed: () async {
            final d = await _pickDate(
              _endsOn ?? _startsOn.addDays(365),
              first: _startsOn,
              help: 'Ends on',
            );
            if (d != null) setState(() => _endsOn = d);
          },
          onClear: _endsOn == null
              ? null
              : () => setState(() => _endsOn = null),
        ),
        error('schedule'),
        const SizedBox(height: Space.sm),
        Text(
          [
            scheduleText(_rule, _startsOn),
            if (preview.isNotEmpty)
              'Next: ${preview.map(shortDate).join(', ')}'
            else
              'No dates left',
          ].join('. '),
          style: t.bodySmall?.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: Space.lg),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _autoPost,
          onChanged: (v) => setState(() => _autoPost = v),
          title: const Text('Record automatically'),
          subtitle: Text(
            _autoPost
                ? 'Recorded on its due date, next time you open Centsy.'
                : 'Shows as due; you record or skip each one.',
          ),
        ),
        const SizedBox(height: Space.sm),
        DropdownMenu<int>(
          key: const ValueKey('remind'),
          label: const Text('Remind me'),
          // -1 stands for "Off" (DropdownMenu shows no label for null).
          initialSelection: _remindDaysBefore ?? -1,
          expandedInsets: EdgeInsets.zero,
          onSelected: (d) =>
              setState(() => _remindDaysBefore = d == null || d < 0 ? null : d),
          dropdownMenuEntries: [
            for (final d in [
              -1,
              ...reminderChoices,
              // A stored value the menu doesn't offer stays selectable.
              if (_old?.remindDaysBefore case final stored?
                  when !reminderChoices.contains(stored))
                stored,
            ])
              DropdownMenuEntry(
                value: d,
                label: reminderLabel(d < 0 ? null : d),
              ),
          ],
        ),
        if (_remindDaysBefore != null) ...[
          const SizedBox(height: Space.xs),
          Text(
            ref.watch(preferencesProvider).value?.remindersOn ?? true
                ? 'A notification at 9:00 AM that day.'
                : 'Reminders are turned off in Settings, so none will '
                      'show until you turn them on.',
            style: t.bodySmall?.copyWith(color: c.textSecondary),
          ),
        ],
        const SizedBox(height: Space.md),
        TextField(
          controller: _memo,
          maxLength: 1000,
          maxLines: 2,
          minLines: 1,
          buildCounter: nearLimitCounter,
          decoration: const InputDecoration(labelText: 'Note (optional)'),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit recurring' : 'New recurring'),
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
            MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: MediaQuery.paddingOf(
                  context,
                ).copyWith(bottom: _saveBarClearance),
              ),
              child: PageBody(maxWidth: 560, child: form),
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
                            child: Text(_isEdit ? 'Save' : 'Add recurring'),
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

/// "Starts   Nov 21, 2026   [Change]" with an optional clear button.
class _DateRow extends StatelessWidget {
  const _DateRow({
    required this.label,
    required this.value,
    required this.action,
    required this.onPressed,
    this.onClear,
  });

  final String label;
  final String value;
  final String action;
  final VoidCallback onPressed;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Row(
      children: [
        SizedBox(
          width: 72,
          child: Text(
            label,
            style: t.bodyMedium?.copyWith(color: context.centsy.textSecondary),
          ),
        ),
        Expanded(child: Text(value, style: t.bodyLarge)),
        TextButton(
          onPressed: onPressed,
          child: Text(action, semanticsLabel: '$action ${label.toLowerCase()}'),
        ),
        if (onClear != null)
          IconButton(
            onPressed: onClear,
            icon: const Icon(Symbols.close_rounded),
            tooltip: 'Remove end date',
          ),
      ],
    );
  }
}
