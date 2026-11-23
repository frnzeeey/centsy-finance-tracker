import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';

/// Why a reconciliation request was refused.
enum ReconciliationViolation {
  /// No live reconciliation with that id in the profile.
  notFound,

  /// No live account with that id in the profile.
  accountNotFound,

  /// The account already has a reconciliation in progress: finish or
  /// cancel it first.
  alreadyOpen,

  /// The statement date is after today.
  futureStatement,

  /// The statement date is before the account's last completed
  /// reconciliation.
  beforeLastStatement,

  /// The statement balance is in another currency than the account.
  currencyMismatch,

  /// Only a reconciliation in progress can be changed or completed.
  notOpen,

  /// Only a completed reconciliation can be undone.
  notCompleted,

  /// The cleared balance differs from the statement and no adjustment was
  /// approved.
  notBalanced,
}

final class ReconciliationException implements Exception {
  const ReconciliationException(this.violation);
  final ReconciliationViolation violation;

  @override
  String toString() => 'ReconciliationException(${violation.name})';
}

/// A reconciliation as the user sees it (display amounts: owed for a
/// liability).
final class Reconciliation {
  const Reconciliation({
    required this.id,
    required this.accountId,
    required this.statementOn,
    required this.statementBalance,
    required this.status,
    this.completedAt,
  });

  final String id;
  final String accountId;
  final CalendarDate statementOn;
  final Money statementBalance;
  final ReconciliationStatus status;

  /// UTC epoch ms, when completed.
  final int? completedAt;

  bool get isOpen => status == ReconciliationStatus.inProgress;
}

/// One account posting to tick off against the statement.
final class ReconcileItem {
  const ReconcileItem({
    required this.entryId,
    required this.transactionId,
    required this.type,
    required this.occurredOn,
    required this.amount,
    required this.cleared,
    this.payee,
    this.memo,
  });

  final String entryId;
  final String transactionId;
  final TransactionType type;
  final CalendarDate occurredOn;

  /// What it did to the account, in display terms: positive adds to the
  /// balance (or to what is owed, for a liability).
  final Money amount;
  final bool cleared;
  final String? payee;
  final String? memo;
}

/// Reconciliations (schema v7, M4.3, ADR-039). Clear statuses are written
/// by the LedgerRepository, the only writer of postings.
class ReconciliationRepository {
  ReconciliationRepository(
    this._db, {
    required this._clock,
    required this._ids,
  });

  final CentsyDatabase _db;
  final Clock _clock;
  final IdGenerator _ids;

  Future<T> transaction<T>(Future<T> Function() action) =>
      _db.transaction(action);

  /// A live reconciliation of the profile.
  Future<ReconciliationRow?> findRow(String profileId, String id) =>
      (_db.select(_db.reconciliationTable)..where(
            (r) =>
                r.id.equals(id) &
                r.profileId.equals(profileId) &
                r.deletedAt.isNull(),
          ))
          .getSingleOrNull();

  /// The account's live reconciliations, re-emitted on every change to
  /// them (screens follow it).
  Stream<List<ReconciliationRow>> watchAccount(String accountId) =>
      (_db.select(
            _db.reconciliationTable,
          )..where((r) => r.accountId.equals(accountId) & r.deletedAt.isNull()))
          .watch();

  /// The account's reconciliation in progress, if any.
  Future<Reconciliation?> openFor(AccountRef account) async {
    final row =
        await (_db.select(_db.reconciliationTable)..where(
              (r) =>
                  r.accountId.equals(account.id) &
                  r.status.equals(ReconciliationStatus.inProgress.code) &
                  r.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    return row == null ? null : toModel(row, account);
  }

  /// The account's latest completed reconciliation (by statement date).
  Future<Reconciliation?> lastCompleted(AccountRef account) async {
    final row =
        await (_db.select(_db.reconciliationTable)
              ..where(
                (r) =>
                    r.accountId.equals(account.id) &
                    r.status.equals(ReconciliationStatus.completed.code) &
                    r.deletedAt.isNull(),
              )
              ..orderBy([
                (r) => OrderingTerm.desc(r.statementOn),
                (r) => OrderingTerm.desc(r.completedAt),
              ])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : toModel(row, account);
  }

  /// Starts a reconciliation of [account]. Returns its id.
  Future<String> insert(
    String profileId,
    AccountRef account,
    CalendarDate statementOn,
    Money statementBalance,
  ) async {
    final id = _ids.newId();
    final now = _clock.nowMillis();
    await _db
        .into(_db.reconciliationTable)
        .insert(
          ReconciliationTableCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            profileId: profileId,
            accountId: account.id,
            statementOn: statementOn.toIso(),
            statementBalanceMinor: statementBalance.minorUnits,
            status: ReconciliationStatus.inProgress,
          ),
        );
    return id;
  }

  Future<void> updateStatement(
    String id,
    CalendarDate statementOn,
    Money statementBalance,
  ) => _write(
    id,
    ReconciliationTableCompanion(
      statementOn: Value(statementOn.toIso()),
      statementBalanceMinor: Value(statementBalance.minorUnits),
    ),
  );

  Future<void> markCompleted(String id) => _write(
    id,
    ReconciliationTableCompanion(
      status: const Value(ReconciliationStatus.completed),
      completedAt: Value(_clock.nowMillis()),
    ),
  );

  Future<void> markInProgress(String id) => _write(
    id,
    const ReconciliationTableCompanion(
      status: Value(ReconciliationStatus.inProgress),
      completedAt: Value(null),
    ),
  );

  Future<void> softDelete(String id) => _write(
    id,
    ReconciliationTableCompanion(deletedAt: Value(_clock.nowMillis())),
  );

  /// The account's postings on live transactions dated on or before [on]
  /// that are not reconciled yet, oldest first.
  Future<List<ReconcileItem>> items(AccountRef account, CalendarDate on) async {
    final rows = await _db
        .customSelect(
          'SELECT e.id AS entry_id, e.transaction_id, e.amount_minor, '
          'e.clear_status, e.occurred_on, t.type, t.payee, t.memo '
          'FROM ledger_entries e JOIN transactions t ON t.id = e.transaction_id '
          'WHERE e.account_id = ? AND e.is_live = 1 AND e.occurred_on <= ? '
          "AND e.clear_status <> 'reconciled' "
          'ORDER BY e.occurred_on, t.occurred_time, t.created_at, e.line_no',
          variables: [
            Variable.withString(account.id),
            Variable.withString(on.toIso()),
          ],
          readsFrom: {_db.ledgerEntryTable, _db.transactionTable},
        )
        .get();
    final types = {for (final t in TransactionType.values) t.code: t};
    return [
      for (final r in rows)
        ReconcileItem(
          entryId: r.read<String>('entry_id'),
          transactionId: r.read<String>('transaction_id'),
          type: types[r.read<String>('type')]!,
          occurredOn: CalendarDate.parse(r.read<String>('occurred_on')),
          amount: account.toDisplay(
            Money(r.read<int>('amount_minor'), account.currency),
          ),
          cleared: r.read<String>('clear_status') == ClearStatus.cleared.code,
          payee: r.read<String?>('payee'),
          memo: r.read<String?>('memo'),
        ),
    ];
  }

  /// How [reconciliation] compares with its statement.
  Future<ReconciliationProgress> progress(
    Reconciliation reconciliation,
    AccountRef account,
  ) async {
    final row = await _db
        .customSelect(
          'SELECT '
          "COALESCE(SUM(CASE WHEN clear_status = 'reconciled' "
          'THEN amount_minor END), 0) AS reconciled, '
          "COALESCE(SUM(CASE WHEN clear_status = 'cleared' AND occurred_on <= ?1 "
          'THEN amount_minor END), 0) AS cleared, '
          "COALESCE(SUM(CASE WHEN clear_status = 'uncleared' AND occurred_on <= ?1 "
          'THEN amount_minor END), 0) AS uncleared, '
          "COUNT(CASE WHEN clear_status = 'cleared' AND occurred_on <= ?1 "
          'THEN 1 END) AS cleared_n, '
          "COUNT(CASE WHEN clear_status = 'uncleared' AND occurred_on <= ?1 "
          'THEN 1 END) AS uncleared_n '
          'FROM ledger_entries WHERE account_id = ?2 AND is_live = 1',
          variables: [
            Variable.withString(reconciliation.statementOn.toIso()),
            Variable.withString(account.id),
          ],
          readsFrom: {_db.ledgerEntryTable},
        )
        .getSingle();
    Money display(String column) =>
        account.toDisplay(Money(row.read<int>(column), account.currency));
    return ReconciliationProgress(
      statementOn: reconciliation.statementOn,
      statementBalance: reconciliation.statementBalance,
      reconciledBalance: display('reconciled'),
      clearedTotal: display('cleared'),
      unclearedTotal: display('uncleared'),
      clearedCount: row.read<int>('cleared_n'),
      unclearedCount: row.read<int>('uncleared_n'),
    );
  }

  Future<void> _write(String id, ReconciliationTableCompanion changes) async {
    final row = await (_db.select(
      _db.reconciliationTable,
    )..where((r) => r.id.equals(id))).getSingle();
    final now = _clock.nowMillis();
    await (_db.update(
      _db.reconciliationTable,
    )..where((r) => r.id.equals(id))).write(
      changes.copyWith(
        updatedAt: Value(now < row.updatedAt ? row.updatedAt : now),
        version: Value(row.version + 1),
      ),
    );
  }

  /// [row] with its account (for the currency).
  Reconciliation toModel(ReconciliationRow row, AccountRef account) =>
      Reconciliation(
        id: row.id,
        accountId: row.accountId,
        statementOn: CalendarDate.parse(row.statementOn),
        statementBalance: Money(row.statementBalanceMinor, account.currency),
        status: row.status,
        completedAt: row.completedAt,
      );
}
