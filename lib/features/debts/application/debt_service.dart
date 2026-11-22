import 'package:centsy_engine/centsy_engine.dart';

import '../../accounts/data/account_repository.dart';
import '../../ledger/application/ledger_service.dart';
import '../../ledger/data/ledger_repository.dart';
import '../data/debt_repository.dart';

/// Debt use cases (FINANCIAL_ENGINE §3 and §8, ADR-007, ADR-037): a debt
/// is a receivable or loan account plus a `debts` row, and every amount is
/// a ledger transaction on that account. Each method is one database
/// transaction: all of it is written, or none.
class DebtService {
  DebtService(this._debts, this._accounts, this._ledger, this._ledgerRepo);

  final DebtRepository _debts;
  final AccountRepository _accounts;
  final LedgerService _ledger;
  final LedgerRepository _ledgerRepo;

  /// Records a new debt of [amount] with [counterparty] on [occurredOn].
  ///
  /// With [viaAccountId] the money moved through that account: lent from
  /// it (owed to me) or borrowed into it (I owe), a transfer that is never
  /// income or spending. Without it the debt already existed (an amount
  /// owed from before Centsy), recorded as an opening balance.
  ///
  /// The debt's account is named after [counterparty], in [amount]'s
  /// currency, not spendable, and counts in net worth. Returns the debt id.
  Future<String> create({
    required String profileId,
    required DebtDirection direction,
    required String counterparty,
    required Money amount,
    required CalendarDate occurredOn,
    String? viaAccountId,
    int? interestRateBps,
    CalendarDate? dueOn,
    String? notes,
  }) async {
    final name = DebtRepository.validCounterparty(counterparty);
    if (!amount.isPositive) {
      throw const DebtValidationException(DebtViolation.invalidAmount);
    }
    return _ledgerRepo.transaction(() async {
      final accountId = await _accounts.create(
        profileId: profileId,
        name: name,
        kind: direction.accountKind,
        currency: amount.currency,
        isSpendable: false,
      );
      final id = await _debts.create(
        profileId: profileId,
        accountId: accountId,
        direction: direction,
        counterparty: name,
        interestRateBps: interestRateBps,
        dueOn: dueOn,
        notes: notes,
      );
      await _ledger.record(
        profileId,
        viaAccountId == null
            ? OpeningBalanceDraft(
                accountId: accountId,
                balance: amount,
                occurredOn: occurredOn,
              )
            : _more(
                direction,
                accountId,
                viaAccountId,
                amount,
                occurredOn,
                name,
              ),
      );
      return id;
    });
  }

  /// Lends or borrows [amount] more on debt [debtId] through [accountId].
  /// Returns the transaction id.
  Future<String> addMore({
    required String profileId,
    required String debtId,
    required Money amount,
    required String accountId,
    required CalendarDate occurredOn,
    String? memo,
  }) => _ledgerRepo.transaction(() async {
    final debt = await _require(profileId, debtId, amount);
    return _ledger.record(
      profileId,
      _more(
        debt.direction,
        debt.accountId,
        accountId,
        amount,
        occurredOn,
        debt.counterparty,
        memo: memo,
      ),
    );
  });

  /// Records a repayment of [principal] on debt [debtId]: paid from
  /// [accountId] (I owe) or received into it (owed to me). [interest] with
  /// [interestCategoryId] is paid or received on top, as an expense or
  /// income (never part of the amount owed). Returns the transaction id.
  ///
  /// A [principal] beyond what is owed is recorded as asked (the balance
  /// flips sign); check [DebtCalculator.overpayment] and warn first.
  Future<String> recordPayment({
    required String profileId,
    required String debtId,
    required Money principal,
    required String accountId,
    required CalendarDate occurredOn,
    Money? interest,
    String? interestCategoryId,
    String? memo,
  }) => _ledgerRepo.transaction(() async {
    final debt = await _require(profileId, debtId, principal);
    return _ledger.record(
      profileId,
      _payment(
        debt,
        principal,
        accountId,
        occurredOn,
        interest,
        interestCategoryId,
        memo,
      ),
    );
  });

  /// Replaces repayment [transactionId] of debt [debtId].
  Future<void> editPayment({
    required String profileId,
    required String debtId,
    required String transactionId,
    required Money principal,
    required String accountId,
    required CalendarDate occurredOn,
    Money? interest,
    String? interestCategoryId,
    String? memo,
  }) => _ledgerRepo.transaction(() async {
    final debt = await _require(profileId, debtId, principal);
    final existing = await _debts.findPayment(
      profileId,
      debt.accountId,
      transactionId,
    );
    if (existing == null) {
      throw const DebtValidationException(DebtViolation.notFound);
    }
    await _ledger.edit(
      profileId,
      transactionId,
      _payment(
        debt,
        principal,
        accountId,
        occurredOn,
        interest,
        interestCategoryId,
        memo,
      ),
    );
  });

  /// Changes who the debt is with, the rate, due date and notes. The
  /// account is renamed to match.
  Future<void> update({
    required String profileId,
    required String debtId,
    required String counterparty,
    int? interestRateBps,
    CalendarDate? dueOn,
    String? notes,
  }) => _ledgerRepo.transaction(() async {
    final accountId = await _debts.update(
      profileId: profileId,
      id: debtId,
      counterparty: counterparty,
      interestRateBps: interestRateBps,
      dueOn: dueOn,
      notes: notes,
    );
    await _accounts.rename(profileId, accountId, counterparty);
  });

  /// Files a settled debt away (or brings it back): its account is
  /// archived, history kept.
  Future<void> setArchived(
    String profileId,
    String debtId, {
    required bool archived,
  }) => _ledgerRepo.transaction(() async {
    final debt = await _debts.require(profileId, debtId);
    await _accounts.setArchived(profileId, debt.accountId, archived: archived);
  });

  /// Deletes a debt that has no history at all, with its account. With any
  /// transaction (even deleted ones that could be restored) it is refused
  /// with [DebtViolation.inUse]: archive it instead.
  Future<void> delete(String profileId, String debtId) =>
      _ledgerRepo.transaction(() async {
        final debt = await _debts.require(profileId, debtId);
        if (await _accounts.isUsed(debt.accountId)) {
          throw const DebtValidationException(DebtViolation.inUse);
        }
        await _debts.delete(profileId, debtId);
        await _accounts.delete(profileId, debt.accountId);
      });

  Future<DebtState> _require(
    String profileId,
    String debtId,
    Money amount,
  ) async {
    final debt = await _debts.find(profileId, debtId);
    if (debt == null) {
      throw const DebtValidationException(DebtViolation.notFound);
    }
    if (!amount.isPositive || amount.currency != debt.currency) {
      throw const DebtValidationException(DebtViolation.invalidAmount);
    }
    return debt;
  }

  static TransactionDraft _more(
    DebtDirection direction,
    String debtAccountId,
    String viaAccountId,
    Money amount,
    CalendarDate occurredOn,
    String counterparty, {
    String? memo,
  }) => switch (direction) {
    DebtDirection.owedToMe => TransferDraft(
      fromAccountId: viaAccountId,
      toAccountId: debtAccountId,
      amount: amount,
      occurredOn: occurredOn,
      payee: counterparty,
      memo: memo,
    ),
    DebtDirection.iOwe => TransferDraft(
      fromAccountId: debtAccountId,
      toAccountId: viaAccountId,
      amount: amount,
      occurredOn: occurredOn,
      payee: counterparty,
      memo: memo,
    ),
  };

  static TransactionDraft _payment(
    DebtState debt,
    Money principal,
    String accountId,
    CalendarDate occurredOn,
    Money? interest,
    String? interestCategoryId,
    String? memo,
  ) => switch (debt.direction) {
    DebtDirection.owedToMe => DebtCollectionDraft(
      debtAccountId: debt.accountId,
      toAccountId: accountId,
      principal: principal,
      interest: interest,
      interestCategoryId: interestCategoryId,
      occurredOn: occurredOn,
      payee: debt.counterparty,
      memo: memo,
    ),
    DebtDirection.iOwe => DebtRepaymentDraft(
      fromAccountId: accountId,
      debtAccountId: debt.accountId,
      principal: principal,
      interest: interest,
      interestCategoryId: interestCategoryId,
      occurredOn: occurredOn,
      payee: debt.counterparty,
      memo: memo,
    ),
  };
}
