/// Domain enums for the ledger.
///
/// Each value has a stable [CodedEnum.code] that is what gets persisted and
/// synced. **Never change an existing code.** Add new values only, and add
/// them to the matching CHECK constraint in a schema migration.
library;

/// An enum with a stable persisted code.
abstract interface class CodedEnum {
  String get code;
}

/// Looks up the value of [values] whose code is [code].
T enumFromCode<T extends CodedEnum>(List<T> values, String code) {
  for (final v in values) {
    if (v.code == code) return v;
  }
  throw ArgumentError.value(code, 'code', 'Unknown code for $T');
}

/// Balance-sheet side of an account.
enum AccountClass implements CodedEnum {
  asset('asset'),
  liability('liability');

  const AccountClass(this.code);
  @override
  final String code;
}

enum AccountKind implements CodedEnum {
  cash('cash', AccountClass.asset),
  bank('bank', AccountClass.asset),
  ewallet('ewallet', AccountClass.asset),
  savings('savings', AccountClass.asset),
  investment('investment', AccountClass.asset),
  receivable('receivable', AccountClass.asset),
  otherAsset('other_asset', AccountClass.asset),
  creditCard('credit_card', AccountClass.liability),
  loan('loan', AccountClass.liability),
  otherLiability('other_liability', AccountClass.liability);

  const AccountKind(this.code, this.accountClass);
  @override
  final String code;
  final AccountClass accountClass;

  /// Whether new accounts of this kind count as spendable by default
  /// (FINANCIAL_ENGINE §6, "available to spend").
  bool get spendableByDefault =>
      this == cash || this == bank || this == ewallet;
}

/// Nominal (non-balance-sheet) posting target.
enum CategoryKind implements CodedEnum {
  income('income'),
  expense('expense'),

  /// System-only: opening balances, adjustments, FX clearing. Never appears
  /// in income/expense reports.
  equity('equity');

  const CategoryKind(this.code);
  @override
  final String code;
}

/// Identifies the seeded system (equity) categories.
enum SystemCategoryKey implements CodedEnum {
  openingBalance('opening_balance'),
  adjustment('adjustment'),
  fxClearing('fx_clearing');

  const SystemCategoryKey(this.code);
  @override
  final String code;
}

/// UX/reporting label of a transaction. Balances never depend on it; they
/// are computed from postings alone.
enum TransactionType implements CodedEnum {
  income('income'),
  expense('expense'),
  transfer('transfer'),
  refund('refund'),
  adjustment('adjustment'),
  openingBalance('opening_balance'),
  cardPayment('card_payment'),
  debtLend('debt_lend'),
  debtCollect('debt_collect'),
  debtBorrow('debt_borrow'),
  debtRepay('debt_repay'),
  fx('fx');

  const TransactionType(this.code);
  @override
  final String code;
}

enum TransactionStatus implements CodedEnum {
  posted('posted'),

  /// Generated (e.g. recurring) and awaiting user confirmation.
  pending('pending');

  const TransactionStatus(this.code);
  @override
  final String code;
}

/// Per-posting reconciliation state.
enum ClearStatus implements CodedEnum {
  uncleared('uncleared'),
  cleared('cleared'),
  reconciled('reconciled');

  const ClearStatus(this.code);
  @override
  final String code;
}
