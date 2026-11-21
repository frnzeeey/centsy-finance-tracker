import '../ledger/ledger_enums.dart';
import '../money/money.dart';
import '../time/calendar_date.dart';
import 'budget_calculations.dart';

/// How a savings goal measures what is saved (FINANCIAL_ENGINE §8).
enum GoalMode implements CodedEnum {
  /// The balance of one asset account (recommended: always accurate).
  linkedAccount('linked_account'),

  /// Amounts the user sets aside by hand inside any account. Earmarks
  /// only: they never move money or touch the ledger.
  allocations('allocations');

  const GoalMode(this.code);
  @override
  final String code;
}

/// A goal's lifecycle. Only [active] goals count towards the free limit.
enum GoalStatus implements CodedEnum {
  active('active'),

  /// Marked done by the user (kept for the record).
  achieved('achieved'),
  archived('archived');

  const GoalStatus(this.code);
  @override
  final String code;
}

/// A goal's figures on one day.
final class GoalProgress {
  const GoalProgress({
    required this.target,
    required this.saved,
    required this.usedBasisPoints,
    required this.perMonthNeeded,
    required this.monthsLeft,
    required this.overdue,
  });

  final Money target;

  /// The linked account's balance, or the sum of set-aside amounts. Can be
  /// negative for an overdrawn linked account.
  final Money saved;

  /// saved ÷ target in basis points (10000 = 100 %), rounded down; 0 when
  /// nothing is saved. Display only.
  final int usedBasisPoints;

  /// Saving this much each month, from this month to the target date's
  /// month (both included), reaches the target; rounded up to the minor
  /// unit. Null without a target date, once reached, or when overdue.
  final Money? perMonthNeeded;

  /// Months from this month to the target date's month, both included;
  /// null without a target date or when overdue.
  final int? monthsLeft;

  /// The target date has passed and the goal is not reached.
  final bool overdue;

  bool get reached => saved >= target;

  /// Still to save; zero once reached.
  Money get remaining => reached ? Money.zero(target.currency) : target - saved;
}

/// Savings goal progress (FINANCIAL_ENGINE §6 `savingsProgress`): pure.
final class GoalCalculator {
  const GoalCalculator();

  GoalProgress progress({
    required Money target,
    required Money saved,
    required CalendarDate today,
    CalendarDate? targetOn,
  }) {
    if (!target.isPositive) {
      throw ArgumentError.value(target, 'target', 'must be positive');
    }
    if (saved.currency != target.currency) {
      throw CurrencyMismatchException(saved.currency, target.currency);
    }
    final reached = saved >= target;
    final bp = saved.isPositive
        ? BudgetCalculator.basisPoints(saved, target)
        : 0;
    final overdue = !reached && targetOn != null && targetOn.isBefore(today);
    int? months;
    Money? perMonth;
    if (targetOn != null && !overdue) {
      months =
          (targetOn.year - today.year) * 12 + targetOn.month - today.month + 1;
      if (!reached) {
        final left = (target - saved).minorUnits;
        perMonth = Money((left + months - 1) ~/ months, target.currency);
      }
    }
    return GoalProgress(
      target: target,
      saved: saved,
      usedBasisPoints: bp,
      perMonthNeeded: perMonth,
      monthsLeft: months,
      overdue: overdue,
    );
  }
}
