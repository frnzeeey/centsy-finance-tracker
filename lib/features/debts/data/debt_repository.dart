import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';

/// Why a debt write was refused.
enum DebtViolation {
  /// Name of the person or lender empty or longer than 100 characters.
  invalidCounterparty,

  /// An amount zero, negative, or in another currency than the debt.
  invalidAmount,

  /// Interest rate below 0 % or above 1000 % a year.
  invalidInterestRate,

  /// Notes longer than 1000 characters.
  invalidNotes,

  /// No live debt with that id in the profile, or a transaction that is
  /// not one of its payments.
  notFound,

  /// It has history: archive it instead, so the history stays complete.
  inUse,
}

final class DebtValidationException implements Exception {
  const DebtValidationException(this.violation);
  final DebtViolation violation;

  @override
  String toString() => 'DebtValidationException(${violation.name})';
}

/// A debt with its figures from the ledger (ADR-037), in display terms.
final class DebtState {
  const DebtState({
    required this.id,
    required this.accountId,
    required this.direction,
    required this.counterparty,
    required this.principal,
    required this.repaid,
    required this.interest,
    required this.isArchived,
    this.interestRateBps,
    this.dueOn,
    this.notes,
  });

  final String id;

  /// The receivable or loan account holding it.
  final String accountId;
  final DebtDirection direction;
  final String counterparty;

  /// Lent or borrowed: the increases of the account (live postings).
  final Money principal;

  /// Paid back: the decreases of the account.
  final Money repaid;

  /// Interest paid or received with its repayments.
  final Money interest;

  /// The account is archived (settled debts are archived to file them).
  final bool isArchived;
  final int? interestRateBps;
  final CalendarDate? dueOn;
  final String? notes;

  Currency get currency => principal.currency;

  /// Still owed (negative when overpaid); the account's display balance.
  Money get outstanding => principal - repaid;

  DebtProgress progress(CalendarDate today) => const DebtCalculator().progress(
    principal: principal,
    repaid: repaid,
    interest: interest,
    today: today,
    dueOn: dueOn,
  );
}

/// One repayment of a debt, as recorded (to edit it).
final class DebtPayment {
  const DebtPayment({
    required this.transactionId,
    required this.accountId,
    required this.principal,
    required this.occurredOn,
    this.interest,
    this.interestCategoryId,
    this.memo,
  });

  final String transactionId;

  /// Where the money came from (you owe) or went to (owed to you).
  final String accountId;
  final Money principal;
  final CalendarDate occurredOn;
  final Money? interest;
  final String? interestCategoryId;
  final String? memo;
}

/// Debts (schema v5): who owes whom, on top of receivable and loan
/// accounts. Money moves only through the ledger (DebtService).
class DebtRepository {
  DebtRepository(this._db, {required this._clock, required this._ids});

  final CentsyDatabase _db;
  final Clock _clock;
  final IdGenerator _ids;

  // Increases and decreases of the account, and the category part of its
  // repayment transactions (interest). Live postings of any date, like the
  // account's card.
  static const _select =
      'SELECT d.*, a.currency_code, a.is_archived, '
      ' (SELECT COALESCE(SUM(e.amount_minor), 0) FROM ledger_entries e '
      '  WHERE e.account_id = d.account_id AND e.is_live = 1 '
      '    AND e.amount_minor > 0) AS plus, '
      ' (SELECT COALESCE(SUM(-e.amount_minor), 0) FROM ledger_entries e '
      '  WHERE e.account_id = d.account_id AND e.is_live = 1 '
      '    AND e.amount_minor < 0) AS minus, '
      ' (SELECT COALESCE(SUM(c.amount_minor), 0) FROM ledger_entries c '
      '  JOIN transactions t ON t.id = c.transaction_id '
      '  WHERE c.category_id IS NOT NULL AND c.is_live = 1 '
      "    AND t.type IN ('debt_repay', 'debt_collect') "
      '    AND EXISTS (SELECT 1 FROM ledger_entries x '
      '      WHERE x.transaction_id = c.transaction_id '
      '        AND x.account_id = d.account_id)) AS interest '
      'FROM debts d JOIN accounts a ON a.id = d.account_id '
      'WHERE d.profile_id = ? AND d.deleted_at IS NULL '
      '  AND a.deleted_at IS NULL';

  Set<ResultSetImplementation<dynamic, dynamic>> get _reads => {
    _db.debtTable,
    _db.accountTable,
    _db.ledgerEntryTable,
    _db.transactionTable,
  };

  /// Every live debt of the profile (archived too), oldest first.
  Stream<List<DebtState>> watch(String profileId) => _db
      .customSelect(
        '$_select ORDER BY d.created_at, d.id',
        variables: [Variable.withString(profileId)],
        readsFrom: _reads,
      )
      .watch()
      .map((rows) => [for (final r in rows) _state(r)]);

  Future<DebtState?> find(String profileId, String id) async {
    final row = await _db
        .customSelect(
          '$_select AND d.id = ?',
          variables: [Variable.withString(profileId), Variable.withString(id)],
          readsFrom: _reads,
        )
        .getSingleOrNull();
    return row == null ? null : _state(row);
  }

  /// The debt held by account [accountId], if any.
  Future<DebtState?> findByAccount(String profileId, String accountId) async {
    final row = await _db
        .customSelect(
          '$_select AND d.account_id = ?',
          variables: [
            Variable.withString(profileId),
            Variable.withString(accountId),
          ],
          readsFrom: _reads,
        )
        .getSingleOrNull();
    return row == null ? null : _state(row);
  }

  DebtState _state(QueryRow r) {
    final currency = Currencies.byCode(r.read<String>('currency_code'));
    final direction = enumFromCode(
      DebtDirection.values,
      r.read<String>('direction'),
    );
    final owedToMe = direction == DebtDirection.owedToMe;
    final plus = Money(r.read<int>('plus'), currency);
    final minus = Money(r.read<int>('minus'), currency);
    // Expense interest is positive, income interest negative.
    final interest = r.read<int>('interest');
    final dueOn = r.read<String?>('due_on');
    return DebtState(
      id: r.read<String>('id'),
      accountId: r.read<String>('account_id'),
      direction: direction,
      counterparty: r.read<String>('counterparty'),
      principal: owedToMe ? plus : minus,
      repaid: owedToMe ? minus : plus,
      interest: Money(owedToMe ? -interest : interest, currency),
      isArchived: r.read<bool>('is_archived'),
      interestRateBps: r.read<int?>('interest_rate_bps'),
      dueOn: dueOn == null ? null : CalendarDate.parse(dueOn),
      notes: r.read<String?>('notes'),
    );
  }

  /// Repayment [transactionId] of the debt on [debtAccountId]: its account,
  /// principal and interest. Null when it is not one (or is deleted).
  Future<DebtPayment?> findPayment(
    String profileId,
    String debtAccountId,
    String transactionId,
  ) async {
    final tx =
        await (_db.select(_db.transactionTable)..where(
              (t) =>
                  t.id.equals(transactionId) &
                  t.profileId.equals(profileId) &
                  t.deletedAt.isNull() &
                  t.type.isInValues([
                    TransactionType.debtRepay,
                    TransactionType.debtCollect,
                  ]),
            ))
            .getSingleOrNull();
    if (tx == null) return null;
    final entries = await (_db.select(
      _db.ledgerEntryTable,
    )..where((e) => e.transactionId.equals(transactionId))).get();
    final debt = entries.where((e) => e.accountId == debtAccountId).firstOrNull;
    final other = entries
        .where((e) => e.accountId != null && e.accountId != debtAccountId)
        .firstOrNull;
    if (debt == null || other == null) return null;
    final category = entries.where((e) => e.categoryId != null).firstOrNull;
    final currency = Currencies.byCode(debt.currencyCode);
    return DebtPayment(
      transactionId: transactionId,
      accountId: other.accountId!,
      principal: Money(debt.amountMinor.abs(), currency),
      occurredOn: CalendarDate.parse(tx.occurredOn),
      interest: category == null
          ? null
          : Money(category.amountMinor.abs(), currency),
      interestCategoryId: category?.categoryId,
      memo: tx.memo,
    );
  }

  /// Adds the debt row on account [accountId] (DebtService creates both).
  Future<String> create({
    required String profileId,
    required String accountId,
    required DebtDirection direction,
    required String counterparty,
    int? interestRateBps,
    CalendarDate? dueOn,
    String? notes,
  }) async {
    final name = validCounterparty(counterparty);
    _checkDetails(interestRateBps, notes);
    final id = _ids.newId();
    final now = _clock.nowMillis();
    await _db
        .into(_db.debtTable)
        .insert(
          DebtTableCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            profileId: profileId,
            accountId: accountId,
            direction: direction,
            counterparty: name,
            interestRateBps: Value(interestRateBps),
            dueOn: Value(dueOn?.toIso()),
            notes: Value(_blankToNull(notes)),
          ),
        );
    return id;
  }

  /// Replaces the details; the direction and account stay as created.
  /// Returns the account id (its name follows the counterparty).
  Future<String> update({
    required String profileId,
    required String id,
    required String counterparty,
    int? interestRateBps,
    CalendarDate? dueOn,
    String? notes,
  }) => _db.transaction(() async {
    final row = await _require(profileId, id);
    final name = validCounterparty(counterparty);
    _checkDetails(interestRateBps, notes);
    await _write(
      row,
      DebtTableCompanion(
        counterparty: Value(name),
        interestRateBps: Value(interestRateBps),
        dueOn: Value(dueOn?.toIso()),
        notes: Value(_blankToNull(notes)),
      ),
    );
    return row.accountId;
  });

  /// Soft-deletes debt [id] (DebtService deletes its account with it).
  Future<void> delete(String profileId, String id) => _db.transaction(() async {
    final row = await _require(profileId, id);
    await _write(row, DebtTableCompanion(deletedAt: Value(_clock.nowMillis())));
  });

  /// The live row of debt [id], or [DebtViolation.notFound].
  Future<DebtRow> require(String profileId, String id) =>
      _require(profileId, id);

  Future<DebtRow> _require(String profileId, String id) async {
    final row =
        await (_db.select(_db.debtTable)..where(
              (d) =>
                  d.id.equals(id) &
                  d.profileId.equals(profileId) &
                  d.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (row == null) {
      throw const DebtValidationException(DebtViolation.notFound);
    }
    return row;
  }

  Future<void> _write(DebtRow row, DebtTableCompanion changes) async {
    final now = _clock.nowMillis();
    await (_db.update(_db.debtTable)..where((d) => d.id.equals(row.id))).write(
      changes.copyWith(
        updatedAt: Value(now < row.updatedAt ? row.updatedAt : now),
        version: Value(row.version + 1),
      ),
    );
  }

  /// The trimmed name, or [DebtViolation.invalidCounterparty].
  static String validCounterparty(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 100) {
      throw const DebtValidationException(DebtViolation.invalidCounterparty);
    }
    return trimmed;
  }

  static void _checkDetails(int? interestRateBps, String? notes) {
    if (interestRateBps != null &&
        (interestRateBps < 0 || interestRateBps > 100000)) {
      throw const DebtValidationException(DebtViolation.invalidInterestRate);
    }
    if (notes != null && notes.trim().length > 1000) {
      throw const DebtValidationException(DebtViolation.invalidNotes);
    }
  }

  static String? _blankToNull(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();
}
