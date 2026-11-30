import 'dart:async';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../goals/presentation/goal_sheets.dart' show runUndo;
import '../../ledger/data/activity_query_repository.dart';
import '../../shared/presentation/widgets.dart';
import '../data/reconciliation_repository.dart';
import 'reconcile_providers.dart';
import 'reconcile_view_model.dart';

/// Where account [accountId] is reconciled.
String reconcilePath(String accountId) => '/accounts/$accountId/reconcile';

/// Checking an account against a statement (M4.3b, ADR-039): enter the
/// statement's date and closing balance, tick off the transactions it
/// shows until the totals match, then finish; the ticked transactions are
/// then locked as reconciled. A difference can be settled with a balance
/// adjustment the user approves.
class ReconcileScreen extends ConsumerWidget {
  const ReconcileScreen({required this.accountId, super.key});

  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      // The previous value stays on screen while it reloads after a tick.
      switch (ref.watch(reconcileViewProvider(accountId))) {
        AsyncValue(value: final vm?) => _Reconcile(vm),
        AsyncValue(hasValue: true) => Scaffold(
          appBar: AppBar(title: const Text('Reconcile')),
          body: const Center(
            child: EmptyState(
              icon: Symbols.help_rounded,
              title: 'Account not found',
              message: 'It may have been deleted.',
            ),
          ),
        ),
        AsyncValue(hasError: true) => Scaffold(
          appBar: AppBar(title: const Text('Reconcile')),
          body: Center(
            child: ErrorState(
              title: "Couldn't load this reconciliation",
              message: 'Your data is safe. Try again.',
              onRetry: () =>
                  ref.invalidate(accountReconciliationProvider(accountId)),
            ),
          ),
        ),
        _ => Scaffold(
          appBar: AppBar(title: const Text('Reconcile')),
          body: const PageBody(child: SkeletonRows()),
        ),
      };
}

class _Reconcile extends ConsumerWidget {
  const _Reconcile(this.vm);
  final ReconcileViewModel vm;

  Future<void> _stop(BuildContext context, WidgetRef ref) async {
    final open = vm.open!;
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (d) => GlassDialog(
        title: 'Stop reconciling?',
        message:
            'Nothing is locked. Ticked transactions stay ticked, so you can '
            'pick up where you left off next time.',
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Keep going'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Stop'),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false) || !context.mounted) return;
    try {
      await ref
          .read(reconciliationServiceProvider)
          .cancel(ref.read(profileIdProvider), open.id);
      if (!context.mounted) return;
      showToast(context, 'Reconciliation stopped');
    } on ReconciliationException catch (e) {
      if (!context.mounted) return;
      showToast(
        context,
        reconciliationViolationText(e.violation),
        tone: ToastTone.problem,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = vm.open;
    return Scaffold(
      appBar: AppBar(
        title: Text('Reconcile ${vm.account.row.name}'),
        actions: [
          if (open != null)
            PopupMenuButton<String>(
              tooltip: 'Reconciliation actions',
              icon: const Icon(Symbols.more_vert_rounded),
              onSelected: (_) => _stop(context, ref),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'stop', child: Text('Stop reconciling')),
              ],
            ),
        ],
      ),
      body: open == null ? _StartBody(vm) : _ProgressBody(vm),
    );
  }
}

/// No reconciliation in progress: what it is, the last one (with undo)
/// and the statement form to start one.
class _StartBody extends ConsumerWidget {
  const _StartBody(this.vm);
  final ReconcileViewModel vm;

  Future<void> _undoLast(
    BuildContext context,
    WidgetRef ref,
    Reconciliation last,
  ) async {
    final confirmed = await showGlassDialog<bool>(
      context: context,
      builder: (d) => GlassDialog(
        title: 'Undo the reconciliation of ${longDate(last.statementOn)}?',
        message:
            'Its transactions are unlocked and stay ticked, and the '
            'reconciliation is in progress again, so you can correct and '
            'finish it.',
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Undo it'),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false) || !context.mounted) return;
    try {
      await ref
          .read(reconciliationServiceProvider)
          .undo(ref.read(profileIdProvider), last.id);
    } on ReconciliationException catch (e) {
      if (!context.mounted) return;
      showToast(
        context,
        reconciliationViolationText(e.violation),
        tone: ToastTone.problem,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = context.centsy;
    final last = vm.state.last;
    return PageBody(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Check this account against a statement from your bank or '
                'card. Tick off each transaction the statement shows; when '
                'the totals match, they are locked as reconciled.',
                style: t.bodyMedium?.copyWith(color: c.textSecondary),
              ),
              if (last != null) ...[
                const SizedBox(height: Space.lg),
                ListGroup(
                  title: 'Last reconciled',
                  trailing: TextButton(
                    onPressed: () => _undoLast(context, ref, last),
                    child: const Text('Undo'),
                  ),
                  children: [
                    MergeSemantics(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.sm,
                          vertical: Space.md,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Statement of ${longDate(last.statementOn)}',
                                style: t.bodyMedium?.copyWith(
                                  color: c.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: Space.md),
                            MoneyText(last.statementBalance),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: Space.xl),
              // On the canvas like Add's form: the statement's amount is
              // the large figure (redesign v2 D6).
              const SectionHeader(title: 'New statement'),
              StatementForm(account: vm.account, last: last),
            ],
          ),
        ),
      ),
    );
  }
}

/// The statement's date and closing balance: starts a reconciliation, or
/// corrects the one in progress ([existing]).
class StatementForm extends ConsumerStatefulWidget {
  const StatementForm({
    required this.account,
    this.existing,
    this.last,
    this.onSaved,
    super.key,
  });

  final AccountState account;
  final Reconciliation? existing;

  /// The latest finished reconciliation: the statement can't be before it.
  final Reconciliation? last;
  final VoidCallback? onSaved;

  @override
  ConsumerState<StatementForm> createState() => _StatementFormState();
}

class _StatementFormState extends ConsumerState<StatementForm> {
  late CalendarDate _date =
      widget.existing?.statementOn ?? ref.read(todayProvider);
  late Money? _amount = widget.existing?.statementBalance.abs;
  late bool _belowZero = widget.existing?.statementBalance.isNegative ?? false;
  var _busy = false;

  Future<void> _pickDate() async {
    final today = ref.read(todayProvider);
    final first = widget.last?.statementOn ?? CalendarDate(2000, 1, 1);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_date.year, _date.month, _date.day),
      firstDate: DateTime(first.year, first.month, first.day),
      lastDate: DateTime(today.year, today.month, today.day),
      helpText: 'Statement date',
    );
    if (picked == null) return;
    setState(() => _date = CalendarDate(picked.year, picked.month, picked.day));
  }

  Future<void> _submit() async {
    final amount = _amount;
    if (_busy || amount == null) return;
    setState(() => _busy = true);
    final service = ref.read(reconciliationServiceProvider);
    final profile = ref.read(profileIdProvider);
    final balance = statementBalanceOf(amount, belowZero: _belowZero);
    try {
      final existing = widget.existing;
      if (existing == null) {
        await service.start(
          profile,
          accountId: widget.account.id,
          statementOn: _date,
          statementBalance: balance,
          today: ref.read(todayProvider),
        );
      } else {
        await service.updateStatement(
          profile,
          existing.id,
          statementOn: _date,
          statementBalance: balance,
          today: ref.read(todayProvider),
        );
      }
      if (!mounted) return;
      setState(() => _busy = false);
      widget.onSaved?.call();
    } on ReconciliationException catch (e) {
      _fail(reconciliationViolationText(e.violation));
    } catch (_) {
      _fail("Couldn't save. Nothing was changed; try again.");
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() => _busy = false);
    showToast(context, message, tone: ToastTone.problem);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.account;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Statement date', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: Space.xs),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _pickDate,
            icon: const Icon(Symbols.calendar_today_rounded),
            label: Text(longDate(_date)),
          ),
        ),
        const SizedBox(height: Space.lg),
        AmountInput(
          currency: a.currency,
          label: a.isLiability
              ? 'Amount owed on the statement'
              : 'Closing balance on the statement',
          plain: true,
          initialValue: _amount,
          onChanged: (m) => setState(() => _amount = m),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(belowZeroLabel(isLiability: a.isLiability)),
          value: _belowZero,
          onChanged: _busy ? null : (v) => setState(() => _belowZero = v),
        ),
        const SizedBox(height: Space.md),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: FilledButton(
            onPressed: _busy || _amount == null ? null : _submit,
            child: Text(widget.existing == null ? 'Start' : 'Save'),
          ),
        ),
      ],
    );
  }
}

/// A reconciliation in progress: the figures, and the transactions to
/// tick off.
class _ProgressBody extends ConsumerStatefulWidget {
  const _ProgressBody(this.vm);
  final ReconcileViewModel vm;

  @override
  ConsumerState<_ProgressBody> createState() => _ProgressBodyState();
}

class _ProgressBodyState extends ConsumerState<_ProgressBody> {
  /// Ticks shown before the database confirms them, by entry id.
  final _pending = <String, bool>{};
  var _finishing = false;

  /// How many items are built (M7.3): a first reconciliation of an account
  /// held for years lists thousands. "Tick all" and the figures still
  /// cover every item.
  var _shown = reconcilePageSize;

  @override
  void didUpdateWidget(_ProgressBody old) {
    super.didUpdateWidget(old);
    // Drop the ticks the data now shows (or that no longer apply).
    final now = {for (final i in widget.vm.items) i.entryId: i.cleared};
    _pending.removeWhere((id, v) => now[id] == null || now[id] == v);
  }

  Future<void> _tick(Iterable<String> entryIds, {required bool cleared}) async {
    final ids = entryIds.toList();
    if (ids.isEmpty) return;
    setState(() {
      for (final id in ids) {
        _pending[id] = cleared;
      }
    });
    try {
      await ref
          .read(reconciliationServiceProvider)
          .setCleared(
            ref.read(profileIdProvider),
            widget.vm.open!.id,
            ids,
            cleared: cleared,
          );
    } catch (e) {
      if (!mounted) return;
      setState(() => ids.forEach(_pending.remove));
      showToast(
        context,
        e is ReconciliationException
            ? reconciliationViolationText(e.violation)
            : "Couldn't save the tick. Try again.",
        tone: ToastTone.problem,
      );
    }
  }

  Future<void> _editStatement() => showCentsySheet<void>(
    context: context,
    // Opaque: it holds an amount (glass never sits behind figures).
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          Space.lg,
          0,
          Space.lg,
          Space.lg + MediaQuery.viewInsetsOf(sheet).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Edit statement',
                style: Theme.of(sheet).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: Space.md),
            StatementForm(
              account: widget.vm.account,
              existing: widget.vm.open,
              last: widget.vm.state.last,
              onSaved: () => Navigator.of(sheet).pop(),
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _finish() async {
    final vm = widget.vm;
    final open = vm.open!;
    final p = vm.progress!;
    if (_finishing || _pending.isNotEmpty) return;
    var adjust = false;
    if (!p.isBalanced) {
      final confirmed = await showGlassDialog<bool>(
        context: context,
        builder: (d) => GlassDialog(
          title: 'Finish with an adjustment?',
          message: adjustmentMessage(p),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('Keep checking'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(d, true),
              child: const Text('Record adjustment'),
            ),
          ],
        ),
      );
      if (!(confirmed ?? false) || !mounted) return;
      adjust = true;
    }
    setState(() => _finishing = true);
    final service = ref.read(reconciliationServiceProvider);
    final ledger = ref.read(ledgerServiceProvider);
    final profile = ref.read(profileIdProvider);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final adjustment = await service.complete(
        profile,
        open.id,
        adjust: adjust,
      );
      showToastWith(
        messenger,
        adjustment == null
            ? 'Reconciled to ${longDate(open.statementOn)}'
            : 'Reconciled to ${longDate(open.statementOn)} with an '
                  'adjustment of ${MoneyFormatter().format(p.difference)}',
        tone: ToastTone.success,
        actionLabel: 'Undo',
        onAction: () => runUndo(messenger, () async {
          await service.undo(profile, open.id);
          if (adjustment != null) await ledger.delete(profile, adjustment);
        }),
      );
      unawaited(navigator.maybePop());
    } on ReconciliationException catch (e) {
      _fail(reconciliationViolationText(e.violation));
    } catch (_) {
      _fail("Couldn't finish. Nothing was locked; try again.");
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() => _finishing = false);
    showToast(context, message, tone: ToastTone.problem);
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.vm;
    final p = vm.progress!;
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    bool shown(ReconcileItem i) => _pending[i.entryId] ?? i.cleared;
    final allTicked = vm.items.isNotEmpty && vm.items.every(shown);

    // The page's one figure (redesign v2 D6): the difference left to
    // match, with the two totals it compares under it.
    final hero = HeroStage(
      label: 'Difference',
      amount: p.difference,
      role: p.isBalanced ? MoneyRole.balance : MoneyRole.problem,
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StatGroup(
            items: [
              StatItem(
                vm.isLiability ? 'Owed on the statement' : 'Statement balance',
                p.statementBalance,
              ),
              StatItem('Ticked total', p.clearedBalance),
            ],
          ),
          const SizedBox(height: Space.md),
          Semantics(
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  p.isBalanced
                      ? Symbols.check_circle_rounded
                      : Symbols.info_rounded,
                  size: IconSizes.sm,
                  color: p.isBalanced ? c.success : c.textSecondary,
                ),
                const SizedBox(width: Space.xs),
                Expanded(
                  child: Text(
                    differenceText(p, isLiability: vm.isLiability),
                    style: t.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.xs),
          Text(
            [
              tickedText(p),
              if (!p.reconciledBalance.isZero)
                'includes ${MoneyFormatter().format(p.reconciledBalance)} '
                    'reconciled before',
            ].join(' · '),
            style: t.bodySmall?.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );

    // The statement named over the figure; Finish on the canvas below it.
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Statement of ${longDate(p.statementOn)}',
          trailing: TextButton(
            onPressed: _finishing ? null : _editStatement,
            child: const Text('Edit'),
          ),
        ),
        hero,
        const SizedBox(height: Space.md),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: FilledButton.icon(
            onPressed: _finishing || _pending.isNotEmpty ? null : _finish,
            icon: const Icon(Symbols.lock_rounded),
            label: const Text('Finish'),
          ),
        ),
      ],
    );

    // The transactions to tick off, as one list group.
    final group = ListGroup(
      title: 'Transactions up to ${shortDate(p.statementOn)}',
      trailing: vm.items.isEmpty
          ? null
          : TextButton(
              onPressed: _finishing
                  ? null
                  : () => allTicked
                        ? _tick(vm.ticked, cleared: false)
                        : _tick(vm.unticked, cleared: true),
              child: Text(allTicked ? 'Untick all' : 'Tick all'),
            ),
      // Under the titles, past the checkbox.
      dividerIndent: Space.sm + Space.sm + 48,
      children: vm.items.isEmpty
          ? const [
              Padding(
                padding: EdgeInsets.symmetric(vertical: Space.lg),
                child: EmptyState(
                  icon: Symbols.receipt_long_rounded,
                  title: 'Nothing to tick off',
                  message:
                      'Every transaction up to the statement date is already '
                      'reconciled.',
                ),
              ),
            ]
          : [
              for (final i in vm.items.take(_shown))
                CheckboxListTile(
                  key: ValueKey(i.entryId),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: Space.sm,
                  ),
                  value: shown(i),
                  onChanged: _finishing
                      ? null
                      : (v) => _tick([i.entryId], cleared: v ?? false),
                  title: Text(
                    reconcileItemLabel(i),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(reconcileItemCaption(i)),
                  secondary: MoneyText(i.amount, size: MoneySize.small),
                ),
            ],
    );

    final list = vm.items.length > _shown
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              group,
              const SizedBox(height: Space.sm),
              Center(
                child: TextButton.icon(
                  onPressed: () => setState(() => _shown += reconcilePageSize),
                  icon: const Icon(Symbols.expand_more_rounded),
                  label: const Text('Show more transactions'),
                ),
              ),
            ],
          )
        : group;

    return PageBody(
      child: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth < 900) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                summary,
                const SizedBox(height: Space.xl),
                list,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: summary),
              const SizedBox(width: Space.xl),
              Expanded(flex: 3, child: list),
            ],
          );
        },
      ),
    );
  }
}

/// Items built per step on the reconcile screen.
const reconcilePageSize = 150;
