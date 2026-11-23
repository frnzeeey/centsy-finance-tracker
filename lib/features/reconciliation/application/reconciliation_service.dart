import 'package:centsy_engine/centsy_engine.dart';

import '../../ledger/application/ledger_service.dart';
import '../../ledger/data/ledger_repository.dart';
import '../data/reconciliation_repository.dart';

/// Checking an account against a statement (FINANCIAL_ENGINE §8, M4.3,
/// ADR-039).
///
/// 1. [start] with the statement's date and closing balance.
/// 2. Tick off the entries the statement shows ([setCleared]); [progress]
///    gives the difference left.
/// 3. [complete]: only when the cleared balance equals the statement, or
///    with an adjustment for the difference the user approved. The cleared
///    entries become `reconciled` and locked.
///
/// Reconciled transactions are changed through [editReconciled] and
/// [deleteReconciled] (after the user confirms), which put their
/// reconciliation back in progress first; [undo] does that on request.
/// Every operation is one database transaction.
class ReconciliationService {
  ReconciliationService(this._repo, this._ledgerRepo, this._ledger);

  final ReconciliationRepository _repo;
  final LedgerRepository _ledgerRepo;
  final LedgerService _ledger;

  /// The memo of an adjustment posted by [complete].
  static const adjustmentMemo = 'Reconciliation adjustment';

  /// Starts reconciling [accountId] against a statement closing on
  /// [statementOn] at [statementBalance] (display terms: owed, for a
  /// liability). Returns the reconciliation's id.
  ///
  /// The statement cannot be after [today], nor before the account's last
  /// completed reconciliation; one reconciliation at a time per account.
  Future<String> start(
    String profileId, {
    required String accountId,
    required CalendarDate statementOn,
    required Money statementBalance,
    required CalendarDate today,
  }) => _repo.transaction(() async {
    final account = await _account(profileId, accountId);
    if (await _repo.openFor(account) != null) {
      throw const ReconciliationException(ReconciliationViolation.alreadyOpen);
    }
    await _checkStatement(account, statementOn, statementBalance, today);
    return _repo.insert(profileId, account, statementOn, statementBalance);
  });

  /// Corrects the statement of a reconciliation in progress.
  Future<void> updateStatement(
    String profileId,
    String id, {
    required CalendarDate statementOn,
    required Money statementBalance,
    required CalendarDate today,
  }) => _repo.transaction(() async {
    final (rec, account) = await _requireOpen(profileId, id);
    await _checkStatement(
      account,
      statementOn,
      statementBalance,
      today,
      ignoring: rec.id,
    );
    await _repo.updateStatement(id, statementOn, statementBalance);
  });

  /// The account's reconciliation in progress, if any.
  Future<Reconciliation?> openFor(String profileId, String accountId) async =>
      _repo.openFor(await _account(profileId, accountId));

  /// The account's latest completed reconciliation, if any.
  Future<Reconciliation?> lastCompleted(
    String profileId,
    String accountId,
  ) async => _repo.lastCompleted(await _account(profileId, accountId));

  /// A live reconciliation of the profile.
  Future<Reconciliation> find(String profileId, String id) async =>
      (await _require(profileId, id)).$1;

  /// The entries to tick off: not reconciled yet, dated on or before the
  /// statement.
  Future<List<ReconcileItem>> items(String profileId, String id) async {
    final (rec, account) = await _require(profileId, id);
    return _repo.items(account, rec.statementOn);
  }

  /// How the cleared entries compare with the statement.
  Future<ReconciliationProgress> progress(String profileId, String id) async {
    final (rec, account) = await _require(profileId, id);
    return _repo.progress(rec, account);
  }

  /// Ticks entries [entryIds] off (or back on). Only entries of the
  /// reconciliation's account that are not reconciled change. Returns how
  /// many did.
  Future<int> setCleared(
    String profileId,
    String id,
    Iterable<String> entryIds, {
    required bool cleared,
  }) => _repo.transaction(() async {
    final (_, account) = await _requireOpen(profileId, id);
    return _ledgerRepo.setCleared(account.id, entryIds, cleared: cleared);
  });

  /// Completes the reconciliation: its cleared entries dated on or before
  /// the statement become `reconciled`.
  ///
  /// When the cleared balance differs from the statement, [adjust] (the
  /// user approved it) first records an adjustment for the difference on
  /// the statement date, cleared with the rest; without it,
  /// [ReconciliationViolation.notBalanced]. Returns the adjustment's
  /// transaction id, or null when none was needed.
  Future<String?> complete(
    String profileId,
    String id, {
    bool adjust = false,
  }) => _repo.transaction(() async {
    final (rec, account) = await _requireOpen(profileId, id);
    final p = await _repo.progress(rec, account);
    String? adjustment;
    if (!p.isBalanced) {
      if (!adjust) {
        throw const ReconciliationException(
          ReconciliationViolation.notBalanced,
        );
      }
      adjustment = await _ledger.record(
        profileId,
        AdjustmentDraft(
          accountId: account.id,
          delta: p.difference,
          occurredOn: rec.statementOn,
          memo: adjustmentMemo,
        ),
      );
      await _ledgerRepo.clearTransactionOn(adjustment, account.id);
    }
    await _repo.markCompleted(id);
    await _ledgerRepo.markReconciled(account.id, rec.statementOn, id);
    return adjustment;
  });

  /// Stops a reconciliation in progress. Ticked entries stay cleared, so
  /// a new one starts where this one left off.
  Future<void> cancel(String profileId, String id) =>
      _repo.transaction(() async {
        await _requireOpen(profileId, id);
        await _repo.softDelete(id);
      });

  /// Undoes a completed reconciliation: its entries go back to cleared,
  /// and it is in progress again (or, when it is not the account's latest
  /// or another one is in progress, removed).
  Future<void> undo(String profileId, String id) => _repo.transaction(() async {
    final (rec, account) = await _require(profileId, id);
    if (rec.isOpen) {
      throw const ReconciliationException(ReconciliationViolation.notCompleted);
    }
    await _unreconcile(rec, account);
  });

  /// Edits transaction [transactionId] although some of its entries are
  /// reconciled (the user confirmed): every reconciliation it belongs to
  /// is undone first ([undo]), in the same database transaction.
  Future<void> editReconciled(
    String profileId,
    String transactionId,
    TransactionDraft draft,
  ) => unlockThen(
    profileId,
    transactionId,
    () => _ledger.edit(profileId, transactionId, draft),
  );

  /// Deletes transaction [transactionId] although some of its entries are
  /// reconciled (the user confirmed); like [editReconciled]. Undoable with
  /// `LedgerService.restore`, which brings its entries back cleared.
  Future<void> deleteReconciled(String profileId, String transactionId) =>
      unlockThen(
        profileId,
        transactionId,
        () => _ledger.delete(profileId, transactionId),
      );

  /// Runs [change] to transaction [transactionId] (an edit made by another
  /// service, such as a debt payment's) after undoing every reconciliation
  /// it belongs to, all in one database transaction: if [change] fails,
  /// the reconciliations stay as they were.
  Future<T> unlockThen<T>(
    String profileId,
    String transactionId,
    Future<T> Function() change,
  ) => _repo.transaction(() async {
    await _unlock(profileId, transactionId);
    return change();
  });

  Future<void> _unlock(String profileId, String transactionId) async {
    if (await _ledgerRepo.findTransaction(profileId, transactionId) == null) {
      throw const LedgerValidationException(
        LedgerViolation.missingReference,
        'transaction',
      );
    }
    for (final id in await _ledgerRepo.reconciliationsOf(transactionId)) {
      final (rec, account) = await _require(profileId, id);
      await _unreconcile(rec, account);
    }
  }

  /// Entries back to cleared; the reconciliation back in progress when it
  /// is the account's latest and none is open, else removed. (Reopening an
  /// older one would count later reconciled entries in its balance.)
  Future<void> _unreconcile(Reconciliation rec, AccountRef account) async {
    await _ledgerRepo.unmarkReconciled(rec.id);
    final latest = await _repo.lastCompleted(account);
    if (latest?.id == rec.id && await _repo.openFor(account) == null) {
      await _repo.markInProgress(rec.id);
    } else {
      await _repo.softDelete(rec.id);
    }
  }

  Future<void> _checkStatement(
    AccountRef account,
    CalendarDate statementOn,
    Money statementBalance,
    CalendarDate today, {
    String? ignoring,
  }) async {
    if (statementBalance.currency != account.currency) {
      throw const ReconciliationException(
        ReconciliationViolation.currencyMismatch,
      );
    }
    if (statementOn.isAfter(today)) {
      throw const ReconciliationException(
        ReconciliationViolation.futureStatement,
      );
    }
    final last = await _repo.lastCompleted(account);
    if (last != null &&
        last.id != ignoring &&
        statementOn.isBefore(last.statementOn)) {
      throw const ReconciliationException(
        ReconciliationViolation.beforeLastStatement,
      );
    }
  }

  Future<AccountRef> _account(String profileId, String accountId) async {
    final refs = await _ledgerRepo.loadRefs(
      profileId,
      accountIds: {accountId},
      categoryIds: const {},
    );
    final account = refs.account(accountId);
    if (account == null || account.profileId != profileId) {
      throw const ReconciliationException(
        ReconciliationViolation.accountNotFound,
      );
    }
    return account;
  }

  Future<(Reconciliation, AccountRef)> _require(
    String profileId,
    String id,
  ) async {
    final row = await _repo.findRow(profileId, id);
    if (row == null) {
      throw const ReconciliationException(ReconciliationViolation.notFound);
    }
    final account = await _account(profileId, row.accountId);
    return (_repo.toModel(row, account), account);
  }

  Future<(Reconciliation, AccountRef)> _requireOpen(
    String profileId,
    String id,
  ) async {
    final found = await _require(profileId, id);
    if (!found.$1.isOpen) {
      throw const ReconciliationException(ReconciliationViolation.notOpen);
    }
    return found;
  }
}
