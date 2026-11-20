/// Why a transaction was rejected by the engine.
enum LedgerViolation {
  /// Postings do not sum to zero for some currency.
  unbalanced,

  /// A transaction needs at least two postings.
  tooFewPostings,

  /// A posting or input amount is zero.
  zeroAmount,

  /// An input amount that must be positive is negative.
  negativeAmount,

  /// A money value is in a different currency than its account.
  currencyMismatch,

  /// A category of the wrong kind for this transaction (e.g. an income
  /// category on an expense).
  wrongCategoryKind,

  /// System (equity) categories cannot be chosen by users.
  systemCategoryNotAllowed,

  /// Transfer from an account to itself.
  sameAccount,

  /// The account class is not allowed here (e.g. loan payment to an asset).
  accountClassNotAllowed,

  /// Accounts must differ in currency (FX) or share it (transfer).
  wrongCurrencyPairing,

  /// A split/expense/income needs at least one line.
  noLines,

  /// A category appears twice in one split.
  duplicateCategory,

  /// Payee, memo or line memo exceeds its limit.
  textTooLong,

  /// A referenced account/category/transaction does not exist or is deleted.
  missingReference,

  /// A reference belongs to another profile.
  profileMismatch,

  /// A refund must point to an expense transaction.
  invalidRefundTarget,

  /// The transaction has reconciled postings; editing or deleting it needs
  /// an explicit unlock (reconciliation, M4.3).
  reconciledLocked,
}

/// Thrown for input the ledger refuses. Nothing is written when this occurs.
final class LedgerValidationException implements Exception {
  const LedgerValidationException(this.violation, [this.detail = '']);
  final LedgerViolation violation;

  /// Developer-facing detail. Never contains amounts, payees or memos.
  final String detail;

  @override
  String toString() =>
      'LedgerValidationException(${violation.name})'
      '${detail.isEmpty ? '' : ': $detail'}';
}
