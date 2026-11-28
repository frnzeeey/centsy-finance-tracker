import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/goals/presentation/goals_view_model.dart';
import '../../features/recurring/presentation/recurring_view_model.dart';
import '../../features/shared/presentation/providers.dart';
import '../../features/shared/presentation/view_models.dart';
import '../data_providers.dart';
import '../destinations.dart';

/// One-line summaries for the phone's More sheet (redesign v2 D2): each
/// place says what it holds before the user opens it. Pure functions of
/// the screens' own view models, so the sheet and the screens never
/// disagree.
///
/// They hold counts and shares, never amounts: the sheet is glass (an
/// interaction layer; amounts belong on opaque surfaces, DESIGN_SYSTEM
/// §13) and opening navigation should not put balances on screen.

String _count(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : (many ?? '${one}s')}';

/// Card or loan payments due within this many days count as "due soon".
const dueSoonDays = 7;

/// "4 accounts · 1 payment due soon". Archived accounts do not count.
String accountsSummary(List<AccountSummary> accounts, CalendarDate today) {
  final open = accounts.where((a) => !a.isArchived).toList();
  if (open.isEmpty) return 'No accounts yet';
  final due = open.where((a) {
    final on = a.dueOn;
    if (on == null) return false;
    final days = today.daysUntil(on);
    return days >= 0 && days <= dueSoonDays;
  }).length;
  return [
    _count(open.length, 'account'),
    if (due > 0) '${_count(due, 'payment')} due soon',
  ].join(' · ');
}

/// "64% used this month", or "1 category over · 104% used".
String budgetsSummary(BudgetsViewModel month) {
  if (!month.hasBudget || month.beforeStart || !month.totalLimit.isPositive) {
    return 'No limits set';
  }
  final used = month.totalSpent.isPositive
      ? BudgetCalculator.basisPoints(month.totalSpent, month.totalLimit) ~/ 100
      : 0;
  final over = month.lines.where((l) => l.status == BudgetStatus.over).length;
  if (over == 0) return '$used% used this month';
  return '${_count(over, 'category', 'categories')} over · $used% used';
}

/// "2 active · 1 done".
String goalsSummary(GoalsViewModel goals) {
  if (goals.active.isEmpty && goals.done.isEmpty) return 'No goals yet';
  return [
    '${goals.active.length} active',
    if (goals.done.isNotEmpty) '${goals.done.length} done',
  ].join(' · ');
}

/// "1 due now · 3 coming up", or "4 coming up".
String recurringSummary(RecurringViewModel recurring) {
  if (recurring.activeCount == 0) {
    return recurring.paused.isEmpty
        ? 'Nothing scheduled'
        : '${recurring.paused.length} paused';
  }
  return [
    if (recurring.due.isNotEmpty) '${recurring.due.length} due now',
    if (recurring.upcoming.isNotEmpty) '${recurring.upcoming.length} coming up',
  ].join(' · ');
}

const settingsSummary = 'Security, backup, sync and more';

/// The summary line of one More place.
final moreSummaryProvider = FutureProvider.family<String, AppDestination>((
  ref,
  destination,
) async {
  final today = ref.watch(todayProvider);
  return switch (destination) {
    AppDestination.accounts => accountsSummary(
      await ref.watch(accountListProvider.future),
      today,
    ),
    AppDestination.budgets => budgetsSummary(
      await ref.watch(budgetMonthProvider((today.year, today.month)).future),
    ),
    AppDestination.goals => goalsSummary(
      await ref.watch(goalsViewModelProvider.future),
    ),
    AppDestination.recurring => recurringSummary(
      await ref.watch(recurringViewModelProvider.future),
    ),
    _ => settingsSummary,
  };
});
