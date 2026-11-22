import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/debts/data/debt_repository.dart';
import 'package:centsy_finance_tracker/features/debts/presentation/debt_sheets.dart';
import 'package:centsy_finance_tracker/features/debts/presentation/debt_view_model.dart';
import 'package:centsy_finance_tracker/features/ledger/data/activity_query_repository.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/live_view_models.dart';
import 'package:flutter_test/flutter_test.dart';

Money php(int minor) => Money(minor, Currencies.php);
Money usd(int minor) => Money(minor, Currencies.usd);

final today = CalendarDate(2026, 11, 21);

DebtState debt({
  String id = 'd1',
  String accountId = 'acc',
  DebtDirection direction = DebtDirection.owedToMe,
  Money? principal,
  Money? repaid,
  Money? interest,
  bool archived = false,
  CalendarDate? dueOn,
}) {
  final p = principal ?? php(500000);
  return DebtState(
    id: id,
    accountId: accountId,
    direction: direction,
    counterparty: 'Juan',
    principal: p,
    repaid: repaid ?? Money.zero(p.currency),
    interest: interest ?? Money.zero(p.currency),
    isArchived: archived,
    dueOn: dueOn,
  );
}

ActivityEntry acct(String id, int minor, {String? name}) =>
    ActivityEntry(amount: php(minor), accountId: id, accountName: name ?? id);

ActivityEntry cat(String id, int minor, CategoryKind kind) => ActivityEntry(
  amount: php(minor),
  categoryId: id,
  categoryName: id,
  categoryKind: kind,
);

Activity tx(
  String id,
  TransactionType type,
  List<ActivityEntry> entries, {
  CalendarDate? on,
  String? memo,
}) => Activity(
  id: id,
  type: type,
  occurredOn: on ?? today,
  entries: entries,
  memo: memo,
);

void main() {
  group('interest rate as typed', () {
    test('parses percentages into basis points', () {
      for (final (text, bps) in [
        ('', null),
        ('  ', null),
        ('12', 1200),
        ('12.5', 1250),
        ('12.50', 1250),
        ('0.75', 75),
        ('3,5', 350),
        ('3.5 %', 350),
        ('12.', 1200),
        ('1000', 100000),
        ('0', 0),
      ]) {
        final r = parseRatePercent(text);
        expect(r.valid, isTrue, reason: text);
        expect(r.bps, bps, reason: text);
      }
    });

    test('refuses more than 2 decimals, words, negatives and > 1000 %', () {
      for (final text in ['1.234', 'abc', '-1', '1000.01', '12345', '.5']) {
        expect(parseRatePercent(text).valid, isFalse, reason: text);
      }
    });

    test('formats back without trailing zeros', () {
      expect(formatRatePercent(1250), '12.5');
      expect(formatRatePercent(1200), '12');
      expect(formatRatePercent(1205), '12.05');
      expect(formatRatePercent(75), '0.75');
      expect(formatRatePercent(0), '0');
      for (final bps in [1, 10, 99, 350, 1234, 100000]) {
        expect(parseRatePercent(formatRatePercent(bps)).bps, bps);
      }
    });
  });

  group('status in words', () {
    String status(DebtState d) => debtStatusText(debtItemOf(d, today), today);

    test('still owed, due, overdue, paid back, overpaid', () {
      expect(status(debt()), '₱5,000.00 still owed');
      expect(
        status(debt(dueOn: CalendarDate(2026, 11, 25))),
        'Due Nov 25, 2026 (in 4 days)',
      );
      expect(
        status(debt(dueOn: CalendarDate(2026, 11, 1))),
        'Overdue since Nov 1, 2026',
      );
      expect(
        status(debt(repaid: php(500000), dueOn: CalendarDate(2026, 11, 1))),
        'Paid back',
      );
      expect(status(debt(repaid: php(550000))), 'Overpaid by ₱500.00');
    });

    test('every refusal has words', () {
      for (final v in DebtViolation.values) {
        expect(debtViolationText(v), isNotEmpty);
      }
      expect(debtDirectionLabel(DebtDirection.owedToMe), 'Owed to you');
      expect(debtDirectionLabel(DebtDirection.iOwe), 'You owe');
    });
  });

  group('the Accounts screen list', () {
    test('open debts by direction; totals per currency of what is owed', () {
      final vm = debtsViewModelOf([
        debt(id: 'a', accountId: 'A', repaid: php(200000)),
        debt(id: 'b', accountId: 'B', repaid: php(600000)), // overpaid
        debt(id: 'c', accountId: 'C', principal: usd(10000)),
        debt(id: 'd', accountId: 'D', direction: DebtDirection.iOwe),
        debt(id: 'e', accountId: 'E', archived: true),
      ], today);
      expect(vm.owedToMe.map((i) => i.id), ['a', 'b', 'c']);
      expect(vm.iOwe.map((i) => i.id), ['d']);
      expect(vm.owedToMeTotals, [php(300000), usd(10000)]);
      expect(vm.iOweTotals, [php(500000)]);
      expect(vm.accountIds, {'A', 'B', 'C', 'D'});
      expect(vm.isEmpty, isFalse);
      expect(debtsViewModelOf(const [], today).isEmpty, isTrue);
    });
  });

  group('history', () {
    test('owed to me: lent, received with interest, running amount owed', () {
      final d = debt(
        accountId: 'juan',
        principal: php(700000),
        repaid: php(200000),
        interest: php(10000),
      );
      final rows = debtHistoryOf(d, [
        tx('t3', TransactionType.debtLend, [
          acct('cash', -200000, name: 'Cash'),
          acct('juan', 200000),
        ]),
        tx('t2', TransactionType.debtCollect, [
          acct('juan', -200000),
          acct('gcash', 210000, name: 'GCash'),
          cat('rewards', -10000, CategoryKind.income),
        ], memo: 'Half'),
        tx('t1', TransactionType.openingBalance, [
          acct('juan', 500000),
          cat('opening', -500000, CategoryKind.equity),
        ]),
      ]);
      expect(rows.map((r) => r.label), ['Lent', 'Received', 'Already owed']);
      expect(rows.map((r) => r.kind), [
        DebtEventKind.lentOrBorrowed,
        DebtEventKind.payment,
        DebtEventKind.alreadyOwed,
      ]);
      expect(rows.map((r) => r.amount), [
        php(200000),
        php(200000),
        php(500000),
      ]);
      expect(rows.map((r) => r.owedAfter), [
        php(500000),
        php(300000),
        php(500000),
      ]);
      expect(rows.map((r) => r.increases), [true, false, true]);
      expect(rows[1].interest, php(10000));
      expect(rows[1].accountName, 'GCash');
      expect(rows[1].memo, 'Half');
      expect(rows[2].interest, isNull);
      expect(rows[2].accountName, isNull);
    });

    test('I owe: borrowed, paid back, a fee and an adjustment', () {
      final d = debt(
        accountId: 'loan',
        direction: DebtDirection.iOwe,
        // Borrowed 10,000 + fee 1,000 + adjustment 500; paid back 1,500.
        principal: php(1150000),
        repaid: php(150000),
      );
      final rows = debtHistoryOf(d, [
        tx('t4', TransactionType.adjustment, [
          acct('loan', -50000),
          cat('adjust', 50000, CategoryKind.equity),
        ]),
        tx('t3', TransactionType.expense, [
          acct('loan', -100000),
          cat('fees', 100000, CategoryKind.expense),
        ]),
        tx('t2', TransactionType.debtRepay, [
          acct('bpi', -180000, name: 'BPI'),
          acct('loan', 150000),
          cat('interest', 30000, CategoryKind.expense),
        ]),
        tx('t1', TransactionType.debtBorrow, [
          acct('loan', -1000000),
          acct('bpi', 1000000, name: 'BPI'),
        ]),
        // Touches the account by nothing: left out.
        tx('t0', TransactionType.expense, [
          acct('bpi', -100),
          cat('food', 100, CategoryKind.expense),
        ]),
      ]);
      expect(rows.map((r) => r.label), [
        'Adjusted',
        'Added to the debt',
        'Paid back',
        'Borrowed',
      ]);
      expect(rows.map((r) => r.kind), [
        DebtEventKind.adjustment,
        DebtEventKind.other,
        DebtEventKind.payment,
        DebtEventKind.lentOrBorrowed,
      ]);
      expect(rows.map((r) => r.owedAfter), [
        php(1000000),
        php(950000),
        php(850000),
        php(1000000),
      ]);
      expect(rows[2].interest, php(30000));
      expect(rows[2].accountName, 'BPI');
    });
  });

  group('payment sheet helpers', () {
    test('interest categories: children listed under their parent', () {
      final entries = categoryEntries(const [
        CategoryChoice(id: 'f', name: 'Food', kind: CategoryKind.expense),
        CategoryChoice(
          id: 'b',
          name: 'Bank Fees',
          kind: CategoryKind.expense,
          childIds: ['b1'],
          childNames: ['Loan interest'],
        ),
      ]);
      expect(entries, [
        ('f', 'Food'),
        ('b', 'Bank Fees'),
        ('b1', 'Bank Fees › Loan interest'),
      ]);
      expect(defaultInterestCategory(entries), 'b1');
      expect(defaultInterestCategory(const [('f', 'Food')]), 'f');
      expect(defaultInterestCategory(const []), isNull);
    });
  });

  group('debt transactions in the lists', () {
    test('named for what they are; payments show all the money moved', () {
      final repay = listItemOf(
        tx('r', TransactionType.debtRepay, [
          acct('bpi', -180000, name: 'BPI'),
          acct('loan', 150000, name: 'Home Credit'),
          cat('interest', 30000, CategoryKind.expense),
        ]),
      );
      expect(repay.category, 'Debt payment');
      expect(repay.amount, php(180000));
      final collect = listItemOf(
        tx('c', TransactionType.debtCollect, [
          acct('juan', -200000, name: 'Juan'),
          acct('gcash', 210000, name: 'GCash'),
          cat('rewards', -10000, CategoryKind.income),
        ]),
      );
      expect(collect.category, 'Debt received');
      expect(collect.amount, php(210000));
      expect(
        listItemOf(
          tx('l', TransactionType.debtLend, [
            acct('cash', -100, name: 'Cash'),
            acct('juan', 100, name: 'Juan'),
          ]),
        ).category,
        'Lent',
      );
      expect(
        listItemOf(
          tx('b', TransactionType.debtBorrow, [
            acct('loan', -100, name: 'Mom'),
            acct('cash', 100, name: 'Cash'),
          ]),
        ).category,
        'Borrowed',
      );
    });
  });
}
