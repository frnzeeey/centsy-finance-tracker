import 'package:centsy_engine/centsy_engine.dart';

import '../data/goal_repository.dart';

/// One goal as the Goals screen shows it: the stored goal plus the
/// engine's figures for today (GoalCalculator).
final class GoalItem {
  const GoalItem(this.goal, this.progress);

  final GoalState goal;
  final GoalProgress progress;

  String get id => goal.id;
  String get name => goal.name;
  GoalStatus get status => goal.status;
  bool get linked => goal.mode == GoalMode.linkedAccount;
}

/// Every goal of the profile, by status, with the plan's goal limit.
final class GoalsViewModel {
  const GoalsViewModel({
    required this.active,
    required this.done,
    required this.archived,
    required this.freeLimit,
  });

  /// Oldest first (the order they were created).
  final List<GoalItem> active;

  /// Marked done (achieved).
  final List<GoalItem> done;
  final List<GoalItem> archived;

  /// Active goals the plan includes; null when unlimited (Pro).
  final int? freeLimit;

  bool get isEmpty => active.isEmpty && done.isEmpty && archived.isEmpty;

  /// More active goals than the plan includes (possible while limits are
  /// not enforced, FREEMIUM_STRATEGY §6).
  bool get overLimit => freeLimit != null && active.length > freeLimit!;
}

/// Builds the screen's view model from the stored goals (pure).
GoalsViewModel goalsViewModelOf(
  List<GoalState> goals, {
  required CalendarDate today,
  required int? freeLimit,
}) {
  const calc = GoalCalculator();
  List<GoalItem> withStatus(GoalStatus s) => [
    for (final g in goals)
      if (g.status == s)
        GoalItem(
          g,
          calc.progress(
            target: g.target,
            saved: g.saved,
            today: today,
            targetOn: g.targetOn,
          ),
        ),
  ];
  return GoalsViewModel(
    active: withStatus(GoalStatus.active),
    done: withStatus(GoalStatus.achieved),
    archived: withStatus(GoalStatus.archived),
    freeLimit: freeLimit,
  );
}
