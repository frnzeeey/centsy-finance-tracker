import '../money/money.dart';
import 'journal_entry.dart';
import 'ledger_enums.dart';
import 'ledger_exceptions.dart';
import 'ledger_refs.dart';
import 'transaction_drafts.dart';

/// Turns a [TransactionDraft] into a balanced [JournalEntry].
///
/// This is the single place where postings and their signs are decided
/// (FINANCIAL_ENGINE §3). Throws [LedgerValidationException] for anything
/// invalid; never returns a partial or unbalanced entry.
final class JournalBuilder {
  const JournalBuilder();

  JournalEntry build(
    TransactionDraft draft,
    LedgerRefs refs, {
    required String profileId,
  }) {
    final r = _Resolver(refs, profileId);
    return switch (draft) {
      final ExpenseDraft d => _categoryLines(
        d,
        r,
        accountId: d.accountId,
        lines: d.lines,
        categoryKind: CategoryKind.expense,
        type: TransactionType.expense,
        moneyIntoAccount: false,
      ),
      final IncomeDraft d => _categoryLines(
        d,
        r,
        accountId: d.accountId,
        lines: d.lines,
        categoryKind: CategoryKind.income,
        type: TransactionType.income,
        moneyIntoAccount: true,
      ),
      final RefundDraft d => _categoryLines(
        d,
        r,
        accountId: d.accountId,
        lines: d.lines,
        categoryKind: CategoryKind.expense,
        type: TransactionType.refund,
        moneyIntoAccount: true,
        refundOfId: d.refundOfId,
      ),
      final TransferDraft d => _transfer(d, r),
      final OpeningBalanceDraft d => _equityOffset(
        d,
        r,
        accountId: d.accountId,
        display: d.balance,
        key: SystemCategoryKey.openingBalance,
        type: TransactionType.openingBalance,
      ),
      final AdjustmentDraft d => _equityOffset(
        d,
        r,
        accountId: d.accountId,
        display: d.delta,
        key: SystemCategoryKey.adjustment,
        type: TransactionType.adjustment,
      ),
      final DebtRepaymentDraft d => _debtRepayment(d, r),
      final DebtCollectionDraft d => _debtCollection(d, r),
      final FxTransferDraft d => _fx(d, r),
    };
  }

  // Expense / income / refund: one account posting, N category postings.
  JournalEntry _categoryLines(
    TransactionDraft d,
    _Resolver r, {
    required String accountId,
    required List<CategoryLine> lines,
    required CategoryKind categoryKind,
    required TransactionType type,
    required bool moneyIntoAccount,
    String? refundOfId,
  }) {
    final account = r.account(accountId);
    if (lines.isEmpty) {
      throw const LedgerValidationException(LedgerViolation.noLines);
    }
    final seen = <String>{};
    var total = Money.zero(account.currency);
    final categoryPostings = <Posting>[];
    for (final line in lines) {
      if (!seen.add(line.categoryId)) {
        throw const LedgerValidationException(
          LedgerViolation.duplicateCategory,
        );
      }
      r.userCategory(line.categoryId, categoryKind);
      _positive(line.amount);
      _sameCurrency(line.amount, account);
      total += line.amount;
      categoryPostings.add(
        Posting.category(
          line.categoryId,
          moneyIntoAccount ? -line.amount : line.amount,
          memo: line.memo,
        ),
      );
    }
    return _entry(d, type, [
      Posting.account(account.id, moneyIntoAccount ? total : -total),
      ...categoryPostings,
    ], refundOfId: refundOfId);
  }

  JournalEntry _transfer(TransferDraft d, _Resolver r) {
    final from = r.account(d.fromAccountId);
    final to = r.account(d.toAccountId);
    if (from.id == to.id) {
      throw const LedgerValidationException(LedgerViolation.sameAccount);
    }
    if (from.currency != to.currency) {
      throw const LedgerValidationException(
        LedgerViolation.wrongCurrencyPairing,
        'use an FX transfer between currencies',
      );
    }
    _positive(d.amount);
    _sameCurrency(d.amount, from);
    return _entry(d, inferTransferType(from, to), [
      Posting.account(from.id, -d.amount),
      Posting.account(to.id, d.amount),
    ]);
  }

  /// Label for a transfer based on the accounts involved. Reporting only:
  /// none of these are income or expense.
  static TransactionType inferTransferType(AccountRef from, AccountRef to) {
    if (to.kind == AccountKind.receivable) return TransactionType.debtLend;
    if (from.kind == AccountKind.receivable) {
      return TransactionType.debtCollect;
    }
    if (from.kind == AccountKind.loan) return TransactionType.debtBorrow;
    if (to.kind == AccountKind.loan) return TransactionType.debtRepay;
    if (to.kind == AccountKind.creditCard && !from.isLiability) {
      return TransactionType.cardPayment;
    }
    return TransactionType.transfer;
  }

  JournalEntry _equityOffset(
    TransactionDraft d,
    _Resolver r, {
    required String accountId,
    required Money display,
    required SystemCategoryKey key,
    required TransactionType type,
  }) {
    final account = r.account(accountId);
    final equity = r.system(key);
    _nonZero(display);
    _sameCurrency(display, account);
    final ledger = account.toLedger(display);
    return _entry(d, type, [
      Posting.account(account.id, ledger),
      Posting.category(equity.id, -ledger),
    ]);
  }

  JournalEntry _debtRepayment(DebtRepaymentDraft d, _Resolver r) {
    final from = r.account(d.fromAccountId);
    final debt = r.account(d.debtAccountId);
    if (from.id == debt.id) {
      throw const LedgerValidationException(LedgerViolation.sameAccount);
    }
    if (!debt.isLiability) {
      throw const LedgerValidationException(
        LedgerViolation.accountClassNotAllowed,
        'repayment target must be a liability',
      );
    }
    if (from.currency != debt.currency) {
      throw const LedgerValidationException(
        LedgerViolation.wrongCurrencyPairing,
      );
    }
    _positive(d.principal);
    _sameCurrency(d.principal, from);

    final hasInterest = d.interest != null || d.interestCategoryId != null;
    if (!hasInterest) {
      return _entry(d, TransactionType.debtRepay, [
        Posting.account(from.id, -d.principal),
        Posting.account(debt.id, d.principal),
      ]);
    }
    final interest = d.interest;
    final interestCategoryId = d.interestCategoryId;
    if (interest == null || interestCategoryId == null) {
      throw const LedgerValidationException(
        LedgerViolation.missingReference,
        'interest needs both an amount and a category',
      );
    }
    r.userCategory(interestCategoryId, CategoryKind.expense);
    _positive(interest);
    _sameCurrency(interest, from);
    return _entry(d, TransactionType.debtRepay, [
      Posting.account(from.id, -(d.principal + interest)),
      Posting.account(debt.id, d.principal),
      Posting.category(interestCategoryId, interest),
    ]);
  }

  // Juan repays ₱2,000 plus ₱100 interest: Cash +2,100 · Receivable −2,000
  // · Interest income −100.
  JournalEntry _debtCollection(DebtCollectionDraft d, _Resolver r) {
    final debt = r.account(d.debtAccountId);
    final to = r.account(d.toAccountId);
    if (to.id == debt.id) {
      throw const LedgerValidationException(LedgerViolation.sameAccount);
    }
    if (debt.kind != AccountKind.receivable) {
      throw const LedgerValidationException(
        LedgerViolation.accountClassNotAllowed,
        'collection source must be a receivable',
      );
    }
    if (to.currency != debt.currency) {
      throw const LedgerValidationException(
        LedgerViolation.wrongCurrencyPairing,
      );
    }
    _positive(d.principal);
    _sameCurrency(d.principal, debt);

    final hasInterest = d.interest != null || d.interestCategoryId != null;
    if (!hasInterest) {
      return _entry(d, TransactionType.debtCollect, [
        Posting.account(debt.id, -d.principal),
        Posting.account(to.id, d.principal),
      ]);
    }
    final interest = d.interest;
    final interestCategoryId = d.interestCategoryId;
    if (interest == null || interestCategoryId == null) {
      throw const LedgerValidationException(
        LedgerViolation.missingReference,
        'interest needs both an amount and a category',
      );
    }
    r.userCategory(interestCategoryId, CategoryKind.income);
    _positive(interest);
    _sameCurrency(interest, debt);
    return _entry(d, TransactionType.debtCollect, [
      Posting.account(debt.id, -d.principal),
      Posting.account(to.id, d.principal + interest),
      Posting.category(interestCategoryId, -interest),
    ]);
  }

  JournalEntry _fx(FxTransferDraft d, _Resolver r) {
    final from = r.account(d.fromAccountId);
    final to = r.account(d.toAccountId);
    if (from.id == to.id) {
      throw const LedgerValidationException(LedgerViolation.sameAccount);
    }
    if (from.currency == to.currency) {
      throw const LedgerValidationException(
        LedgerViolation.wrongCurrencyPairing,
        'same currency: use a transfer',
      );
    }
    _positive(d.fromAmount);
    _positive(d.toAmount);
    _sameCurrency(d.fromAmount, from);
    _sameCurrency(d.toAmount, to);
    final fx = r.system(SystemCategoryKey.fxClearing);
    return _entry(d, TransactionType.fx, [
      Posting.account(from.id, -d.fromAmount),
      Posting.category(fx.id, d.fromAmount),
      Posting.category(fx.id, -d.toAmount),
      Posting.account(to.id, d.toAmount),
    ]);
  }

  JournalEntry _entry(
    TransactionDraft d,
    TransactionType type,
    List<Posting> postings, {
    String? refundOfId,
  }) => JournalEntry(
    type: type,
    occurredOn: d.occurredOn,
    occurredTime: d.occurredTime,
    payee: d.payee,
    memo: d.memo,
    refundOfId: refundOfId,
    postings: postings,
  );

  static void _positive(Money m) {
    if (m.isZero) {
      throw const LedgerValidationException(LedgerViolation.zeroAmount);
    }
    if (m.isNegative) {
      throw const LedgerValidationException(LedgerViolation.negativeAmount);
    }
  }

  static void _nonZero(Money m) {
    if (m.isZero) {
      throw const LedgerValidationException(LedgerViolation.zeroAmount);
    }
  }

  static void _sameCurrency(Money m, AccountRef account) {
    if (m.currency != account.currency) {
      throw LedgerValidationException(
        LedgerViolation.currencyMismatch,
        '${m.currency.code} vs account ${account.currency.code}',
      );
    }
  }
}

/// Resolves references and enforces existence + profile ownership.
final class _Resolver {
  _Resolver(this._refs, this._profileId);
  final LedgerRefs _refs;
  final String _profileId;

  AccountRef account(String id) {
    final a = _refs.account(id);
    if (a == null) {
      throw LedgerValidationException(
        LedgerViolation.missingReference,
        'account $id',
      );
    }
    if (a.profileId != _profileId) {
      throw const LedgerValidationException(LedgerViolation.profileMismatch);
    }
    return a;
  }

  CategoryRef userCategory(String id, CategoryKind expected) {
    final c = _refs.category(id);
    if (c == null) {
      throw LedgerValidationException(
        LedgerViolation.missingReference,
        'category $id',
      );
    }
    if (c.profileId != _profileId) {
      throw const LedgerValidationException(LedgerViolation.profileMismatch);
    }
    if (c.isSystem) {
      throw const LedgerValidationException(
        LedgerViolation.systemCategoryNotAllowed,
      );
    }
    if (c.kind != expected) {
      throw LedgerValidationException(
        LedgerViolation.wrongCategoryKind,
        'expected ${expected.code}, got ${c.kind.code}',
      );
    }
    return c;
  }

  CategoryRef system(SystemCategoryKey key) {
    final c = _refs.system(key);
    if (c == null) {
      throw LedgerValidationException(
        LedgerViolation.missingReference,
        'system category ${key.code}',
      );
    }
    if (c.profileId != _profileId) {
      throw const LedgerValidationException(LedgerViolation.profileMismatch);
    }
    return c;
  }
}
