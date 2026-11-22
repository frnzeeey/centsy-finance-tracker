import '../money/money.dart';
import '../time/calendar_date.dart';
import 'budget_calculations.dart';

/// A credit card's last closed statement and what is left to pay of it
/// (FINANCIAL_ENGINE §6 `creditCardStatus`). Display terms: positive
/// amounts are owed.
final class CardStatement {
  const CardStatement({
    required this.closedOn,
    required this.balance,
    required this.credited,
    this.dueOn,
  });

  /// The statement date. Transactions dated on it are on this statement.
  final CalendarDate closedOn;

  /// Payment due date for this statement; null without a due day.
  final CalendarDate? dueOn;

  /// Owed when the statement closed (the statement balance). Zero or
  /// negative: nothing to pay (a credit balance).
  final Money balance;

  /// Payments, refunds and other credits to the card after [closedOn].
  /// They pay the statement off first; new purchases after [closedOn] go
  /// on the next statement and never add to [remaining].
  final Money credited;

  /// Still to pay on this statement: never negative.
  Money get remaining {
    final left = balance - credited;
    return left.isPositive ? left : Money.zero(balance.currency);
  }

  /// Nothing (more) to pay on this statement.
  bool get paidInFull => !remaining.isPositive;
}

/// A credit card's figures on one day, in display terms.
final class CardStatus {
  const CardStatus({
    required this.owed,
    required this.today,
    this.creditLimit,
    this.statement,
    this.nextStatementOn,
    this.dueOn,
  });

  /// Owed now (the current balance): negative for a credit balance.
  final Money owed;
  final CalendarDate today;
  final Money? creditLimit;

  /// The last closed statement; null without a statement day, or before
  /// the first statement that has any of the card's transactions.
  final CardStatement? statement;

  /// The next statement date; null without a statement day.
  final CalendarDate? nextStatementOn;

  /// The payment due date that [amountDue] is due by: the statement's
  /// when there is one, otherwise the next due day on or after today;
  /// null without a due day.
  final CalendarDate? dueOn;

  /// What to pay by [dueOn]: what is left of the statement, or, with no
  /// statement, everything owed now. Never negative.
  Money get amountDue {
    final s = statement;
    if (s != null) return s.remaining;
    return owed.isPositive ? owed : Money.zero(owed.currency);
  }

  /// Something is due and its due date has passed.
  bool get overdue =>
      dueOn != null && amountDue.isPositive && dueOn!.isBefore(today);

  /// Days from today to [dueOn] (negative once past); null without a due
  /// date or when nothing is due.
  int? get daysUntilDue =>
      dueOn != null && amountDue.isPositive ? today.daysUntil(dueOn!) : null;

  /// Limit − owed: negative when over the limit, above the limit with a
  /// credit balance. Null without a limit.
  Money? get availableCredit =>
      creditLimit == null ? null : creditLimit! - owed;

  /// How far over the limit the card is; null when it is not, or has no
  /// limit.
  Money? get overLimit {
    final a = availableCredit;
    return a != null && a.isNegative ? -a : null;
  }

  /// owed ÷ limit in basis points, rounded down (10000 = 100 %; above it
  /// when over the limit); 0 with nothing owed. Null without a limit or
  /// with a zero limit. Display only.
  int? get usedBasisPoints {
    final limit = creditLimit;
    if (limit == null || !limit.isPositive) return null;
    if (!owed.isPositive) return 0;
    return BudgetCalculator.basisPoints(owed, limit);
  }
}

/// Credit card statements, due dates and available credit (R-02). Pure.
///
/// A statement day or due day past a month's end falls on its last day
/// (31 → Nov 30, Feb 28 or 29). Cards stay liabilities: purchases are the
/// expenses and payments are transfers, so nothing here is spending.
abstract final class CardCalculator {
  /// [day] of [month] in [year], or the month's last day when it is
  /// shorter.
  static CalendarDate dayInMonth(int year, int month, int day) {
    _checkDay(day);
    final last = CalendarDate.daysInMonth(year, month);
    return CalendarDate(year, month, day > last ? last : day);
  }

  /// The latest statement date on or before [today].
  static CalendarDate lastStatementOn(int statementDay, CalendarDate today) {
    final thisMonth = dayInMonth(today.year, today.month, statementDay);
    if (!thisMonth.isAfter(today)) return thisMonth;
    final (y, m) = _previous(today.year, today.month);
    return dayInMonth(y, m, statementDay);
  }

  /// The first statement date after [today].
  static CalendarDate nextStatementOn(int statementDay, CalendarDate today) {
    final thisMonth = dayInMonth(today.year, today.month, statementDay);
    if (thisMonth.isAfter(today)) return thisMonth;
    final (y, m) = _next(today.year, today.month);
    return dayInMonth(y, m, statementDay);
  }

  /// The payment due date of the statement closed on [closedOn]: the
  /// first [dueDay] after it (the same month when the due day comes
  /// later in it, otherwise the next month).
  static CalendarDate dueOnFor(CalendarDate closedOn, int dueDay) {
    final sameMonth = dayInMonth(closedOn.year, closedOn.month, dueDay);
    if (sameMonth.isAfter(closedOn)) return sameMonth;
    final (y, m) = _next(closedOn.year, closedOn.month);
    return dayInMonth(y, m, dueDay);
  }

  /// The next [dueDay] on or after [today] (cards without a statement
  /// day).
  static CalendarDate nextDueOn(int dueDay, CalendarDate today) {
    final thisMonth = dayInMonth(today.year, today.month, dueDay);
    if (!thisMonth.isBefore(today)) return thisMonth;
    final (y, m) = _next(today.year, today.month);
    return dayInMonth(y, m, dueDay);
  }

  /// The card's figures on [today].
  ///
  /// [owed] is the current balance. For the statement closed on
  /// [lastStatementOn]`(statementDay, today)` the caller passes what was
  /// owed at the end of that day ([owedAtStatement]) and the sum of the
  /// card's credits dated after it ([creditedSinceStatement], payments,
  /// refunds and other decreases, positive); both null when the card had
  /// no transactions on or before that day (no statement yet).
  static CardStatus status({
    required Money owed,
    required CalendarDate today,
    Money? creditLimit,
    int? statementDay,
    int? dueDay,
    Money? owedAtStatement,
    Money? creditedSinceStatement,
  }) {
    final currency = owed.currency;
    for (final m in [creditLimit, owedAtStatement, creditedSinceStatement]) {
      if (m != null && m.currency != currency) {
        throw CurrencyMismatchException(m.currency, currency);
      }
    }
    if (creditLimit != null && creditLimit.isNegative) {
      throw ArgumentError.value(creditLimit, 'creditLimit', 'is negative');
    }
    if ((owedAtStatement == null) != (creditedSinceStatement == null)) {
      throw ArgumentError(
        'owedAtStatement and creditedSinceStatement go together',
      );
    }
    if (creditedSinceStatement != null && creditedSinceStatement.isNegative) {
      throw ArgumentError.value(
        creditedSinceStatement,
        'creditedSinceStatement',
        'is negative',
      );
    }
    if (statementDay == null && owedAtStatement != null) {
      throw ArgumentError('a statement needs a statement day');
    }
    if (dueDay != null) _checkDay(dueDay);

    CardStatement? statement;
    if (statementDay != null && owedAtStatement != null) {
      final closedOn = lastStatementOn(statementDay, today);
      statement = CardStatement(
        closedOn: closedOn,
        dueOn: dueDay == null ? null : dueOnFor(closedOn, dueDay),
        balance: owedAtStatement,
        credited: creditedSinceStatement!,
      );
    }
    return CardStatus(
      owed: owed,
      today: today,
      creditLimit: creditLimit,
      statement: statement,
      nextStatementOn: statementDay == null
          ? null
          : nextStatementOn(statementDay, today),
      dueOn: statement != null
          ? statement.dueOn
          : dueDay == null
          ? null
          : nextDueOn(dueDay, today),
    );
  }

  static void _checkDay(int day) {
    if (day < 1 || day > 31) {
      throw ArgumentError.value(day, 'day', 'Must be 1..31');
    }
  }

  static (int, int) _previous(int year, int month) =>
      month == 1 ? (year - 1, 12) : (year, month - 1);

  static (int, int) _next(int year, int month) =>
      month == 12 ? (year + 1, 1) : (year, month + 1);
}
