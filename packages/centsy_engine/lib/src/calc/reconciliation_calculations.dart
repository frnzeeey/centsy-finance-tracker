import '../ledger/ledger_enums.dart';
import '../money/money.dart';
import '../time/calendar_date.dart';

/// Where a reconciliation stands (M4.3, ADR-039).
enum ReconciliationStatus implements CodedEnum {
  /// Started: the user is ticking off entries against the statement.
  inProgress('in_progress'),

  /// Matched: its cleared entries are now `reconciled`.
  completed('completed');

  const ReconciliationStatus(this.code);
  @override
  final String code;
}

/// How a reconciliation compares with the statement, in display terms
/// (for a liability, amounts owed are positive).
///
/// The cleared balance is what the account held according to the entries
/// the user has checked against statements: everything reconciled before,
/// plus the entries cleared now (dated on or before the statement date).
/// The reconciliation can be completed when it equals the statement
/// balance; otherwise the difference can be posted as an adjustment the
/// user approves.
final class ReconciliationProgress {
  ReconciliationProgress({
    required this.statementOn,
    required this.statementBalance,
    required this.reconciledBalance,
    required this.clearedTotal,
    required this.unclearedTotal,
    required this.clearedCount,
    required this.unclearedCount,
  }) {
    final c = statementBalance.currency;
    if (reconciledBalance.currency != c ||
        clearedTotal.currency != c ||
        unclearedTotal.currency != c) {
      throw ArgumentError('reconciliation amounts must share one currency');
    }
    if (clearedCount < 0 || unclearedCount < 0) {
      throw ArgumentError('counts cannot be negative');
    }
  }

  final CalendarDate statementOn;

  /// What the statement says the account held at the end of [statementOn].
  final Money statementBalance;

  /// Entries reconciled before (at any earlier statement).
  final Money reconciledBalance;

  /// Entries cleared now, dated on or before [statementOn].
  final Money clearedTotal;

  /// Entries not yet cleared, dated on or before [statementOn].
  final Money unclearedTotal;
  final int clearedCount;
  final int unclearedCount;

  /// Reconciled plus cleared: what the checked entries add up to.
  Money get clearedBalance => reconciledBalance + clearedTotal;

  /// Statement minus cleared balance: zero when everything matches; the
  /// adjustment that would make it match otherwise.
  Money get difference => statementBalance - clearedBalance;

  bool get isBalanced => difference.isZero;

  /// What the account holds on the statement date by the ledger (cleared
  /// or not): for comparison with the statement.
  Money get ledgerBalance => clearedBalance + unclearedTotal;
}
