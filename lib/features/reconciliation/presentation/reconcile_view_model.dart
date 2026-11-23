import 'package:centsy_engine/centsy_engine.dart';

import '../../ledger/data/activity_query_repository.dart';
import '../../shared/presentation/widgets.dart';
import '../data/reconciliation_repository.dart';

/// What the reconciliation screens show (M4.3b, ADR-039). Pure functions:
/// every rule here is unit-tested (reconcile_view_model_test).

/// What to tell the user when a reconciliation request is refused.
String reconciliationViolationText(ReconciliationViolation v) => switch (v) {
  ReconciliationViolation.notFound =>
    'This reconciliation no longer exists. It may have been finished or '
        'stopped elsewhere.',
  ReconciliationViolation.accountNotFound => 'This account no longer exists.',
  ReconciliationViolation.alreadyOpen =>
    'A reconciliation of this account is already in progress.',
  ReconciliationViolation.futureStatement =>
    "The statement date can't be after today.",
  ReconciliationViolation.beforeLastStatement =>
    "The statement date can't be before the last reconciled statement.",
  ReconciliationViolation.currencyMismatch =>
    "The statement balance must be in the account's currency.",
  ReconciliationViolation.notOpen =>
    'This reconciliation is already finished or stopped.',
  ReconciliationViolation.notCompleted =>
    'Only a finished reconciliation can be undone.',
  ReconciliationViolation.notBalanced =>
    "The ticked transactions don't match the statement yet.",
};

/// An account's reconciliations: the one in progress and the latest
/// finished one (either may be missing).
final class AccountReconciliation {
  const AccountReconciliation({this.open, this.last});

  final Reconciliation? open;
  final Reconciliation? last;
}

/// The line under an account's actions: "Reconciling to the statement of
/// Oct 31, 2026", "Last reconciled: statement of Oct 31, 2026", or null
/// when the account was never reconciled.
String? reconcileCaption(AccountReconciliation r) {
  if (r.open case final open?) {
    return 'Reconciling to the statement of ${longDate(open.statementOn)}';
  }
  if (r.last case final last?) {
    return 'Last reconciled: statement of ${longDate(last.statementOn)}';
  }
  return null;
}

/// The label of the account page's Reconcile button.
String reconcileButtonLabel(AccountReconciliation r) =>
    r.open == null ? 'Reconcile' : 'Continue reconciling';

/// How a statement balance typed as a positive amount is stored: negative
/// when [belowZero] (an overdrawn account, or a card in credit).
Money statementBalanceOf(Money typed, {required bool belowZero}) =>
    belowZero ? -typed.abs : typed.abs;

/// The switch under the statement balance, which makes it negative.
String belowZeroLabel({required bool isLiability}) => isLiability
    ? 'The statement shows a credit (you paid more than you owed)'
    : 'The statement shows a negative balance (overdrawn)';

/// What a transaction to tick off is called: its payee, else its note,
/// else what kind of transaction it is.
String reconcileItemLabel(ReconcileItem item) {
  final payee = item.payee?.trim();
  if (payee != null && payee.isNotEmpty) return payee;
  final memo = item.memo?.trim();
  if (memo != null && memo.isNotEmpty) return memo;
  return transactionTypeLabel(item.type);
}

/// The line under a transaction to tick off: "Nov 14 · Expense", or only
/// the date when the type is already its name.
String reconcileItemCaption(ReconcileItem item) {
  final type = transactionTypeLabel(item.type);
  final date = shortDate(item.occurredOn);
  return reconcileItemLabel(item) == type ? date : '$date · $type';
}

/// A transaction type in words.
String transactionTypeLabel(TransactionType t) => switch (t) {
  TransactionType.income => 'Income',
  TransactionType.expense => 'Expense',
  TransactionType.transfer => 'Transfer',
  TransactionType.refund => 'Refund',
  TransactionType.adjustment => 'Balance adjustment',
  TransactionType.openingBalance => 'Opening balance',
  TransactionType.cardPayment => 'Card payment',
  TransactionType.debtLend => 'Lent',
  TransactionType.debtCollect => 'Debt received',
  TransactionType.debtBorrow => 'Borrowed',
  TransactionType.debtRepay => 'Debt paid back',
  TransactionType.fx => 'Currency exchange',
};

/// Where the ticking stands: "Matches the statement", or how far apart
/// the two are, in words a person can act on.
String differenceText(ReconciliationProgress p, {required bool isLiability}) {
  if (p.isBalanced) return 'Matches the statement';
  final f = MoneyFormatter();
  final gap = f.format(p.difference.abs);
  // Statement above the ticked total: something on the statement is not
  // ticked (or not recorded); below: something ticked is not on it.
  final more = p.difference.isPositive;
  final higher = isLiability ? 'owes more' : 'holds more';
  final lower = isLiability ? 'owes less' : 'holds less';
  return 'The statement says the account ${more ? higher : lower} by $gap '
      'than the ticked transactions';
}

/// "3 of 12 ticked".
String tickedText(ReconciliationProgress p) =>
    '${p.clearedCount} of ${p.clearedCount + p.unclearedCount} ticked';

/// The confirmation shown when finishing with a difference.
String adjustmentMessage(ReconciliationProgress p) {
  final f = MoneyFormatter();
  return 'Centsy will record a balance adjustment of '
      '${f.format(p.difference)} on ${longDate(p.statementOn)}, so the '
      'account matches the statement. It is not counted as income or '
      'spending.\n\nCheck for missing or duplicate transactions first: an '
      'adjustment hides them.';
}

/// The reconcile screen: the account, its reconciliations and, while one
/// is in progress, the transactions to tick off and the figures.
final class ReconcileViewModel {
  const ReconcileViewModel({
    required this.account,
    required this.state,
    this.items = const [],
    this.progress,
  });

  final AccountState account;
  final AccountReconciliation state;

  /// Not reconciled yet, dated on or before the statement, oldest first
  /// (empty when none is in progress).
  final List<ReconcileItem> items;

  /// Null when none is in progress.
  final ReconciliationProgress? progress;

  Reconciliation? get open => state.open;
  bool get isLiability => account.isLiability;

  /// Entry ids of the items not ticked yet ("Tick all").
  List<String> get unticked => [
    for (final i in items)
      if (!i.cleared) i.entryId,
  ];

  /// Entry ids of the ticked items ("Untick all").
  List<String> get ticked => [
    for (final i in items)
      if (i.cleared) i.entryId,
  ];
}
