import 'package:centsy_engine/centsy_engine.dart';
import 'package:test/test.dart';

Money php(int minor) => Money(minor, Currencies.php);
CalendarDate d(int y, int m, int day) => CalendarDate(y, m, day);

/// Credit card statements, due dates and available credit (R-02;
/// TESTING_STRATEGY §2 "Credit card": statement balance and due date
/// across month ends 28/29/30/31).
void main() {
  group('dates across month ends', () {
    test('a day past the month end falls on its last day', () {
      expect(CardCalculator.dayInMonth(2026, 11, 31), d(2026, 11, 30));
      expect(CardCalculator.dayInMonth(2026, 2, 31), d(2026, 2, 28));
      expect(CardCalculator.dayInMonth(2028, 2, 31), d(2028, 2, 29));
      expect(CardCalculator.dayInMonth(2028, 2, 30), d(2028, 2, 29));
      expect(CardCalculator.dayInMonth(2026, 2, 29), d(2026, 2, 28));
      expect(CardCalculator.dayInMonth(2026, 12, 31), d(2026, 12, 31));
      expect(CardCalculator.dayInMonth(2026, 4, 15), d(2026, 4, 15));
    });

    test('day outside 1..31 is refused', () {
      expect(() => CardCalculator.dayInMonth(2026, 1, 0), throwsArgumentError);
      expect(() => CardCalculator.dayInMonth(2026, 1, 32), throwsArgumentError);
    });

    test('last statement: on the day itself, before it, after it', () {
      expect(CardCalculator.lastStatementOn(5, d(2026, 11, 5)), d(2026, 11, 5));
      expect(CardCalculator.lastStatementOn(5, d(2026, 11, 4)), d(2026, 10, 5));
      expect(CardCalculator.lastStatementOn(5, d(2026, 11, 6)), d(2026, 11, 5));
      expect(
        CardCalculator.lastStatementOn(15, d(2026, 1, 10)),
        d(2025, 12, 15),
        reason: 'across the year',
      );
    });

    test('statement day 31 in short months', () {
      expect(
        CardCalculator.lastStatementOn(31, d(2026, 11, 30)),
        d(2026, 11, 30),
      );
      expect(
        CardCalculator.lastStatementOn(31, d(2026, 11, 29)),
        d(2026, 10, 31),
      );
      expect(CardCalculator.lastStatementOn(31, d(2026, 3, 1)), d(2026, 2, 28));
      expect(CardCalculator.lastStatementOn(31, d(2028, 3, 1)), d(2028, 2, 29));
      expect(
        CardCalculator.lastStatementOn(30, d(2026, 2, 28)),
        d(2026, 2, 28),
      );
      expect(
        CardCalculator.lastStatementOn(29, d(2026, 2, 28)),
        d(2026, 2, 28),
      );
      expect(
        CardCalculator.lastStatementOn(29, d(2028, 2, 28)),
        d(2028, 1, 29),
      );
      expect(
        CardCalculator.lastStatementOn(28, d(2026, 2, 28)),
        d(2026, 2, 28),
      );
    });

    test('next statement is always after today', () {
      expect(CardCalculator.nextStatementOn(5, d(2026, 11, 5)), d(2026, 12, 5));
      expect(CardCalculator.nextStatementOn(5, d(2026, 11, 4)), d(2026, 11, 5));
      expect(
        CardCalculator.nextStatementOn(31, d(2026, 1, 31)),
        d(2026, 2, 28),
      );
      expect(
        CardCalculator.nextStatementOn(31, d(2026, 2, 28)),
        d(2026, 3, 31),
      );
      expect(
        CardCalculator.nextStatementOn(20, d(2026, 12, 25)),
        d(2027, 1, 20),
      );
    });

    test('due date: later the same month, or the next month', () {
      expect(CardCalculator.dueOnFor(d(2026, 11, 5), 25), d(2026, 11, 25));
      expect(CardCalculator.dueOnFor(d(2026, 11, 20), 10), d(2026, 12, 10));
      expect(
        CardCalculator.dueOnFor(d(2026, 11, 20), 20),
        d(2026, 12, 20),
        reason: 'due on the statement day means a month later',
      );
      expect(CardCalculator.dueOnFor(d(2026, 12, 15), 5), d(2027, 1, 5));
    });

    test('due date across month ends (28/29/30/31)', () {
      expect(CardCalculator.dueOnFor(d(2026, 1, 31), 30), d(2026, 2, 28));
      expect(CardCalculator.dueOnFor(d(2028, 1, 31), 30), d(2028, 2, 29));
      expect(CardCalculator.dueOnFor(d(2026, 1, 31), 28), d(2026, 2, 28));
      expect(CardCalculator.dueOnFor(d(2026, 11, 30), 31), d(2026, 12, 31));
      expect(CardCalculator.dueOnFor(d(2026, 2, 28), 31), d(2026, 3, 31));
      expect(
        CardCalculator.dueOnFor(d(2026, 2, 28), 29),
        d(2026, 3, 29),
        reason: 'Feb 29 does not exist in 2026: it is the statement day',
      );
      expect(CardCalculator.dueOnFor(d(2028, 2, 28), 29), d(2028, 2, 29));
    });

    test('next due day on or after today', () {
      expect(CardCalculator.nextDueOn(25, d(2026, 11, 25)), d(2026, 11, 25));
      expect(CardCalculator.nextDueOn(25, d(2026, 11, 26)), d(2026, 12, 25));
      expect(CardCalculator.nextDueOn(31, d(2026, 11, 22)), d(2026, 11, 30));
      expect(CardCalculator.nextDueOn(31, d(2026, 12, 31)), d(2026, 12, 31));
      expect(CardCalculator.nextDueOn(5, d(2026, 12, 6)), d(2027, 1, 5));
      expect(CardCalculator.nextDueOn(30, d(2026, 2, 1)), d(2026, 2, 28));
    });
  });

  group('status', () {
    final today = d(2026, 11, 22);

    CardStatus status({
      int owed = 0,
      int? limit,
      int? statementDay,
      int? dueDay,
      int? atStatement,
      int? credited,
      CalendarDate? on,
    }) => CardCalculator.status(
      owed: php(owed),
      today: on ?? today,
      creditLimit: limit == null ? null : php(limit),
      statementDay: statementDay,
      dueDay: dueDay,
      owedAtStatement: atStatement == null ? null : php(atStatement),
      creditedSinceStatement: credited == null ? null : php(credited),
    );

    test('available credit and share used', () {
      final s = status(owed: 1250000, limit: 5000000);
      expect(s.availableCredit, php(3750000));
      expect(s.usedBasisPoints, 2500);
      expect(s.overLimit, isNull);
    });

    test('over the limit: negative available, used above 100 %', () {
      final s = status(owed: 5200000, limit: 5000000);
      expect(s.availableCredit, php(-200000));
      expect(s.overLimit, php(200000));
      expect(s.usedBasisPoints, 10400);
    });

    test('credit balance: available above the limit, nothing used', () {
      final s = status(owed: -50000, limit: 5000000);
      expect(s.availableCredit, php(5050000));
      expect(s.usedBasisPoints, 0);
      expect(s.amountDue, php(0));
      expect(s.daysUntilDue, isNull);
    });

    test('no limit, or a zero limit', () {
      expect(status(owed: 100).availableCredit, isNull);
      expect(status(owed: 100).usedBasisPoints, isNull);
      expect(status(owed: 100, limit: 0).usedBasisPoints, isNull);
      expect(status(owed: 100, limit: 0).overLimit, php(100));
    });

    test('statement balance partly paid: what is left is due', () {
      // Statement Nov 5 (₱8,000), due Nov 25; ₱3,000 paid on Nov 10, and
      // ₱1,200 of new purchases (next statement).
      final s = status(
        owed: 620000,
        statementDay: 5,
        dueDay: 25,
        atStatement: 800000,
        credited: 300000,
      );
      final st = s.statement!;
      expect(st.closedOn, d(2026, 11, 5));
      expect(st.dueOn, d(2026, 11, 25));
      expect(st.balance, php(800000));
      expect(st.remaining, php(500000));
      expect(st.paidInFull, isFalse);
      expect(s.amountDue, php(500000));
      expect(s.dueOn, d(2026, 11, 25));
      expect(s.daysUntilDue, 3);
      expect(s.overdue, isFalse);
      expect(s.nextStatementOn, d(2026, 12, 5));
    });

    test('new purchases after the statement never add to what is due', () {
      final s = status(
        owed: 1800000,
        statementDay: 5,
        dueDay: 25,
        atStatement: 800000,
        credited: 0,
      );
      expect(s.amountDue, php(800000));
      expect(s.owed, php(1800000));
    });

    test('paid in full (or more): nothing due, no countdown', () {
      for (final credited in [800000, 900000]) {
        final s = status(
          owed: 0,
          statementDay: 5,
          dueDay: 25,
          atStatement: 800000,
          credited: credited,
        );
        expect(s.statement!.paidInFull, isTrue);
        expect(s.statement!.remaining, php(0));
        expect(s.amountDue, php(0));
        expect(s.daysUntilDue, isNull);
        expect(s.overdue, isFalse);
      }
    });

    test('a refund after paying counts as a credit (R-02)', () {
      // Statement ₱2,000 paid in full, then a ₱300 refund: a credit
      // balance, still nothing due.
      final s = status(
        owed: -30000,
        statementDay: 5,
        dueDay: 25,
        atStatement: 200000,
        credited: 230000,
      );
      expect(s.amountDue, php(0));
      expect(s.owed, php(-30000));
    });

    test('statement with a credit balance: nothing due', () {
      final s = status(
        owed: -10000,
        statementDay: 5,
        dueDay: 25,
        atStatement: -10000,
        credited: 0,
      );
      expect(s.statement!.paidInFull, isTrue);
      expect(s.amountDue, php(0));
    });

    test('overdue: the due date passed with some of it unpaid', () {
      final s = status(
        owed: 500000,
        statementDay: 20,
        dueDay: 10,
        atStatement: 500000,
        credited: 0,
        on: d(2026, 12, 12),
      );
      expect(s.statement!.closedOn, d(2026, 11, 20));
      expect(s.dueOn, d(2026, 12, 10));
      expect(s.overdue, isTrue);
      expect(s.daysUntilDue, -2);
    });

    test('statement without a due day: amount known, no date', () {
      final s = status(
        owed: 500000,
        statementDay: 20,
        atStatement: 500000,
        credited: 100000,
      );
      expect(s.amountDue, php(400000));
      expect(s.dueOn, isNull);
      expect(s.statement!.dueOn, isNull);
      expect(s.overdue, isFalse);
      expect(s.daysUntilDue, isNull);
    });

    test('no statement day: everything owed is due on the due day', () {
      final s = status(owed: 450000, dueDay: 31);
      expect(s.statement, isNull);
      expect(s.nextStatementOn, isNull);
      expect(s.dueOn, d(2026, 11, 30));
      expect(s.amountDue, php(450000));
      expect(s.daysUntilDue, 8);
    });

    test('before the first statement: falls back to the due day', () {
      final s = status(owed: 450000, statementDay: 5, dueDay: 25);
      expect(s.statement, isNull);
      expect(s.nextStatementOn, d(2026, 12, 5));
      expect(s.dueOn, d(2026, 11, 25));
      expect(s.amountDue, php(450000));
    });

    test('neither day: no dates, nothing overdue', () {
      final s = status(owed: 450000, limit: 1000000);
      expect(s.dueOn, isNull);
      expect(s.overdue, isFalse);
      expect(s.daysUntilDue, isNull);
      expect(s.amountDue, php(450000));
    });

    test('bad input is refused', () {
      expect(
        () => CardCalculator.status(
          owed: php(1),
          today: today,
          creditLimit: Money(1, Currencies.usd),
        ),
        throwsA(isA<CurrencyMismatchException>()),
      );
      expect(() => status(limit: -1), throwsArgumentError);
      expect(
        () => status(statementDay: 5, atStatement: 1),
        throwsArgumentError,
        reason: 'both statement totals or neither',
      );
      expect(
        () => status(statementDay: 5, atStatement: 1, credited: -1),
        throwsArgumentError,
      );
      expect(
        () => status(atStatement: 1, credited: 0),
        throwsArgumentError,
        reason: 'no statement day',
      );
      expect(() => status(dueDay: 32), throwsArgumentError);
    });
  });
}
