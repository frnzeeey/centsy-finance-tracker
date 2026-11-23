import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';

/// The only code that writes transactions and ledger entries.
///
/// Accepts [JournalEntry] only, which cannot be unbalanced. After every write
/// it re-checks the balance in SQL inside the same database transaction (a
/// second line of defence: a failure rolls everything back).
///
/// Callers should wrap read-validate-write sequences in [transaction] so
/// references cannot change between validation and write.
class LedgerRepository {
  LedgerRepository(this._db, {required this._clock, required this._ids});

  final CentsyDatabase _db;
  final Clock _clock;
  final IdGenerator _ids;

  Future<T> transaction<T>(Future<T> Function() action) =>
      _db.transaction(action);

  /// References for building a draft: the requested live accounts and
  /// categories, plus the profile's system categories.
  Future<LedgerRefs> loadRefs(
    String profileId, {
    required Set<String> accountIds,
    required Set<String> categoryIds,
  }) async {
    final accounts = accountIds.isEmpty
        ? const <AccountRow>[]
        : await (_db.select(
            _db.accountTable,
          )..where((a) => a.id.isIn(accountIds) & a.deletedAt.isNull())).get();
    final categories =
        await (_db.select(_db.categoryTable)..where(
              (c) =>
                  c.deletedAt.isNull() &
                  (c.id.isIn(categoryIds) |
                      (c.profileId.equals(profileId) &
                          c.systemKey.isNotNull())),
            ))
            .get();
    return MapLedgerRefs(
      accounts: [
        for (final a in accounts)
          AccountRef(
            id: a.id,
            profileId: a.profileId,
            kind: a.kind,
            currency: Currencies.byCode(a.currencyCode),
          ),
      ],
      categories: [
        for (final c in categories)
          CategoryRef(
            id: c.id,
            profileId: c.profileId,
            kind: c.kind,
            systemKey: c.systemKey,
          ),
      ],
    );
  }

  Future<TransactionRow?> findTransaction(
    String profileId,
    String id, {
    bool includeDeleted = false,
  }) =>
      (_db.select(_db.transactionTable)..where(
            (t) =>
                t.id.equals(id) &
                t.profileId.equals(profileId) &
                (includeDeleted ? const Constant(true) : t.deletedAt.isNull()),
          ))
          .getSingleOrNull();

  Future<bool> hasReconciledEntries(String transactionId) async {
    final row =
        await (_db.selectOnly(_db.ledgerEntryTable)
              ..addColumns([_db.ledgerEntryTable.id])
              ..where(
                _db.ledgerEntryTable.transactionId.equals(transactionId) &
                    _db.ledgerEntryTable.clearStatus.equals(
                      ClearStatus.reconciled.code,
                    ),
              )
              ..limit(1))
            .getSingleOrNull();
    return row != null;
  }

  /// Inserts a new transaction and its postings. Returns the new id.
  ///
  /// A recurring occurrence passes its deterministic [id] and its
  /// [occurrence] (template id and key); the UNIQUE key stops a second copy.
  Future<String> insert(
    String profileId,
    JournalEntry entry, {
    String? id,
    ({String templateId, String key})? occurrence,
  }) => _db.transaction(() async {
    final txId = id ?? _ids.newId();
    final now = _clock.nowMillis();
    await _db
        .into(_db.transactionTable)
        .insert(
          TransactionTableCompanion.insert(
            id: txId,
            createdAt: now,
            updatedAt: now,
            profileId: profileId,
            type: entry.type,
            occurredOn: entry.occurredOn.toIso(),
            occurredTime: Value(entry.occurredTime?.toHm()),
            payee: Value(entry.payee),
            memo: Value(entry.memo),
            status: Value(entry.status),
            refundOfId: Value(entry.refundOfId),
            recurringTemplateId: Value(occurrence?.templateId),
            recurringOccurrenceKey: Value(occurrence?.key),
          ),
        );
    await _insertPostings(txId, entry);
    await _verifyBalanced(txId);
    return txId;
  });

  /// Replaces a live transaction's fields and postings atomically and bumps
  /// its version.
  ///
  /// An account posting stays `cleared` when the old postings had a
  /// cleared one on the same account for the same amount (each old posting
  /// keeps at most one new one cleared); any other comes back `uncleared`,
  /// since it no longer matches what a statement showed (ADR-039).
  /// Reconciled postings are never replaced: callers refuse
  /// ([LedgerViolation.reconciledLocked]) or unreconcile them first.
  Future<void> replace(String profileId, String id, JournalEntry entry) =>
      _db.transaction(() async {
        final existing = await findTransaction(profileId, id);
        if (existing == null) {
          throw const LedgerValidationException(
            LedgerViolation.missingReference,
            'transaction',
          );
        }
        if (await hasReconciledEntries(id)) {
          throw const LedgerValidationException(
            LedgerViolation.reconciledLocked,
          );
        }
        final wasCleared = [
          for (final e
              in await (_db.select(_db.ledgerEntryTable)..where(
                    (e) =>
                        e.transactionId.equals(id) &
                        e.clearStatus.equals(ClearStatus.cleared.code),
                  ))
                  .get())
            (e.accountId, e.amountMinor),
        ];
        await (_db.delete(
          _db.ledgerEntryTable,
        )..where((e) => e.transactionId.equals(id))).go();
        await (_db.update(
          _db.transactionTable,
        )..where((t) => t.id.equals(id))).write(
          TransactionTableCompanion(
            type: Value(entry.type),
            occurredOn: Value(entry.occurredOn.toIso()),
            occurredTime: Value(entry.occurredTime?.toHm()),
            payee: Value(entry.payee),
            memo: Value(entry.memo),
            status: Value(entry.status),
            refundOfId: Value(entry.refundOfId),
            updatedAt: Value(_monotonicNow(existing.updatedAt)),
            version: Value(existing.version + 1),
          ),
        );
        await _insertPostings(id, entry, cleared: wasCleared);
        await _verifyBalanced(id);
      });

  /// Soft-deletes (or restores, with [deleted] false) a transaction.
  /// Returns false if it was already in that state.
  Future<bool> setDeleted(
    String profileId,
    String id, {
    required bool deleted,
  }) => _db.transaction(() async {
    final existing = await findTransaction(profileId, id, includeDeleted: true);
    if (existing == null) {
      throw const LedgerValidationException(
        LedgerViolation.missingReference,
        'transaction',
      );
    }
    if ((existing.deletedAt != null) == deleted) return false;
    final now = _monotonicNow(existing.updatedAt);
    await (_db.update(
      _db.transactionTable,
    )..where((t) => t.id.equals(id))).write(
      TransactionTableCompanion(
        deletedAt: Value(deleted ? now : null),
        updatedAt: Value(now),
        version: Value(existing.version + 1),
      ),
    );
    return true;
  });

  /// Ledger balance of an account from live transactions dated on or
  /// before [asOf] (all dates if null). Full calculation services are M2.4.
  Future<Money> ledgerBalance(
    String accountId,
    Currency currency, {
    CalendarDate? asOf,
  }) async {
    final row = await _db
        .customSelect(
          'SELECT COALESCE(SUM(e.amount_minor), 0) AS s FROM ledger_entries e '
          'JOIN transactions t ON t.id = e.transaction_id '
          'WHERE e.account_id = ? AND t.deleted_at IS NULL '
          'AND (? IS NULL OR t.occurred_on <= ?)',
          variables: [
            Variable.withString(accountId),
            Variable<String>(asOf?.toIso()),
            Variable<String>(asOf?.toIso()),
          ],
          readsFrom: {_db.ledgerEntryTable, _db.transactionTable},
        )
        .getSingle();
    return Money(row.read<int>('s'), currency);
  }

  // Clear statuses (reconciliation, M4.3, ADR-039). Postings are part of
  // their transaction's aggregate, so each change bumps the transaction's
  // version and updated_at for sync, like any other edit.

  /// Marks the account postings [entryIds] of [accountId] on live
  /// transactions `cleared` (or `uncleared`). Reconciled postings and
  /// postings of other accounts are left alone. Returns how many changed.
  Future<int> setCleared(
    String accountId,
    Iterable<String> entryIds, {
    required bool cleared,
  }) {
    final ids = entryIds.toSet().toList();
    if (ids.isEmpty) return Future.value(0);
    final to = cleared ? ClearStatus.cleared : ClearStatus.uncleared;
    final from = cleared ? ClearStatus.uncleared : ClearStatus.cleared;
    return _changeStatus(
      'account_id = ? AND is_live = 1 AND clear_status = ? AND id IN '
      '(${List.filled(ids.length, '?').join(', ')})',
      [accountId, from.code, ...ids],
      to: to,
    );
  }

  /// Marks the account postings of transaction [transactionId] on
  /// [accountId] cleared (a reconciliation's adjustment).
  Future<int> clearTransactionOn(String transactionId, String accountId) =>
      _changeStatus(
        'account_id = ? AND transaction_id = ? AND clear_status = ?',
        [accountId, transactionId, ClearStatus.uncleared.code],
        to: ClearStatus.cleared,
      );

  /// Marks every cleared posting of [accountId] on a live transaction dated
  /// on or before [on] reconciled by [reconciliationId] (which must already
  /// be completed: trigger). Returns how many.
  Future<int> markReconciled(
    String accountId,
    CalendarDate on,
    String reconciliationId,
  ) => _changeStatus(
    'account_id = ? AND is_live = 1 AND clear_status = ? AND occurred_on <= ?',
    [accountId, ClearStatus.cleared.code, on.toIso()],
    to: ClearStatus.reconciled,
    reconciliationId: reconciliationId,
  );

  /// Puts the postings reconciled by [reconciliationId] back to cleared.
  Future<int> unmarkReconciled(String reconciliationId) => _changeStatus(
    'reconciliation_id = ?',
    [reconciliationId],
    to: ClearStatus.cleared,
  );

  /// The reconciliations that matched any of [transactionId]'s postings.
  Future<Set<String>> reconciliationsOf(String transactionId) async => {
    for (final r
        in await _db
            .customSelect(
              'SELECT DISTINCT reconciliation_id AS r FROM ledger_entries '
              'WHERE transaction_id = ? AND reconciliation_id IS NOT NULL',
              variables: [Variable.withString(transactionId)],
              readsFrom: {_db.ledgerEntryTable},
            )
            .get())
      r.read<String>('r'),
  };

  Future<int> _changeStatus(
    String where,
    List<String> args, {
    required ClearStatus to,
    String? reconciliationId,
  }) => _db.transaction(() async {
    final vars = [for (final a in args) Variable.withString(a)];
    // The transactions first: the condition still matches before the change.
    await _db.customUpdate(
      'UPDATE transactions SET version = version + 1, '
      'updated_at = max(updated_at, ?) WHERE id IN '
      '(SELECT transaction_id FROM ledger_entries WHERE $where)',
      variables: [Variable.withInt(_clock.nowMillis()), ...vars],
      updates: {_db.transactionTable},
    );
    return _db.customUpdate(
      'UPDATE ledger_entries SET clear_status = ?, reconciliation_id = ? '
      'WHERE $where',
      variables: [
        Variable.withString(to.code),
        Variable<String>(reconciliationId),
        ...vars,
      ],
      updates: {_db.ledgerEntryTable},
      updateKind: UpdateKind.update,
    );
  });

  /// Inserts [entry]'s postings. Account postings matching one of
  /// [cleared] (account, ledger amount) are written `cleared`, each match
  /// used once.
  Future<void> _insertPostings(
    String transactionId,
    JournalEntry entry, {
    List<(String?, int)> cleared = const [],
  }) {
    final left = [...cleared];
    bool takeCleared(Posting p) =>
        p.accountId != null && left.remove((p.accountId, p.amount.minorUnits));
    return _db.batch((b) {
      b.insertAll(_db.ledgerEntryTable, [
        for (final (i, p) in entry.postings.indexed)
          LedgerEntryTableCompanion.insert(
            clearStatus: takeCleared(p)
                ? const Value(ClearStatus.cleared)
                : const Value.absent(),
            id: _ids.newId(),
            transactionId: transactionId,
            lineNo: i,
            accountId: Value(p.accountId),
            categoryId: Value(p.categoryId),
            amountMinor: p.amount.minorUnits,
            currencyCode: p.amount.currency.code,
            memo: Value(p.memo),
            // Copies of the (live) parent, checked by trigger (ADR-020).
            occurredOn: entry.occurredOn.toIso(),
            isLive: true,
          ),
      ]);
    });
  }

  /// Second line of defence for invariant L1, inside the write transaction.
  Future<void> _verifyBalanced(String transactionId) async {
    final bad = await _db
        .customSelect(
          'SELECT currency_code FROM ledger_entries WHERE transaction_id = ? '
          'GROUP BY currency_code HAVING SUM(amount_minor) <> 0',
          variables: [Variable.withString(transactionId)],
        )
        .get();
    final count = await _db
        .customSelect(
          'SELECT count(*) AS c FROM ledger_entries WHERE transaction_id = ?',
          variables: [Variable.withString(transactionId)],
        )
        .getSingle();
    if (bad.isNotEmpty || count.read<int>('c') < 2) {
      throw StateError('Ledger invariant violated for $transactionId');
    }
  }

  /// Device clocks can go backwards; `updated_at` must not (CHECK).
  int _monotonicNow(int previous) => max(_clock.nowMillis(), previous);
}
