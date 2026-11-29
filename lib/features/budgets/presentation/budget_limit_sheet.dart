import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../ledger/data/activity_query_repository.dart';
import '../../shared/presentation/providers.dart';
import '../../shared/presentation/view_models.dart';
import '../data/budget_repository.dart';

/// Sets a new limit (pick a category, then the amount) or changes or
/// removes [line]'s. Saving and removing offer undo.
Future<void> showBudgetLimitSheet(
  BuildContext context, {
  required BudgetsViewModel vm,
  BudgetLine? line,
}) => showCentsySheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (_) =>
      _LimitSheet(vm: vm, line: line, messenger: ScaffoldMessenger.of(context)),
);

class _LimitSheet extends ConsumerStatefulWidget {
  const _LimitSheet({required this.vm, required this.messenger, this.line});

  final BudgetsViewModel vm;
  final BudgetLine? line;

  /// The page's messenger: toasts outlive the sheet.
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_LimitSheet> createState() => _LimitSheetState();
}

class _LimitSheetState extends ConsumerState<_LimitSheet> {
  late String? _categoryId = widget.line?.categoryId;
  late Money? _limit = widget.line?.limit;
  var _busy = false;

  bool get _isEdit => widget.line != null;

  String _nameOf(String id, List<CategoryChoice> choices) =>
      widget.line?.category ??
      choices.where((c) => c.id == id).firstOrNull?.name ??
      'Category';

  Future<void> _save(List<CategoryChoice> choices) async {
    final category = _categoryId;
    final limit = _limit;
    if (category == null || limit == null || !limit.isPositive) return;
    setState(() => _busy = true);
    final repo = ref.read(budgetRepositoryProvider);
    final profile = ref.read(profileIdProvider);
    // Read now: undo runs after the sheet (and its ref) is gone.
    final today = ref.read(todayProvider);
    final name = _nameOf(category, choices);
    final amount = MoneyFormatter().format(limit);
    try {
      final previous = await repo.setLimit(
        profileId: profile,
        categoryId: category,
        limit: limit,
        today: today,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      showToastWith(
        widget.messenger,
        previous == null
            ? '$name: $amount a month'
            : '$name limit changed to $amount',
        tone: ToastTone.success,
        actionLabel: 'Undo',
        onAction: () => previous == null
            ? repo.removeLimit(profileId: profile, categoryId: category)
            : repo.setLimit(
                profileId: profile,
                categoryId: category,
                limit: previous,
                today: today,
              ),
      );
    } on BudgetValidationException catch (e) {
      _fail(switch (e.violation) {
        BudgetViolation.invalidLimit => 'Enter an amount above zero.',
        BudgetViolation.invalidCategory => "This category can't have a limit.",
        BudgetViolation.overlap =>
          '$name overlaps a category that already has a limit.',
      });
    } catch (_) {
      _fail("Couldn't save. Nothing was changed; try again.");
    }
  }

  Future<void> _remove() async {
    final line = widget.line!;
    setState(() => _busy = true);
    final repo = ref.read(budgetRepositoryProvider);
    final profile = ref.read(profileIdProvider);
    // Read now: undo runs after the sheet (and its ref) is gone.
    final today = ref.read(todayProvider);
    try {
      final removed = await repo.removeLimit(
        profileId: profile,
        categoryId: line.categoryId,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      showToastWith(
        widget.messenger,
        '${line.category} limit removed',
        actionLabel: removed == null ? null : 'Undo',
        onAction: removed == null
            ? null
            : () => repo.setLimit(
                profileId: profile,
                categoryId: line.categoryId,
                limit: removed,
                today: today,
              ),
      );
    } catch (_) {
      _fail("Couldn't remove. Nothing was changed; try again.");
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
    // Categories that already have a limit (other than the one being
    // edited) are not offered.
    final limited = {
      for (final l in widget.vm.lines)
        if (l.categoryId != widget.line?.categoryId) l.categoryId,
    };
    final choices = [
      for (final ch
          in ref.watch(categoryChoicesProvider(CategoryKind.expense)).value ??
              const <CategoryChoice>[])
        if (!limited.contains(ch.id)) ch,
    ];
    final selected = choices.where((ch) => ch.id == _categoryId).firstOrNull;
    final canSave =
        !_busy && _categoryId != null && (_limit?.isPositive ?? false);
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
                _isEdit ? '${widget.line!.category} limit' : 'New limit',
                style: t.titleMedium,
              ),
            ),
            const SizedBox(height: Space.md),
            if (!_isEdit) ...[
              Text('Category', style: t.labelMedium),
              const SizedBox(height: Space.sm),
              if (choices.isEmpty)
                Text(
                  'Every category already has a limit.',
                  style: t.bodyMedium?.copyWith(color: c.textSecondary),
                )
              else
                CategoryGrid(
                  children: [
                    for (final ch in choices)
                      CategoryTile(
                        icon: categoryIcon(ch.icon),
                        label: ch.name,
                        selected: ch.id == _categoryId,
                        onTap: () => setState(() => _categoryId = ch.id),
                      ),
                  ],
                ),
              const SizedBox(height: Space.lg),
            ],
            AmountInput(
              currency: widget.vm.currency,
              label: 'Monthly limit',
              plain: true,
              initialValue: widget.line?.limit,
              autofocus: _isEdit,
              onChanged: (m) => setState(() => _limit = m),
            ),
            const SizedBox(height: Space.xs),
            Text(switch (selected?.childNames ?? const <String>[]) {
              [] => 'Refunds reduce what counts as spent.',
              final kids =>
                'Includes ${kids.join(', ')}. Refunds reduce what counts '
                    'as spent.',
            }, style: t.bodySmall?.copyWith(color: c.textSecondary)),
            const SizedBox(height: Space.lg),
            Row(
              children: [
                if (_isEdit) ...[
                  TextButton(
                    onPressed: _busy ? null : _remove,
                    style: TextButton.styleFrom(foregroundColor: c.error),
                    child: const Text('Remove limit'),
                  ),
                  const SizedBox(width: Space.sm),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: canSave ? () => _save(choices) : null,
                    child: Text(_isEdit ? 'Save' : 'Set limit'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
