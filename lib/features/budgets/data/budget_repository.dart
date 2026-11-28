import 'dart:math' show max;

import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';

/// Why a budget write was refused.
enum BudgetViolation {
  /// Limit zero, negative, or in another currency than the budget.
  invalidLimit,

  /// Not a live expense category of this profile (income, system or
  /// deleted categories cannot have a limit).
  invalidCategory,

  /// The category, its parent or one of its subcategories already has a
  /// line: spending would count twice.
  overlap,
}

final class BudgetValidationException implements Exception {
  const BudgetValidationException(this.violation);
  final BudgetViolation violation;

  @override
  String toString() => 'BudgetValidationException(${violation.name})';
}

/// A profile's monthly budget (M3.4: one per profile, created with its
/// first line) and its lines.
final class BudgetState {
  const BudgetState({
    required this.id,
    required this.currency,
    required this.startsOn,
    required this.lines,
  });

  final String id;
  final Currency currency;

  /// First day of the month the budget was created; earlier months have no
  /// budget.
  final CalendarDate startsOn;

  /// Live lines, oldest first.
  final List<BudgetLineInfo> lines;
}

/// Budgets and budget lines. Lines are soft-deleted when removed and
/// revived when set again (one row per budget and category), so undo and
/// sync keep a single history per category.
class BudgetRepository {
  BudgetRepository(this._db, {required this._clock, required this._ids});

  final CentsyDatabase _db;
  final Clock _clock;
  final IdGenerator _ids;

  /// The profile's live budget with its live lines; null before the first
  /// limit is set. Updates on every change.
  Stream<BudgetState?> watch(String profileId) => _db
      .customSelect(
        'SELECT b.id AS b_id, b.currency_code AS cur, b.starts_on AS starts, '
        'l.id AS l_id, l.category_id AS cat, l.limit_minor AS lim '
        'FROM budgets b LEFT JOIN budget_lines l '
        'ON l.budget_id = b.id AND l.deleted_at IS NULL '
        'WHERE b.profile_id = ? AND b.deleted_at IS NULL AND b.is_archived = 0 '
        'ORDER BY b.created_at, b.id, l.created_at, l.id',
        variables: [Variable.withString(profileId)],
        readsFrom: {_db.budgetTable, _db.budgetLineTable},
      )
      .watch()
      .map((rows) {
        if (rows.isEmpty) return null;
        final id = rows.first.read<String>('b_id');
        final currency = Currencies.byCode(rows.first.read<String>('cur'));
        return BudgetState(
          id: id,
          currency: currency,
          startsOn: CalendarDate.parse(rows.first.read<String>('starts')),
          lines: [
            for (final r in rows)
              if (r.read<String>('b_id') == id &&
                  r.read<String?>('l_id') != null)
                BudgetLineInfo(
                  id: r.read<String>('l_id'),
                  categoryId: r.read<String>('cat'),
                  limit: Money(r.read<int>('lim'), currency),
                ),
          ],
        );
      });

  /// Sets [categoryId]'s monthly limit, creating the budget (in [limit]'s
  /// currency, starting this month) on first use. Returns the previous
  /// limit (null if the category had none) so the caller can offer undo.
  Future<Money?> setLimit({
    required String profileId,
    required String categoryId,
    required Money limit,
    required CalendarDate today,
  }) => _db.transaction(() async {
    if (!limit.isPositive) {
      throw const BudgetValidationException(BudgetViolation.invalidLimit);
    }
    final category = await _liveExpenseCategory(profileId, categoryId);
    final budget = await _budgetFor(profileId, limit.currency, today);
    if (budget.currencyCode != limit.currency.code) {
      throw const BudgetValidationException(BudgetViolation.invalidLimit);
    }
    final lines = await (_db.select(
      _db.budgetLineTable,
    )..where((l) => l.budgetId.equals(budget.id))).get();
    final existing = lines.where((l) => l.categoryId == categoryId).firstOrNull;
    await _checkNoOverlap(category, [
      for (final l in lines)
        if (l.deletedAt == null && l.categoryId != categoryId) l.categoryId,
    ]);
    final now = _clock.nowMillis();
    if (existing == null) {
      await _db
          .into(_db.budgetLineTable)
          .insert(
            BudgetLineTableCompanion.insert(
              id: _ids.newId(),
              createdAt: now,
              updatedAt: now,
              budgetId: budget.id,
              categoryId: categoryId,
              limitMinor: limit.minorUnits,
            ),
          );
      return null;
    }
    await (_db.update(
      _db.budgetLineTable,
    )..where((l) => l.id.equals(existing.id))).write(
      BudgetLineTableCompanion(
        limitMinor: Value(limit.minorUnits),
        deletedAt: const Value(null),
        // Never behind the line's own stamps: it may come from a device
        // whose clock runs ahead (sync).
        updatedAt: Value(max(now, existing.updatedAt)),
        version: Value(existing.version + 1),
      ),
    );
    return existing.deletedAt == null
        ? Money(existing.limitMinor, limit.currency)
        : null;
  });

  /// Removes [categoryId]'s limit. Returns the removed limit (for undo), or
  /// null if it had none.
  Future<Money?> removeLimit({
    required String profileId,
    required String categoryId,
  }) => _db.transaction(() async {
    final budget = await _liveBudget(profileId);
    if (budget == null) return null;
    final line =
        await (_db.select(_db.budgetLineTable)..where(
              (l) =>
                  l.budgetId.equals(budget.id) &
                  l.categoryId.equals(categoryId) &
                  l.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (line == null) return null;
    final now = max(_clock.nowMillis(), line.updatedAt);
    await (_db.update(
      _db.budgetLineTable,
    )..where((l) => l.id.equals(line.id))).write(
      BudgetLineTableCompanion(
        deletedAt: Value(now),
        updatedAt: Value(now),
        version: Value(line.version + 1),
      ),
    );
    return Money(line.limitMinor, Currencies.byCode(budget.currencyCode));
  });

  Future<BudgetRow?> _liveBudget(String profileId) =>
      (_db.select(_db.budgetTable)
            ..where(
              (b) =>
                  b.profileId.equals(profileId) &
                  b.deletedAt.isNull() &
                  b.isArchived.equals(false),
            )
            ..orderBy([
              (b) => OrderingTerm(expression: b.createdAt),
              (b) => OrderingTerm(expression: b.id),
            ])
            ..limit(1))
          .getSingleOrNull();

  Future<BudgetRow> _budgetFor(
    String profileId,
    Currency currency,
    CalendarDate today,
  ) async {
    final existing = await _liveBudget(profileId);
    if (existing != null) return existing;
    final id = _ids.newId();
    final now = _clock.nowMillis();
    await _db
        .into(_db.budgetTable)
        .insert(
          BudgetTableCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            profileId: profileId,
            name: 'Monthly budget',
            periodType: BudgetPeriodType.monthly,
            startsOn: CalendarDate(today.year, today.month, 1).toIso(),
            currencyCode: currency.code,
          ),
        );
    return (await _liveBudget(profileId))!;
  }

  Future<CategoryRow> _liveExpenseCategory(
    String profileId,
    String categoryId,
  ) async {
    final c =
        await (_db.select(_db.categoryTable)..where(
              (c) =>
                  c.id.equals(categoryId) &
                  c.profileId.equals(profileId) &
                  c.deletedAt.isNull() &
                  c.systemKey.isNull(),
            ))
            .getSingleOrNull();
    if (c == null || c.kind != CategoryKind.expense) {
      throw const BudgetValidationException(BudgetViolation.invalidCategory);
    }
    return c;
  }

  /// The friendly check; a trigger enforces the same rule in the database.
  Future<void> _checkNoOverlap(
    CategoryRow category,
    List<String> otherLineCategories,
  ) async {
    if (otherLineCategories.isEmpty) return;
    final related = await (_db.select(
      _db.categoryTable,
    )..where((c) => c.id.isIn(otherLineCategories))).get();
    for (final other in related) {
      if (other.id == category.parentId || other.parentId == category.id) {
        throw const BudgetValidationException(BudgetViolation.overlap);
      }
    }
  }
}
