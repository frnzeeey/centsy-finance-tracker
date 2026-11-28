import 'dart:math' show max;

import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';
import '../../entitlements/entitlement_service.dart';

/// Why a goal write was refused.
enum GoalViolation {
  /// Name empty or longer than 100 characters.
  invalidName,

  /// Target zero, negative, or in another currency than the goal.
  invalidTarget,

  /// Not a live asset account of this profile.
  invalidAccount,

  /// No live goal with that id in the profile.
  notFound,

  /// The plan's limit of active goals is reached (EntitlementService).
  limitReached,

  /// Taking back more than is set aside, or setting aside on a goal that
  /// follows an account.
  invalidAllocation,
}

final class GoalValidationException implements Exception {
  const GoalValidationException(this.violation);
  final GoalViolation violation;

  @override
  String toString() => 'GoalValidationException(${violation.name})';
}

/// A goal with what is saved towards it now.
final class GoalState {
  const GoalState({
    required this.id,
    required this.name,
    required this.target,
    required this.saved,
    required this.mode,
    required this.status,
    this.targetOn,
    this.linkedAccountId,
    this.linkedAccountName,
    this.icon,
  });

  final String id;
  final String name;
  final Money target;

  /// The linked account's balance (like its account card), or the live
  /// set-aside total.
  final Money saved;
  final GoalMode mode;
  final GoalStatus status;
  final CalendarDate? targetOn;
  final String? linkedAccountId;
  final String? linkedAccountName;
  final String? icon;

  Currency get currency => target.currency;
}

/// One set-aside (positive) or take-back (negative).
final class GoalAllocation {
  const GoalAllocation({
    required this.id,
    required this.amount,
    required this.occurredOn,
    this.note,
  });

  final String id;
  final Money amount;
  final CalendarDate occurredOn;
  final String? note;
}

/// Savings goals and their set-asides (earmarks; never the ledger).
class GoalRepository {
  GoalRepository(
    this._db, {
    required this._clock,
    required this._ids,
    this._entitlements = const EntitlementService(),
  });

  final CentsyDatabase _db;
  final Clock _clock;
  final IdGenerator _ids;
  final EntitlementService _entitlements;

  /// Every live goal of the profile (any status), oldest first, with what
  /// is saved; updates when goals, set-asides or the ledger change.
  Stream<List<GoalState>> watch(String profileId) => _db
      .customSelect(
        'SELECT g.*, a.name AS account_name, '
        'CASE g.mode WHEN \'linked_account\' THEN '
        '  (SELECT COALESCE(SUM(e.amount_minor), 0) FROM ledger_entries e '
        '   WHERE e.account_id = g.linked_account_id AND e.is_live = 1) '
        'ELSE (SELECT COALESCE(SUM(x.amount_minor), 0) FROM goal_allocations x '
        '   WHERE x.goal_id = g.id AND x.deleted_at IS NULL) END AS saved '
        'FROM savings_goals g LEFT JOIN accounts a ON a.id = g.linked_account_id '
        'WHERE g.profile_id = ? AND g.deleted_at IS NULL '
        'ORDER BY g.created_at, g.id',
        variables: [Variable.withString(profileId)],
        readsFrom: {
          _db.goalTable,
          _db.goalAllocationTable,
          _db.ledgerEntryTable,
          _db.accountTable,
        },
      )
      .watch()
      .map(
        (rows) => [
          for (final r in rows)
            () {
              final currency = Currencies.byCode(
                r.read<String>('currency_code'),
              );
              final targetOn = r.read<String?>('target_on');
              return GoalState(
                id: r.read<String>('id'),
                name: r.read<String>('name'),
                target: Money(r.read<int>('target_minor'), currency),
                saved: Money(r.read<int>('saved'), currency),
                mode: enumFromCode(GoalMode.values, r.read<String>('mode')),
                status: enumFromCode(
                  GoalStatus.values,
                  r.read<String>('status'),
                ),
                targetOn: targetOn == null
                    ? null
                    : CalendarDate.parse(targetOn),
                linkedAccountId: r.read<String?>('linked_account_id'),
                linkedAccountName: r.read<String?>('account_name'),
                icon: r.read<String?>('icon'),
              );
            }(),
        ],
      );

  /// Set-asides of [goalId], newest first.
  Stream<List<GoalAllocation>> watchAllocations(String goalId) =>
      (_db.select(_db.goalAllocationTable)
            ..where((x) => x.goalId.equals(goalId) & x.deletedAt.isNull())
            ..orderBy([
              (x) => OrderingTerm.desc(x.occurredOn),
              (x) => OrderingTerm.desc(x.createdAt),
              (x) => OrderingTerm.desc(x.id),
            ]))
          .watch()
          .asyncMap((rows) async {
            if (rows.isEmpty) return const <GoalAllocation>[];
            final goal = await (_db.select(
              _db.goalTable,
            )..where((g) => g.id.equals(goalId))).getSingle();
            final currency = Currencies.byCode(goal.currencyCode);
            return [
              for (final x in rows)
                GoalAllocation(
                  id: x.id,
                  amount: Money(x.amountMinor, currency),
                  occurredOn: CalendarDate.parse(x.occurredOn),
                  note: x.note,
                ),
            ];
          });

  /// Live goals counted against the plan's limit.
  Future<int> activeCount(String profileId) async {
    final row = await _db
        .customSelect(
          'SELECT count(*) AS c FROM savings_goals WHERE profile_id = ? '
          "AND deleted_at IS NULL AND status = 'active'",
          variables: [Variable.withString(profileId)],
        )
        .getSingle();
    return row.read<int>('c');
  }

  /// Creates an active goal. Linked goals take the account's currency;
  /// [target] must be in it.
  Future<String> create({
    required String profileId,
    required String name,
    required Money target,
    required GoalMode mode,
    String? linkedAccountId,
    CalendarDate? targetOn,
    String? icon,
  }) => _db.transaction(() async {
    final trimmed = _validName(name);
    if (!target.isPositive) {
      throw const GoalValidationException(GoalViolation.invalidTarget);
    }
    if (mode == GoalMode.linkedAccount) {
      await _checkAccount(profileId, linkedAccountId, target.currency);
    } else if (linkedAccountId != null) {
      throw const GoalValidationException(GoalViolation.invalidAccount);
    }
    await _checkLimit(profileId);
    final id = _ids.newId();
    final now = _clock.nowMillis();
    await _db
        .into(_db.goalTable)
        .insert(
          GoalTableCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            profileId: profileId,
            name: trimmed,
            targetMinor: target.minorUnits,
            currencyCode: target.currency.code,
            targetOn: Value(targetOn?.toIso()),
            mode: mode,
            linkedAccountId: Value(linkedAccountId),
            status: GoalStatus.active,
            icon: Value(icon),
          ),
        );
    return id;
  });

  /// Renames, changes the target, the date or the icon. Mode, account and
  /// currency stay as created.
  Future<void> update({
    required String profileId,
    required String id,
    required String name,
    required Money target,
    CalendarDate? targetOn,
    String? icon,
  }) => _db.transaction(() async {
    final row = await _require(profileId, id);
    final trimmed = _validName(name);
    if (!target.isPositive || target.currency.code != row.currencyCode) {
      throw const GoalValidationException(GoalViolation.invalidTarget);
    }
    await _write(
      row,
      GoalTableCompanion(
        name: Value(trimmed),
        targetMinor: Value(target.minorUnits),
        targetOn: Value(targetOn?.toIso()),
        icon: Value(icon),
      ),
    );
  });

  /// Marks done, archives or reactivates. Reactivating counts against the
  /// plan's limit. Returns the previous status (for undo).
  Future<GoalStatus> setStatus({
    required String profileId,
    required String id,
    required GoalStatus status,
  }) => _db.transaction(() async {
    final row = await _require(profileId, id);
    if (status == GoalStatus.active && row.status != GoalStatus.active) {
      await _checkLimit(profileId);
    }
    await _write(row, GoalTableCompanion(status: Value(status)));
    return row.status;
  });

  /// Deletes the goal and its set-asides (soft; nothing in the ledger
  /// changes). [restore] brings both back.
  Future<void> delete(String profileId, String id) =>
      _setDeleted(profileId, id, deleted: true);

  Future<void> restore(String profileId, String id) =>
      _setDeleted(profileId, id, deleted: false);

  /// Sets aside [amount] (negative takes back) for an allocations goal.
  /// Returns the set-aside's id (remove it to undo).
  Future<String> allocate({
    required String profileId,
    required String goalId,
    required Money amount,
    required CalendarDate on,
    String? note,
  }) => _db.transaction(() async {
    final goal = await _require(profileId, goalId);
    if (goal.mode != GoalMode.allocations ||
        amount.isZero ||
        amount.currency.code != goal.currencyCode) {
      throw const GoalValidationException(GoalViolation.invalidAllocation);
    }
    final saved = await _allocated(goalId);
    if (saved + amount.minorUnits < 0) {
      throw const GoalValidationException(GoalViolation.invalidAllocation);
    }
    final id = _ids.newId();
    final now = _clock.nowMillis();
    final trimmed = note?.trim();
    await _db
        .into(_db.goalAllocationTable)
        .insert(
          GoalAllocationTableCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            goalId: goalId,
            amountMinor: amount.minorUnits,
            occurredOn: on.toIso(),
            note: Value(trimmed == null || trimmed.isEmpty ? null : trimmed),
          ),
        );
    return id;
  });

  /// Removes one set-aside (undo). Refused if the total would go below
  /// zero (a later take-back depends on it).
  Future<void> removeAllocation(String profileId, String allocationId) =>
      _db.transaction(() async {
        final x =
            await (_db.select(_db.goalAllocationTable)..where(
                  (x) => x.id.equals(allocationId) & x.deletedAt.isNull(),
                ))
                .getSingleOrNull();
        if (x == null) {
          throw const GoalValidationException(GoalViolation.notFound);
        }
        await _require(profileId, x.goalId);
        if (await _allocated(x.goalId) - x.amountMinor < 0) {
          throw const GoalValidationException(GoalViolation.invalidAllocation);
        }
        final now = max(_clock.nowMillis(), x.updatedAt);
        await (_db.update(
          _db.goalAllocationTable,
        )..where((r) => r.id.equals(allocationId))).write(
          GoalAllocationTableCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
            version: Value(x.version + 1),
          ),
        );
      });

  Future<void> _setDeleted(
    String profileId,
    String id, {
    required bool deleted,
  }) => _db.transaction(() async {
    final row =
        await (_db.select(_db.goalTable)..where(
              (g) =>
                  g.id.equals(id) &
                  g.profileId.equals(profileId) &
                  (deleted ? g.deletedAt.isNull() : g.deletedAt.isNotNull()),
            ))
            .getSingleOrNull();
    if (row == null) {
      throw const GoalValidationException(GoalViolation.notFound);
    }
    if (!deleted && row.status == GoalStatus.active) {
      await _checkLimit(profileId);
    }
    // Never behind the goal's own stamp, and after every stamp of its
    // set-asides, which may come from a device whose clock runs ahead
    // (sync): a set-aside removed earlier must not share the goal's
    // deletion stamp, or restoring the goal would bring it back too.
    final latest = _db.goalAllocationTable.updatedAt.max();
    final allocations =
        await (_db.selectOnly(_db.goalAllocationTable)
              ..addColumns([latest])
              ..where(_db.goalAllocationTable.goalId.equals(id)))
            .map((r) => r.read(latest))
            .getSingle();
    final now = max(
      max(_clock.nowMillis(), row.updatedAt),
      allocations == null ? 0 : allocations + 1,
    );
    final stamp = deleted ? Value<int?>(now) : const Value<int?>(null);
    await (_db.update(_db.goalTable)..where((g) => g.id.equals(id))).write(
      GoalTableCompanion(
        deletedAt: stamp,
        updatedAt: Value(now),
        version: Value(row.version + 1),
      ),
    );
    // Set-asides deleted with the goal (same moment) come back with it.
    // The total may never dip below zero on the way (trigger): delete
    // take-backs before set-asides, and restore in the opposite order.
    final deletedAt = row.deletedAt;
    for (final takeBacks in deleted ? [true, false] : [false, true]) {
      await (_db.update(_db.goalAllocationTable)..where(
            (x) =>
                x.goalId.equals(id) &
                (takeBacks
                    ? x.amountMinor.isSmallerThanValue(0)
                    : x.amountMinor.isBiggerThanValue(0)) &
                (deleted
                    ? x.deletedAt.isNull()
                    : x.deletedAt.equals(deletedAt!)),
          ))
          .write(
            GoalAllocationTableCompanion(
              deletedAt: stamp,
              updatedAt: Value(now),
            ),
          );
    }
  });

  Future<int> _allocated(String goalId) async {
    final row = await _db
        .customSelect(
          'SELECT COALESCE(SUM(amount_minor), 0) AS s FROM goal_allocations '
          'WHERE goal_id = ? AND deleted_at IS NULL',
          variables: [Variable.withString(goalId)],
        )
        .getSingle();
    return row.read<int>('s');
  }

  Future<void> _checkLimit(String profileId) async {
    if (!_entitlements.canCreate(
      Feature.activeGoals,
      await activeCount(profileId),
    )) {
      throw const GoalValidationException(GoalViolation.limitReached);
    }
  }

  Future<void> _checkAccount(
    String profileId,
    String? accountId,
    Currency currency,
  ) async {
    final a = accountId == null
        ? null
        : await (_db.select(_db.accountTable)..where(
                (a) =>
                    a.id.equals(accountId) &
                    a.profileId.equals(profileId) &
                    a.deletedAt.isNull(),
              ))
              .getSingleOrNull();
    if (a == null ||
        a.accountClass != AccountClass.asset ||
        a.currencyCode != currency.code) {
      throw const GoalValidationException(GoalViolation.invalidAccount);
    }
  }

  Future<GoalRow> _require(String profileId, String id) async {
    final row =
        await (_db.select(_db.goalTable)..where(
              (g) =>
                  g.id.equals(id) &
                  g.profileId.equals(profileId) &
                  g.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (row == null) {
      throw const GoalValidationException(GoalViolation.notFound);
    }
    return row;
  }

  Future<void> _write(GoalRow row, GoalTableCompanion changes) async {
    final now = max(_clock.nowMillis(), row.updatedAt);
    await (_db.update(_db.goalTable)..where((g) => g.id.equals(row.id))).write(
      changes.copyWith(updatedAt: Value(now), version: Value(row.version + 1)),
    );
  }

  static String _validName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 100) {
      throw const GoalValidationException(GoalViolation.invalidName);
    }
    return trimmed;
  }
}
