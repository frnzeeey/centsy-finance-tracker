import '../ledger/ledger_enums.dart';
import '../money/money.dart';
import '../time/calendar_date.dart';
import 'budget_calculations.dart';

/// Who owes whom (FINANCIAL_ENGINE §8, debts). A debt is an account
/// (ADR-007): a receivable when it is owed to you, a loan when you owe.
enum DebtDirection implements CodedEnum {
  /// Money you lent: a receivable (asset).
  owedToMe('owed_to_me', AccountKind.receivable),

  /// Money you borrowed: a loan (liability).
  iOwe('i_owe', AccountKind.loan);

  const DebtDirection(this.code, this.accountKind);
  @override
  final String code;

  /// The kind of the account that holds the debt.
  final AccountKind accountKind;
}

/// A debt's figures on one day, all in display terms (positive amounts).
final class DebtProgress {
  const DebtProgress({
    required this.principal,
    required this.repaid,
    required this.interest,
    required this.paidBasisPoints,
    required this.overdue,
    required this.daysUntilDue,
  });

  /// Everything lent or borrowed: the increases of the debt's account,
  /// including an amount that was already owed when it was added and any
  /// lent or borrowed later.
  final Money principal;

  /// Everything paid back: the decreases of the debt's account.
  final Money repaid;

  /// Interest paid (you owe) or received (owed to you) with repayments.
  /// Never part of [repaid] or the amount owed: it is an expense or income.
  final Money interest;

  /// repaid ÷ principal in basis points (10000 = 100 %), rounded down and
  /// capped at 10000; 0 when nothing was lent or borrowed. Display only.
  final int paidBasisPoints;

  /// A due date is set, it has passed, and something is still owed.
  final bool overdue;

  /// Days from today to the due date (negative once past); null without a
  /// due date or when nothing is owed.
  final int? daysUntilDue;

  /// Still owed: negative when more was paid back than was owed.
  Money get outstanding => principal - repaid;

  /// Fully paid back, exactly.
  bool get settled => outstanding.isZero && principal.isPositive;

  /// How much more was paid back than was owed; null unless overpaid.
  Money? get overpaid => outstanding.isNegative ? -outstanding : null;
}

/// Debt progress (FINANCIAL_ENGINE §6 `debtBalance`): pure.
final class DebtCalculator {
  const DebtCalculator();

  DebtProgress progress({
    required Money principal,
    required Money repaid,
    required Money interest,
    required CalendarDate today,
    CalendarDate? dueOn,
  }) {
    for (final (name, m) in [
      ('principal', principal),
      ('repaid', repaid),
      ('interest', interest),
    ]) {
      if (m.currency != principal.currency) {
        throw CurrencyMismatchException(m.currency, principal.currency);
      }
      if (m.isNegative) {
        throw ArgumentError.value(m, name, 'must not be negative');
      }
    }
    final owed = (principal - repaid).isPositive;
    final bp = principal.isPositive
        ? BudgetCalculator.basisPoints(
            repaid > principal ? principal : repaid,
            principal,
          )
        : 0;
    final days = dueOn != null && owed ? today.daysUntil(dueOn) : null;
    return DebtProgress(
      principal: principal,
      repaid: repaid,
      interest: interest,
      paidBasisPoints: bp,
      overdue: days != null && days < 0,
      daysUntilDue: days,
    );
  }

  /// The part of a repayment of [payment] that goes beyond what is still
  /// owed ([outstanding], negative when already overpaid); null when it
  /// does not. The app warns before recording it (TESTING_STRATEGY §2):
  /// the debt's balance would flip sign.
  static Money? overpayment({
    required Money outstanding,
    required Money payment,
  }) {
    if (payment.currency != outstanding.currency) {
      throw CurrencyMismatchException(payment.currency, outstanding.currency);
    }
    final owed = outstanding.isNegative
        ? Money.zero(outstanding.currency)
        : outstanding;
    return payment > owed ? payment - owed : null;
  }
}
