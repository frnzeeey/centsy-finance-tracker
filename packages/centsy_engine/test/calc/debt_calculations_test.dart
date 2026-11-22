import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

Money php(int minor) => Money(minor, Currencies.php);

/// Debt progress (FINANCIAL_ENGINE §6, TESTING_STRATEGY §2 "Debts").
void main() {
  const calc = DebtCalculator();
  final today = CalendarDate(2026, 11, 22);

  DebtProgress progress(
    int principal,
    int repaid, {
    int interest = 0,
    CalendarDate? dueOn,
  }) => calc.progress(
    principal: php(principal),
    repaid: php(repaid),
    interest: php(interest),
    today: today,
    dueOn: dueOn,
  );

  test('partial repayments: outstanding and share paid', () {
    final p = progress(500000, 200000, interest: 10000);
    expect(p.outstanding, php(300000));
    expect(p.paidBasisPoints, 4000);
    expect(p.interest, php(10000), reason: 'interest is not repaid principal');
    expect(p.settled, isFalse);
    expect(p.overpaid, isNull);
  });

  test('share paid rounds down: 1 of 3 is 33.33 %', () {
    expect(progress(300, 100).paidBasisPoints, 3333);
    expect(progress(300, 299).paidBasisPoints, 9966);
  });

  test('settled exactly', () {
    final p = progress(500000, 500000);
    expect(p.outstanding, php(0));
    expect(p.settled, isTrue);
    expect(p.paidBasisPoints, 10000);
    expect(p.overpaid, isNull);
  });

  test('overpayment flips the sign: overpaid, capped at 100 %', () {
    final p = progress(500000, 520000);
    expect(p.outstanding, php(-20000));
    expect(p.overpaid, php(20000));
    expect(p.settled, isFalse);
    expect(p.paidBasisPoints, 10000);
  });

  test('nothing lent or borrowed yet', () {
    final p = progress(0, 0);
    expect(p.paidBasisPoints, 0);
    expect(p.settled, isFalse, reason: 'nothing was ever owed');
  });

  test('due dates: days left, due today, overdue; none once settled', () {
    expect(progress(100, 0, dueOn: CalendarDate(2026, 12, 1)).daysUntilDue, 9);
    final dueToday = progress(100, 0, dueOn: today);
    expect((dueToday.daysUntilDue, dueToday.overdue), (0, false));
    final late = progress(100, 40, dueOn: CalendarDate(2026, 11, 20));
    expect((late.daysUntilDue, late.overdue), (-2, true));
    final paid = progress(100, 100, dueOn: CalendarDate(2026, 11, 20));
    expect((paid.daysUntilDue, paid.overdue), (null, false));
    final over = progress(100, 120, dueOn: CalendarDate(2026, 11, 20));
    expect(over.overdue, isFalse);
    expect(progress(100, 0).daysUntilDue, isNull);
  });

  test('rejects negative figures and mixed currencies', () {
    expect(() => progress(100, -1), throwsArgumentError);
    expect(() => progress(100, 0, interest: -1), throwsArgumentError);
    expect(
      () => calc.progress(
        principal: php(100),
        repaid: Money(1, Currencies.usd),
        interest: php(0),
        today: today,
      ),
      throwsA(isA<CurrencyMismatchException>()),
    );
  });

  group('overpayment', () {
    Money? over(int outstanding, int payment) => DebtCalculator.overpayment(
      outstanding: php(outstanding),
      payment: php(payment),
    );

    test('within what is owed: none', () {
      expect(over(300000, 100000), isNull);
      expect(over(300000, 300000), isNull);
    });

    test('beyond what is owed: the excess', () {
      expect(over(300000, 350000), php(50000));
      expect(over(0, 100), php(100), reason: 'already settled');
      expect(over(-500, 100), php(100), reason: 'already overpaid');
    });

    test('mixed currencies rejected', () {
      expect(
        () => DebtCalculator.overpayment(
          outstanding: php(1),
          payment: Money(1, Currencies.usd),
        ),
        throwsA(isA<CurrencyMismatchException>()),
      );
    });
  });
}
