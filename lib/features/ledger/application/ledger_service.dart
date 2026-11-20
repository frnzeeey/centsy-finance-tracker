import 'package:centsy_engine/centsy_engine.dart';

import '../data/ledger_repository.dart';

/// Public API for recording money movements (FINANCIAL_ENGINE §3).
///
/// Every operation runs as one database transaction: load references,
/// build a balanced [JournalEntry] with [JournalBuilder], write. Invalid
/// input throws [LedgerValidationException] and writes nothing.
class LedgerService {
  LedgerService(this._repo, {this._builder = const JournalBuilder()});

  final LedgerRepository _repo;
  final JournalBuilder _builder;

  /// Records [draft]. Returns the new transaction id.
  Future<String> record(String profileId, TransactionDraft draft) =>
      _repo.transaction(() async {
        final entry = await _build(profileId, draft);
        await _checkRefundTarget(profileId, entry);
        return _repo.insert(profileId, entry);
      });

  /// Replaces transaction [id] with [draft] (type may change).
  Future<void> edit(String profileId, String id, TransactionDraft draft) =>
      _repo.transaction(() async {
        await _requireEditable(profileId, id);
        final entry = await _build(profileId, draft);
        if (entry.refundOfId == id) {
          throw const LedgerValidationException(
            LedgerViolation.invalidRefundTarget,
            'a refund cannot refund itself',
          );
        }
        await _checkRefundTarget(profileId, entry);
        await _repo.replace(profileId, id, entry);
      });

  /// Soft-deletes transaction [id] (undoable with [restore]).
  Future<void> delete(String profileId, String id) =>
      _repo.transaction(() async {
        await _requireEditable(profileId, id);
        await _repo.setDeleted(profileId, id, deleted: true);
      });

  /// Undoes [delete].
  Future<void> restore(String profileId, String id) =>
      _repo.setDeleted(profileId, id, deleted: false);

  /// Records an adjustment so the account's display balance as of [on]
  /// becomes [displayTarget]. Returns null if no change was needed.
  Future<String?> adjustBalanceTo(
    String profileId,
    String accountId,
    Money displayTarget, {
    required CalendarDate on,
    String? memo,
  }) => _repo.transaction(() async {
    final refs = await _repo.loadRefs(
      profileId,
      accountIds: {accountId},
      categoryIds: const {},
    );
    final account = refs.account(accountId);
    if (account == null) {
      throw const LedgerValidationException(
        LedgerViolation.missingReference,
        'account',
      );
    }
    if (displayTarget.currency != account.currency) {
      throw const LedgerValidationException(LedgerViolation.currencyMismatch);
    }
    final current = account.toDisplay(
      await _repo.ledgerBalance(accountId, account.currency, asOf: on),
    );
    final delta = displayTarget - current;
    if (delta.isZero) return null;
    final entry = _builder.build(
      AdjustmentDraft(
        accountId: accountId,
        delta: delta,
        occurredOn: on,
        memo: memo,
      ),
      refs,
      profileId: profileId,
    );
    return _repo.insert(profileId, entry);
  });

  Future<JournalEntry> _build(String profileId, TransactionDraft draft) async {
    final refs = await _repo.loadRefs(
      profileId,
      accountIds: draft.accountIds,
      categoryIds: draft.categoryIds,
    );
    return _builder.build(draft, refs, profileId: profileId);
  }

  Future<void> _requireEditable(String profileId, String id) async {
    final existing = await _repo.findTransaction(profileId, id);
    if (existing == null) {
      throw const LedgerValidationException(
        LedgerViolation.missingReference,
        'transaction',
      );
    }
    if (await _repo.hasReconciledEntries(id)) {
      throw const LedgerValidationException(LedgerViolation.reconciledLocked);
    }
  }

  Future<void> _checkRefundTarget(String profileId, JournalEntry entry) async {
    final targetId = entry.refundOfId;
    if (targetId == null) return;
    final target = await _repo.findTransaction(profileId, targetId);
    if (target == null || target.type != TransactionType.expense) {
      throw const LedgerValidationException(
        LedgerViolation.invalidRefundTarget,
        'refund must point to a live expense',
      );
    }
  }
}
