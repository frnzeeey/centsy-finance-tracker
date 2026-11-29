import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';
import '../../entitlements/entitlement_service.dart';

/// Why an account write was refused.
enum AccountViolation {
  /// Name empty or longer than 100 characters.
  invalidName,

  /// Credit limit / statement day / due day / payment reminder on a
  /// non-card account, or invalid values for them (days 1..31, reminder
  /// 0..30 days before).
  invalidCardDetails,

  /// No live account with that id in the profile.
  notFound,

  /// Postings reference it (live or deleted-but-restorable): archive it
  /// instead, so history always points at a live account.
  inUse,

  /// The plan's limit of active asset accounts is reached
  /// (EntitlementService, decision D-1): archive one first.
  limitReached,
}

final class AccountValidationException implements Exception {
  const AccountValidationException(this.violation);
  final AccountViolation violation;

  @override
  String toString() => 'AccountValidationException(${violation.name})';
}

/// Accounts of a profile. Kind and currency are fixed at creation: they
/// decide how postings are read (asset vs liability, currency of every
/// entry), so changing them would rewrite history.
class AccountRepository {
  AccountRepository(
    this._db, {
    required this._clock,
    required this._ids,
    this._entitlements = const EntitlementService(),
  });

  final CentsyDatabase _db;
  final Clock _clock;
  final IdGenerator _ids;
  final EntitlementService _entitlements;

  /// Accounts counted against the plan's limit: live, not archived, of a
  /// counted kind (EntitlementService.countedAccountKinds).
  Future<int> activeCount(String profileId) async {
    final kinds = EntitlementService.countedAccountKinds.map((k) => k.code);
    final row = await _db
        .customSelect(
          'SELECT COUNT(*) AS n FROM accounts WHERE profile_id = ? '
          'AND deleted_at IS NULL AND is_archived = 0 '
          'AND kind IN (${List.filled(kinds.length, '?').join(', ')})',
          variables: [
            Variable.withString(profileId),
            for (final k in kinds) Variable.withString(k),
          ],
          readsFrom: {_db.accountTable},
        )
        .getSingle();
    return row.read<int>('n');
  }

  /// Refuses one more active [kind] account past the plan's limit.
  Future<void> _checkLimit(String profileId, AccountKind kind) async {
    if (!EntitlementService.countedAccountKinds.contains(kind)) return;
    if (!_entitlements.canCreate(
      Feature.activeAccounts,
      await activeCount(profileId),
    )) {
      throw const AccountValidationException(AccountViolation.limitReached);
    }
  }

  /// Creates an account; a counted kind past the plan's limit is refused
  /// ([AccountViolation.limitReached]).
  Future<String> create({
    required String profileId,
    required String name,
    required AccountKind kind,
    required Currency currency,
    bool? isSpendable,
    bool includeInNetWorth = true,
    String? institution,
    int? color,
    Money? creditLimit,
    int? statementDay,
    int? dueDay,
    int? dueReminderDays,
  }) async {
    final trimmed = _validName(name);
    _validateCard(
      kind,
      currency,
      creditLimit,
      statementDay,
      dueDay,
      dueReminderDays,
    );
    await _checkLimit(profileId, kind);
    final id = _ids.newId();
    final now = _clock.nowMillis();
    await _db
        .into(_db.accountTable)
        .insert(
          AccountTableCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            profileId: profileId,
            name: trimmed,
            kind: kind,
            accountClass: kind.accountClass,
            currencyCode: currency.code,
            isSpendable: Value(isSpendable ?? kind.spendableByDefault),
            includeInNetWorth: Value(includeInNetWorth),
            institution: Value(_blankToNull(institution)),
            color: Value(color),
            creditLimitMinor: Value(creditLimit?.minorUnits),
            statementDay: Value(statementDay),
            dueDay: Value(dueDay),
            dueReminderDays: Value(dueReminderDays),
            sortOrder: Value(await _nextSortOrder(profileId)),
          ),
        );
    return id;
  }

  /// Replaces the editable details of account [id]. The card colour
  /// (ARGB, null: automatic) changes only when [color] is given.
  Future<void> update({
    required String profileId,
    required String id,
    required String name,
    required bool isSpendable,
    required bool includeInNetWorth,
    String? institution,
    Value<int?> color = const Value.absent(),
    Money? creditLimit,
    int? statementDay,
    int? dueDay,
    int? dueReminderDays,
  }) => _db.transaction(() async {
    final row = await _require(profileId, id);
    final trimmed = _validName(name);
    _validateCard(
      row.kind,
      Currencies.byCode(row.currencyCode),
      creditLimit,
      statementDay,
      dueDay,
      dueReminderDays,
    );
    await _write(
      row,
      AccountTableCompanion(
        name: Value(trimmed),
        institution: Value(_blankToNull(institution)),
        color: color,
        isSpendable: Value(isSpendable),
        includeInNetWorth: Value(includeInNetWorth),
        creditLimitMinor: Value(creditLimit?.minorUnits),
        statementDay: Value(statementDay),
        dueDay: Value(dueDay),
        dueReminderDays: Value(dueReminderDays),
      ),
    );
  });

  /// Renames account [id] (a debt's account follows its counterparty).
  Future<void> rename(String profileId, String id, String name) =>
      _db.transaction(() async {
        final row = await _require(profileId, id);
        final trimmed = _validName(name);
        if (trimmed == row.name) return;
        await _write(row, AccountTableCompanion(name: Value(trimmed)));
      });

  /// Archived accounts keep their history and balance but leave pickers
  /// and the main lists. Bringing one back counts against the plan's
  /// limit like a new account ([AccountViolation.limitReached]).
  Future<void> setArchived(
    String profileId,
    String id, {
    required bool archived,
  }) => _db.transaction(() async {
    final row = await _require(profileId, id);
    if (!archived && row.isArchived) await _checkLimit(profileId, row.kind);
    await _write(row, AccountTableCompanion(isArchived: Value(archived)));
  });

  /// Soft-deletes an account nothing refers to. Accounts with any postings
  /// (including deleted transactions that could be restored) must be
  /// archived instead ([AccountViolation.inUse]). A debt on the account,
  /// and any reconciliation of it, go with it.
  Future<void> delete(String profileId, String id) => _db.transaction(() async {
    final row = await _require(profileId, id);
    if (await isUsed(id)) {
      throw const AccountValidationException(AccountViolation.inUse);
    }
    final now = _clock.nowMillis();
    await _write(row, AccountTableCompanion(deletedAt: Value(now)));
    for (final TableInfo<Table, Object?> table in [
      _db.debtTable,
      _db.reconciliationTable,
    ]) {
      await _db.customUpdate(
        'UPDATE ${table.actualTableName} SET deleted_at = ?, '
        'updated_at = max(updated_at, ?), version = version + 1 '
        'WHERE account_id = ? AND deleted_at IS NULL',
        variables: [
          Variable.withInt(now),
          Variable.withInt(now),
          Variable.withString(id),
        ],
        updates: {table},
        updateKind: UpdateKind.update,
      );
    }
  });

  /// Whether any posting, live or deleted, refers to account [id].
  Future<bool> isUsed(String id) async =>
      (await _db
              .customSelect(
                'SELECT 1 FROM ledger_entries WHERE account_id = ? LIMIT 1',
                variables: [Variable.withString(id)],
                readsFrom: {_db.ledgerEntryTable},
              )
              .get())
          .isNotEmpty;

  String _validName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 100) {
      throw const AccountValidationException(AccountViolation.invalidName);
    }
    return trimmed;
  }

  void _validateCard(
    AccountKind kind,
    Currency currency,
    Money? creditLimit,
    int? statementDay,
    int? dueDay,
    int? dueReminderDays,
  ) {
    final isCard = kind == AccountKind.creditCard;
    final bad =
        (!isCard &&
            (creditLimit != null ||
                statementDay != null ||
                dueDay != null ||
                dueReminderDays != null)) ||
        (dueReminderDays != null &&
            (dueReminderDays < 0 || dueReminderDays > 30)) ||
        (creditLimit != null &&
            (creditLimit.currency != currency || creditLimit.isNegative)) ||
        [statementDay, dueDay].any((d) => d != null && (d < 1 || d > 31));
    if (bad) {
      throw const AccountValidationException(
        AccountViolation.invalidCardDetails,
      );
    }
  }

  static String? _blankToNull(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();

  Future<AccountRow> _require(String profileId, String id) async {
    final row =
        await (_db.select(_db.accountTable)..where(
              (a) =>
                  a.id.equals(id) &
                  a.profileId.equals(profileId) &
                  a.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (row == null) {
      throw const AccountValidationException(AccountViolation.notFound);
    }
    return row;
  }

  Future<void> _write(AccountRow row, AccountTableCompanion changes) async {
    final now = max(_clock.nowMillis(), row.updatedAt);
    await (_db.update(
      _db.accountTable,
    )..where((a) => a.id.equals(row.id))).write(
      changes.copyWith(updatedAt: Value(now), version: Value(row.version + 1)),
    );
  }

  Future<int> _nextSortOrder(String profileId) async {
    final max = _db.accountTable.sortOrder.max();
    final row =
        await (_db.selectOnly(_db.accountTable)
              ..addColumns([max])
              ..where(_db.accountTable.profileId.equals(profileId)))
            .getSingle();
    return (row.read(max) ?? -1) + 1;
  }
}
