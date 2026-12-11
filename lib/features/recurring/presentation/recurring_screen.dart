import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../entitlements/entitlement_service.dart';
import '../../entitlements/presentation/upgrade_sheet.dart';
import '../../shared/presentation/live_view_models.dart' show listItemOf;
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/widgets.dart';
import '../application/reminders.dart';
import '../data/recurring_repository.dart';
import 'recurring_form_screen.dart';
import 'recurring_view_model.dart';

String _typeLabel(TransactionType type) => switch (type) {
  TransactionType.income => 'Income',
  TransactionType.transfer => 'Transfer',
  _ => 'Expense',
};

MoneyRole _role(TransactionType type) => switch (type) {
  TransactionType.income => MoneyRole.income,
  TransactionType.expense => MoneyRole.expense,
  _ => MoneyRole.balance,
};

IconData _icon(RecurringTemplate t) => t.categoryIcon != null
    ? categoryIcon(t.categoryIcon)
    : t.type == TransactionType.transfer
    ? Symbols.swap_horiz_rounded
    : Symbols.event_repeat_rounded;

/// "BPI Savings" or "BPI Savings → GCash".
String _accountsText(RecurringTemplate t) => t.toAccountName == null
    ? t.accountName
    : '${t.accountName} → ${t.toAccountName}';

/// Shown when an account or the category of [t] was deleted.
const _needsFixText =
    'Its account or category was deleted. Edit it to choose another.';

/// Runs an undo from a toast; says so if it could not be done.
void _runUndo(
  ScaffoldMessengerState messenger,
  Future<void> Function() undo, {
  String failed = "Couldn't undo. Nothing was changed.",
}) {
  undo().catchError((Object _) {
    showToastWith(messenger, failed, tone: ToastTone.problem);
  });
}

void _problem(ScaffoldMessengerState messenger, Object error) {
  showToastWith(
    messenger,
    error is RecurringValidationException
        ? recurringViolationText(error.violation)
        : "Couldn't change it. Nothing was changed; try again.",
    tone: ToastTone.problem,
  );
}

/// Skips the next occurrence of [t] (nothing recorded), with undo.
Future<void> skipNextOccurrence(
  BuildContext context,
  WidgetRef ref,
  RecurringTemplate t,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final profile = ref.read(profileIdProvider);
  final due = t.nextDueOn!;
  try {
    final before = await ref
        .read(recurringServiceProvider)
        .skipNext(profile, t.id, dueOn: due);
    showToastWith(
      messenger,
      'Skipped ${t.name} for ${shortDate(due)}',
      actionLabel: 'Undo',
      onAction: () => _runUndo(
        messenger,
        () => ref.read(recurringRepositoryProvider).restore(profile, before),
      ),
    );
  } catch (e) {
    _problem(messenger, e);
  }
}

/// Recurring transactions: what is due, what comes next, and paused or
/// ended ones. Tap one for its details.
class RecurringScreen extends ConsumerWidget {
  const RecurringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vm = ref.watch(recurringViewModelProvider);
    final hasAny = !(vm.value?.isEmpty ?? true);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recurring'),
        actions: [
          if (hasAny)
            IconButton(
              onPressed: () => context.push(newRecurringPath),
              icon: const Icon(Symbols.add_rounded),
              tooltip: 'New recurring',
            ),
        ],
      ),
      body: PageBody(
        maxWidth: 840,
        child: vm.when(
          skipLoadingOnReload: true,
          data: _RecurringBody.new,
          loading: () => const SkeletonRows(count: 4),
          error: (_, _) => ErrorState(
            title: "Couldn't load your recurring transactions",
            message: 'Your data is safe. Try again.',
            onRetry: () => ref.invalidate(recurringTemplatesProvider),
          ),
        ),
      ),
    );
  }
}

class _RecurringBody extends ConsumerWidget {
  const _RecurringBody(this.vm);
  final RecurringViewModel vm;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    if (vm.isEmpty) {
      return EmptyState(
        icon: Symbols.event_repeat_rounded,
        title: 'Bills and income on repeat',
        message:
            'Add rent, subscriptions or your salary once. Centsy records '
            'them on schedule, or shows them as due for you to confirm. '
            '${vm.freeLimit == null ? '' : 'Free includes ${vm.freeLimit} active items.'}',
        action: FilledButton(
          onPressed: () => context.push(newRecurringPath),
          child: const Text('Add recurring'),
        ),
      );
    }
    Widget section(String title, List<RecurringTemplate> items) => Padding(
      padding: const EdgeInsets.only(top: Space.lg),
      child: ListGroup(
        title: title,
        dividerIndent: ListGroup.iconRowIndent,
        children: [for (final t in items) _TemplateRow(t, today: today)],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vm.freeLimit != null) _PlanCounter(vm),
        if (vm.due.isNotEmpty) section('Due', vm.due),
        if (vm.upcoming.isNotEmpty) section('Coming up', vm.upcoming),
        if (vm.paused.isNotEmpty) section('Paused', vm.paused),
        if (vm.ended.isNotEmpty) section('Ended', vm.ended),
      ],
    );
  }
}

/// "2 of 3 free recurring items", with what to do when the plan is full.
class _PlanCounter extends StatelessWidget {
  const _PlanCounter(this.vm);
  final RecurringViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final limit = vm.freeLimit!;
    final count = vm.activeCount;
    final note = vm.overLimit
        ? 'The free plan includes $limit active items. Extra ones keep '
              'working for now.'
        : count == limit
        ? 'Pause or delete one to free a slot.'
        : null;
    return MergeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Symbols.event_repeat_rounded,
            size: IconSizes.md,
            color: c.primary,
          ),
          const SizedBox(width: Space.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  vm.overLimit
                      ? '$count active recurring items'
                      : '$count of $limit free recurring items',
                  style: t.labelLarge,
                ),
                if (note != null)
                  Text(
                    note,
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

/// One template in two lines (redesign v2; it wrapped to four): the
/// name and amount, then where it stands (coloured when it waits for you
/// or needs a fix) with its account under the amount. The schedule is on its details. Due
/// ones offer Record and Skip under the text.
class _TemplateRow extends ConsumerWidget {
  const _TemplateRow(this.t, {required this.today});
  final RecurringTemplate t;
  final CalendarDate today;

  /// Where the text starts: the row's padding, the icon and the gap.
  static const _textStart = Space.sm + 40 + Space.md;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final text = Theme.of(context).textTheme;
    final due = needsAction(t, today);
    final broken = t.missingReference && t.active;
    final status = broken
        ? 'Needs a fix: its account or category was deleted'
        : nextDueText(t, today);
    final secondary = text.bodySmall?.copyWith(color: c.textSecondary);
    final row = Semantics(
      button: true,
      hint: 'Open details',
      child: InkWell(
        borderRadius: Radii.mdAll,
        onTap: () => context.go('/recurring/${t.id}'),
        child: Padding(
          padding: const EdgeInsets.all(Space.sm),
          child: Row(
            children: [
              CategoryIcon(_icon(t)),
              const SizedBox(width: Space.md),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // The amount goes under the name when it does not
                      // fit beside it (200 % text on a phone, M7.5).
                      TrailingRow(
                        leading: Ellipsizes(
                          child: Text(
                            t.name,
                            style: text.bodyLarge,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        trailing: MoneyText(
                          t.amount,
                          role: t.active ? _role(t.type) : MoneyRole.muted,
                        ),
                      ),
                      // The status has the room; the account sits under
                      // the amount and is what gets cut, never when it
                      // is due.
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              status,
                              maxLines: broken ? 2 : 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall?.copyWith(
                                color: broken
                                    ? c.error
                                    : due
                                    ? c.primary
                                    : c.textSecondary,
                                fontWeight: broken || due
                                    ? FontWeight.w600
                                    : null,
                              ),
                            ),
                          ),
                          if (!broken) ...[
                            const SizedBox(width: Space.sm),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: box.maxWidth * 0.4,
                              ),
                              child: Text(
                                _accountsText(t),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: secondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!due || t.missingReference) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: _textStart,
            bottom: Space.sm,
          ),
          child: Wrap(
            spacing: Space.sm,
            runSpacing: Space.xs,
            children: [
              FilledButton.tonal(
                onPressed: () => showRecordSheet(context, t),
                child: Text('Record', semanticsLabel: 'Record ${t.name}'),
              ),
              TextButton(
                onPressed: () => skipNextOccurrence(context, ref, t),
                child: Text('Skip', semanticsLabel: 'Skip ${t.name}'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One template: amount and schedule, record or skip the next one, its
/// details, the next dates and what it recorded.
class RecurringDetailScreen extends ConsumerWidget {
  const RecurringDetailScreen({required this.templateId, super.key});
  final String templateId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templates = ref.watch(recurringTemplatesProvider);
    final t = templates.value?.where((t) => t.id == templateId).firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: Text(t?.name ?? 'Recurring'),
        actions: [
          if (t != null) ...[
            IconButton(
              onPressed: () => context.push('/recurring/${t.id}/edit'),
              icon: const Icon(Symbols.edit_rounded),
              tooltip: 'Edit',
            ),
            _TemplateMenu(t),
          ],
        ],
      ),
      body: PageBody(
        maxWidth: 720,
        child: switch ((templates, t)) {
          (AsyncData(), final RecurringTemplate t) => _Detail(t),
          (AsyncData(), null) => const EmptyState(
            icon: Symbols.event_repeat_rounded,
            title: 'Not found',
            message: 'It may have been deleted.',
          ),
          (AsyncError(), _) => ErrorState(
            title: "Couldn't load it",
            message: 'Your data is safe. Try again.',
            onRetry: () => ref.invalidate(recurringTemplatesProvider),
          ),
          _ => const SkeletonRows(count: 3),
        },
      ),
    );
  }
}

enum _MenuAction { pause, resume, delete }

class _TemplateMenu extends ConsumerWidget {
  const _TemplateMenu(this.t);
  final RecurringTemplate t;

  Future<void> _act(
    BuildContext context,
    WidgetRef ref,
    _MenuAction action,
  ) async {
    final repo = ref.read(recurringRepositoryProvider);
    final profile = ref.read(profileIdProvider);
    final freeLimit = ref
        .read(entitlementServiceProvider)
        .limit(Feature.activeRecurring);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final RecurringTemplate before;
      final String message;
      if (action == _MenuAction.delete) {
        before = await repo.delete(profile, t.id);
        if (context.mounted) context.go('/recurring');
        message = '${t.name} deleted. What it recorded stays.';
      } else {
        before = await repo.setPaused(
          profile,
          t.id,
          paused: action == _MenuAction.pause,
          today: ref.read(todayProvider),
        );
        message = action == _MenuAction.pause
            ? '${t.name} paused'
            : '${t.name} resumed';
      }
      showToastWith(
        messenger,
        message,
        actionLabel: 'Undo',
        onAction: () => _runUndo(
          messenger,
          () => repo.restore(profile, before),
          failed: freeLimit == null
              ? "Couldn't undo. Nothing was changed."
              : "Couldn't undo. ${recurringViolationText(RecurringViolation.limitReached, freeLimit: freeLimit)}",
        ),
      );
    } on RecurringValidationException catch (e) {
      final text = recurringViolationText(e.violation, freeLimit: freeLimit);
      if (e.violation == RecurringViolation.limitReached && context.mounted) {
        await showUpgradeSheet(context, reason: text); // M6.5
        return;
      }
      showToastWith(messenger, text, tone: ToastTone.problem);
    } catch (e) {
      _problem(messenger, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      PopupMenuButton<_MenuAction>(
        tooltip: 'More actions',
        icon: const Icon(Symbols.more_vert_rounded),
        onSelected: (a) => _act(context, ref, a),
        itemBuilder: (_) => [
          if (t.isPaused)
            const PopupMenuItem(
              value: _MenuAction.resume,
              child: Text('Resume'),
            )
          else if (!t.ended)
            const PopupMenuItem(value: _MenuAction.pause, child: Text('Pause')),
          const PopupMenuItem(value: _MenuAction.delete, child: Text('Delete')),
        ],
      );
}

class _Detail extends ConsumerWidget {
  const _Detail(this.t);
  final RecurringTemplate t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final text = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    final input = t.input;
    final next = t.nextDueOn;
    final transfer = t.type == TransactionType.transfer;
    final due = needsAction(t, today);
    // The type and what it is for above the hero, like an account's;
    // the amount is the hero, with the schedule and when it is next due.
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: Space.xs,
            bottom: Space.md,
          ),
          child: Row(
            children: [
              CategoryIcon(_icon(t), size: 32),
              const SizedBox(width: Space.sm),
              Expanded(
                child: Text(
                  [
                    _typeLabel(t.type),
                    if (transfer) _accountsText(t) else ?t.categoryName,
                  ].join(' · '),
                  style: text.labelLarge?.copyWith(color: c.textSecondary),
                ),
              ),
            ],
          ),
        ),
        HeroStage(
          label: 'Each time',
          amount: t.amount,
          role: t.active ? _role(t.type) : MoneyRole.muted,
          caption: scheduleText(input.rule, input.startsOn),
          footer: Text(
            nextDueText(t, today),
            style: text.bodyMedium?.copyWith(
              color: due ? c.primary : c.textSecondary,
              fontWeight: due ? FontWeight.w600 : null,
            ),
          ),
        ),
      ],
    );
    Widget fact(String label, String value) => MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.all(Space.md),
        // Values line up on the right, short or wrapped; under the label
        // when a word of theirs would not fit beside it ("When you con /
        // firm" at 200 % text on a narrow phone, M7.5).
        child: TrailingRow(
          wrapsTrailing: true,
          gap: Space.lg,
          leading: Text(
            label,
            style: text.bodyMedium?.copyWith(color: c.textSecondary),
          ),
          trailing: Text(
            value,
            style: text.bodyMedium,
            textAlign: TextAlign.end,
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        const SizedBox(height: Space.lg),
        if (t.missingReference && t.active) ...[
          ObjectSurface(
            color: tintContainer(c, c.error),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Symbols.error_rounded, color: c.error),
                const SizedBox(width: Space.md),
                Expanded(child: Text(_needsFixText, style: text.bodyMedium)),
              ],
            ),
          ),
          const SizedBox(height: Space.lg),
        ],
        if (t.active && !t.missingReference) ...[
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => showRecordSheet(context, t),
                  icon: const Icon(Symbols.check_rounded),
                  // Half a phone wide: smaller rather than broken inside
                  // the word ("Recor / d" at 200 % text, M7.5).
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      next!.isAfter(today) ? 'Record early' : 'Record',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => skipNextOccurrence(context, ref, t),
                  icon: const Icon(Symbols.skip_next_rounded),
                  label: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Skip'),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.lg),
        ],
        ListGroup(
          title: 'Details',
          children: [
            fact('Type', _typeLabel(t.type)),
            if (transfer) ...[
              fact('From', t.accountName),
              fact('To', t.toAccountName ?? '—'),
            ] else ...[
              fact('Category', t.categoryName ?? '—'),
              fact(
                t.type == TransactionType.income ? 'Into' : 'Paid from',
                t.accountName,
              ),
            ],
            if (input.payee != null) fact('Payee', input.payee!),
            fact(
              'Records',
              input.autoPost
                  ? 'Automatically on the due date'
                  : 'When you confirm',
            ),
            fact('Reminder', reminderLabel(input.remindDaysBefore)),
            fact('Started', longDate(input.startsOn)),
            fact(
              'Ends',
              input.endsOn == null ? 'Never' : longDate(input.endsOn!),
            ),
            if (input.memo != null) fact('Note', input.memo!),
          ],
        ),
        if (t.active) ...[
          const SizedBox(height: Space.lg),
          ListGroup(
            title: 'Next dates',
            children: [
              for (final d in t.schedule.upcoming(next!, count: 5))
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.md,
                    vertical: Space.sm + Space.xs,
                  ),
                  child: Text(_nextDateText(d, today), style: text.bodyMedium),
                ),
            ],
          ),
        ],
        const SizedBox(height: Space.lg),
        _History(t),
      ],
    );
  }
}

/// Transactions the template recorded, newest first, as one list group.
class _History extends ConsumerWidget {
  const _History(this.t);
  final RecurringTemplate t;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.centsy;
    final text = Theme.of(context).textTheme;
    final history = ref.watch(recurringHistoryProvider(t.id)).value;
    Widget padded(Widget child) =>
        Padding(padding: const EdgeInsets.all(Space.md), child: child);
    return ListGroup(
      title: 'Recorded',
      dividerIndent: ListGroup.iconRowIndent,
      children: switch (history) {
        null => [padded(const SkeletonRows(count: 2))],
        [] => [
          padded(
            Text(
              'Nothing recorded yet.',
              style: text.bodyMedium?.copyWith(color: c.textSecondary),
            ),
          ),
        ],
        final rows => [
          for (final a in rows)
            TransactionRow(
              item: listItemOf(a),
              onTap: () => context.go('/transactions?selected=${a.id}'),
            ),
        ],
      },
    );
  }
}

/// Records the next occurrence of [t]: amount and date can differ from
/// the template's. Offers undo.
Future<void> showRecordSheet(BuildContext context, RecurringTemplate t) =>
    showCentsySheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _RecordSheet(template: t, messenger: ScaffoldMessenger.of(context)),
    );

class _RecordSheet extends ConsumerStatefulWidget {
  const _RecordSheet({required this.template, required this.messenger});
  final RecurringTemplate template;
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_RecordSheet> createState() => _RecordSheetState();
}

class _RecordSheetState extends ConsumerState<_RecordSheet> {
  late Money? _amount = widget.template.amount;
  late CalendarDate _date = _defaultDate;
  var _busy = false;

  CalendarDate get _due => widget.template.nextDueOn!;

  /// The due date, or today when it is due later (recording early).
  CalendarDate get _defaultDate {
    final today = ref.read(todayProvider);
    return _due.isAfter(today) ? today : _due;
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

  Future<void> _record() async {
    final amount = _amount;
    if (amount == null || !amount.isPositive) return;
    setState(() => _busy = true);
    final service = ref.read(recurringServiceProvider);
    final profile = ref.read(profileIdProvider);
    final t = widget.template;
    try {
      final recorded = await service.recordNext(
        profile,
        t.id,
        dueOn: _due,
        today: ref.read(todayProvider),
        occurredOn: _date,
        amount: amount,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      showToastWith(
        widget.messenger,
        '${t.name} recorded',
        tone: ToastTone.success,
        actionLabel: 'Undo',
        onAction: () => _runUndo(
          widget.messenger,
          () => service.undoRecord(profile, recorded),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _problem(widget.messenger, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final text = Theme.of(context).textTheme;
    final today = ref.watch(todayProvider);
    final t = widget.template;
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
              child: Text('Record ${t.name}', style: text.titleMedium),
            ),
            Text(
              'Due ${longDate(_due)} · ${_accountsText(t)}',
              style: text.bodySmall?.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: Space.md),
            AmountInput(
              currency: t.amount.currency,
              label: 'Amount',
              initialValue: t.amount,
              plain: true,
              onChanged: (m) => setState(() => _amount = m),
            ),
            const SizedBox(height: Space.xs),
            Text(
              'Change it if this one differs, e.g. a bill that varies. The '
              'next ones stay at ${MoneyFormatter().format(t.amount)}.',
              style: text.bodySmall?.copyWith(color: c.textSecondary),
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
                tooltip: 'Date recorded',
                onPressed: _pickDate,
              ),
            ),
            const SizedBox(height: Space.lg),
            FilledButton(
              onPressed: !_busy && (_amount?.isPositive ?? false)
                  ? _record
                  : null,
              child: const Text('Record'),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Sun, Dec 20 · in 29 days"; "Yesterday" and the like alone, since the
/// label already says when.
String _nextDateText(CalendarDate d, CalendarDate today) {
  final label = dayLabel(d, today);
  final relative = relativeDays(d, today);
  return label.toLowerCase() == relative ? label : '$label · $relative';
}
