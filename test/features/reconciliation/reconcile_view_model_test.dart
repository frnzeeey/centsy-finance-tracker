import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/reconciliation/data/reconciliation_repository.dart';
import 'package:centsy_finance_tracker/features/reconciliation/presentation/reconcile_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

Money php(int minor) => Money(minor, Currencies.php);

final oct31 = CalendarDate(2026, 10, 31);

Reconciliation rec(ReconciliationStatus status) => Reconciliation(
  id: 'r',
  accountId: 'a',
  statementOn: oct31,
  statementBalance: php(100000),
  status: status,
);

ReconciliationProgress progress({
  int statement = 100000,
  int reconciled = 0,
  int cleared = 0,
  int uncleared = 0,
  int clearedCount = 0,
  int unclearedCount = 0,
}) => ReconciliationProgress(
  statementOn: oct31,
  statementBalance: php(statement),
  reconciledBalance: php(reconciled),
  clearedTotal: php(cleared),
  unclearedTotal: php(uncleared),
  clearedCount: clearedCount,
  unclearedCount: unclearedCount,
);

ReconcileItem item({String? payee, String? memo}) => ReconcileItem(
  entryId: 'e',
  transactionId: 't',
  type: TransactionType.expense,
  occurredOn: oct31,
  amount: php(-500),
  cleared: false,
  payee: payee,
  memo: memo,
);

/// The reconciliation screens' rules (M4.3b).
void main() {
  test('every refusal has a message', () {
    for (final v in ReconciliationViolation.values) {
      expect(reconciliationViolationText(v), isNotEmpty, reason: v.name);
    }
    expect(
      reconciliationViolationText(ReconciliationViolation.futureStatement),
      "The statement date can't be after today.",
    );
  });

  test('the account page caption and button follow the state', () {
    const none = AccountReconciliation();
    expect(reconcileCaption(none), isNull);
    expect(reconcileButtonLabel(none), 'Reconcile');

    final done = AccountReconciliation(
      last: rec(ReconciliationStatus.completed),
    );
    expect(
      reconcileCaption(done),
      'Last reconciled: statement of Oct 31, 2026',
    );
    expect(reconcileButtonLabel(done), 'Reconcile');

    // In progress wins over the last finished one.
    final open = AccountReconciliation(
      open: rec(ReconciliationStatus.inProgress),
      last: rec(ReconciliationStatus.completed),
    );
    expect(
      reconcileCaption(open),
      'Reconciling to the statement of Oct 31, 2026',
    );
    expect(reconcileButtonLabel(open), 'Continue reconciling');
  });

  test('a statement balance typed positive is negative below zero', () {
    expect(statementBalanceOf(php(500), belowZero: false), php(500));
    expect(statementBalanceOf(php(500), belowZero: true), php(-500));
    expect(statementBalanceOf(php(-500), belowZero: false), php(500));
    expect(belowZeroLabel(isLiability: false), contains('overdrawn'));
    expect(belowZeroLabel(isLiability: true), contains('credit'));
  });

  test('a transaction is named by payee, then note, then type', () {
    expect(reconcileItemLabel(item(payee: 'SM', memo: 'Food')), 'SM');
    expect(reconcileItemLabel(item(payee: '  ', memo: 'Food')), 'Food');
    expect(reconcileItemLabel(item(memo: ' ')), 'Expense');
    // The type is not repeated under a transaction it already names.
    expect(reconcileItemCaption(item(payee: 'SM')), 'Oct 31 · Expense');
    expect(reconcileItemCaption(item()), 'Oct 31');
    for (final t in TransactionType.values) {
      expect(transactionTypeLabel(t), isNotEmpty, reason: t.name);
    }
    expect(
      transactionTypeLabel(TransactionType.openingBalance),
      'Opening balance',
    );
  });

  group('the difference in words', () {
    test('matched', () {
      expect(
        differenceText(progress(cleared: 100000), isLiability: false),
        'Matches the statement',
      );
    });

    test('an account: the statement holds more or less', () {
      expect(
        differenceText(progress(cleared: 60000), isLiability: false),
        'The statement says the account holds more by ₱400.00 than the '
        'ticked transactions',
      );
      expect(
        differenceText(progress(cleared: 150000), isLiability: false),
        'The statement says the account holds less by ₱500.00 than the '
        'ticked transactions',
      );
    });

    test('a card or loan: the statement owes more or less', () {
      expect(
        differenceText(progress(reconciled: 90000), isLiability: true),
        'The statement says the account owes more by ₱100.00 than the '
        'ticked transactions',
      );
      expect(
        differenceText(progress(reconciled: 110000), isLiability: true),
        'The statement says the account owes less by ₱100.00 than the '
        'ticked transactions',
      );
    });
  });

  test('ticked count and the adjustment confirmation', () {
    expect(
      tickedText(progress(clearedCount: 3, unclearedCount: 9)),
      '3 of 12 ticked',
    );
    final message = adjustmentMessage(progress(cleared: 105000));
    expect(
      message,
      startsWith(
        'Centsy will record a balance adjustment of −₱50.00 on Oct 31, '
        '2026',
      ),
    );
    expect(message, contains('missing or duplicate'));
  });
}
