import '../money/money.dart';
import '../time/calendar_date.dart';
import 'ledger_enums.dart';

/// One category line of an expense, income or refund (several = a split).
final class CategoryLine {
  const CategoryLine(this.categoryId, this.amount, {this.memo});
  final String categoryId;

  /// Positive, in the account's currency.
  final Money amount;
  final String? memo;
}

/// What the user asked for, in user terms. [JournalBuilder] turns a draft
/// into balanced postings.
///
/// All amounts are **display amounts**: positive values for money spent,
/// earned or moved. Opening balances and adjustments use the account's
/// display sign (for liabilities, positive = owed).
sealed class TransactionDraft {
  const TransactionDraft({
    required this.occurredOn,
    this.occurredTime,
    this.payee,
    this.memo,
  });

  final CalendarDate occurredOn;
  final ClockTime? occurredTime;
  final String? payee;
  final String? memo;

  Set<String> get accountIds;
  Set<String> get categoryIds => const {};
  Set<SystemCategoryKey> get systemCategories => const {};
}

/// Money out of [accountId] into expense categories. Also covers credit
/// card purchases and fees (the account is the card).
final class ExpenseDraft extends TransactionDraft {
  const ExpenseDraft({
    required this.accountId,
    required this.lines,
    required super.occurredOn,
    super.occurredTime,
    super.payee,
    super.memo,
  });
  final String accountId;
  final List<CategoryLine> lines;

  @override
  Set<String> get accountIds => {accountId};
  @override
  Set<String> get categoryIds => {for (final l in lines) l.categoryId};
}

/// Money into [accountId] from income categories (also card cashback).
final class IncomeDraft extends TransactionDraft {
  const IncomeDraft({
    required this.accountId,
    required this.lines,
    required super.occurredOn,
    super.occurredTime,
    super.payee,
    super.memo,
  });
  final String accountId;
  final List<CategoryLine> lines;

  @override
  Set<String> get accountIds => {accountId};
  @override
  Set<String> get categoryIds => {for (final l in lines) l.categoryId};
}

/// Money back into [accountId], reducing spending in expense categories.
/// [refundOfId] optionally links the original expense.
final class RefundDraft extends TransactionDraft {
  const RefundDraft({
    required this.accountId,
    required this.lines,
    required super.occurredOn,
    this.refundOfId,
    super.occurredTime,
    super.payee,
    super.memo,
  });
  final String accountId;
  final List<CategoryLine> lines;
  final String? refundOfId;

  @override
  Set<String> get accountIds => {accountId};
  @override
  Set<String> get categoryIds => {for (final l in lines) l.categoryId};
}

/// Same-currency movement between two accounts. Never income or expense.
/// The stored type (transfer, card payment, lending, ...) is inferred from
/// the account kinds.
final class TransferDraft extends TransactionDraft {
  const TransferDraft({
    required this.fromAccountId,
    required this.toAccountId,
    required this.amount,
    required super.occurredOn,
    super.occurredTime,
    super.payee,
    super.memo,
  });
  final String fromAccountId;
  final String toAccountId;
  final Money amount;

  @override
  Set<String> get accountIds => {fromAccountId, toAccountId};
}

/// Starting balance of an account, offset against the system
/// "Opening Balances" equity category (never income/expense).
final class OpeningBalanceDraft extends TransactionDraft {
  const OpeningBalanceDraft({
    required this.accountId,
    required this.balance,
    required super.occurredOn,
    super.memo,
  });
  final String accountId;

  /// Display balance: asset balance (may be negative), or amount owed.
  final Money balance;

  @override
  Set<String> get accountIds => {accountId};
  @override
  Set<SystemCategoryKey> get systemCategories => {
    SystemCategoryKey.openingBalance,
  };
}

/// Correction of an account balance, offset against the system
/// "Balance Adjustments" equity category.
final class AdjustmentDraft extends TransactionDraft {
  const AdjustmentDraft({
    required this.accountId,
    required this.delta,
    required super.occurredOn,
    super.memo,
  });
  final String accountId;

  /// Display change: +₱25 more cash, or +₱100 more owed on a card.
  final Money delta;

  @override
  Set<String> get accountIds => {accountId};
  @override
  Set<SystemCategoryKey> get systemCategories => {SystemCategoryKey.adjustment};
}

/// Payment towards a liability (loan or card) with an optional interest
/// part booked as an expense.
final class DebtRepaymentDraft extends TransactionDraft {
  const DebtRepaymentDraft({
    required this.fromAccountId,
    required this.debtAccountId,
    required this.principal,
    required super.occurredOn,
    this.interestCategoryId,
    this.interest,
    super.payee,
    super.memo,
  });
  final String fromAccountId;
  final String debtAccountId;
  final Money principal;
  final String? interestCategoryId;
  final Money? interest;

  @override
  Set<String> get accountIds => {fromAccountId, debtAccountId};
  @override
  Set<String> get categoryIds => {?interestCategoryId};
}

/// Money collected on a receivable (a loan you gave) into [toAccountId],
/// with an optional interest part booked as income.
final class DebtCollectionDraft extends TransactionDraft {
  const DebtCollectionDraft({
    required this.debtAccountId,
    required this.toAccountId,
    required this.principal,
    required super.occurredOn,
    this.interestCategoryId,
    this.interest,
    super.payee,
    super.memo,
  });
  final String debtAccountId;
  final String toAccountId;

  /// The part that reduces what is owed to you.
  final Money principal;
  final String? interestCategoryId;
  final Money? interest;

  @override
  Set<String> get accountIds => {debtAccountId, toAccountId};
  @override
  Set<String> get categoryIds => {?interestCategoryId};
}

/// Currency exchange between accounts in different currencies, balanced per
/// currency through the system "Currency Exchange" equity category.
final class FxTransferDraft extends TransactionDraft {
  const FxTransferDraft({
    required this.fromAccountId,
    required this.fromAmount,
    required this.toAccountId,
    required this.toAmount,
    required super.occurredOn,
    super.occurredTime,
    super.memo,
  });
  final String fromAccountId;
  final Money fromAmount;
  final String toAccountId;
  final Money toAmount;

  @override
  Set<String> get accountIds => {fromAccountId, toAccountId};
  @override
  Set<SystemCategoryKey> get systemCategories => {SystemCategoryKey.fxClearing};
}
