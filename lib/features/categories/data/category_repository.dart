import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../../../core/database/centsy_database.dart';
import '../domain/default_categories.dart';

enum CategoryViolation {
  invalidName,
  duplicateName,

  /// Users create income/expense categories only; equity is system-only.
  invalidKind,
  notFound,
  systemCategory,
  parentNotFound,
  parentNotTopLevel,
  parentKindMismatch,

  /// A category with children cannot itself become a child.
  hasChildren,

  /// Used by postings (live or deleted transactions): archive instead.
  inUse,
}

final class CategoryValidationException implements Exception {
  const CategoryValidationException(this.violation);
  final CategoryViolation violation;
  @override
  String toString() => 'CategoryValidationException(${violation.name})';
}

/// User category management. System (equity) categories are created by
/// `ProfileRepository` and cannot be changed here.
///
/// Rules are checked here for clear errors; the database triggers enforce
/// the same nesting rules as a backstop (ADR-016).
class CategoryRepository {
  CategoryRepository(this._db, {required this._clock, required this._ids});

  final CentsyDatabase _db;
  final Clock _clock;
  final IdGenerator _ids;

  static const maxNameLength = 100;

  /// Creates the starter categories for [profileId]. Only [keys] are
  /// created when given (onboarding selection); children are created only
  /// with their parent. Idempotent: categories whose name already exists
  /// under the same parent are skipped. Returns default key -> id.
  Future<Map<String, String>> seedDefaults(
    String profileId, {
    Set<String>? keys,
  }) => _db.transaction(() async {
    final created = <String, String>{};
    for (final kind in [CategoryKind.expense, CategoryKind.income]) {
      for (final (i, top) in DefaultCategories.of(kind).indexed) {
        if (keys != null && !keys.contains(top.key)) continue;
        final parentId = await _findOrCreate(profileId, top, kind, null, i);
        created[top.key] = parentId;
        for (final (j, child) in top.children.indexed) {
          if (keys != null &&
              !keys.contains(child.key) &&
              !keys.contains(top.key)) {
            continue;
          }
          created[child.key] = await _findOrCreate(
            profileId,
            child,
            kind,
            parentId,
            j,
          );
        }
      }
    }
    return created;
  });

  Future<String> create({
    required String profileId,
    required String name,
    required CategoryKind kind,
    String? parentId,
    String? icon,
    int? color,
  }) => _db.transaction(() async {
    if (kind == CategoryKind.equity) {
      throw const CategoryValidationException(CategoryViolation.invalidKind);
    }
    final clean = _cleanName(name);
    if (parentId != null) {
      await _validateParent(profileId, parentId, kind, childId: null);
    }
    await _requireUniqueName(profileId, clean, kind, parentId, exceptId: null);
    final id = _ids.newId();
    final now = _clock.nowMillis();
    await _db
        .into(_db.categoryTable)
        .insert(
          CategoryTableCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            profileId: profileId,
            name: clean,
            kind: kind,
            parentId: Value(parentId),
            icon: Value(icon),
            color: Value(color),
            sortOrder: Value(await _nextSortOrder(profileId, kind, parentId)),
          ),
        );
    return id;
  });

  /// Renames, re-icons, recolours or moves a user category. Pass
  /// `parentId: const Value(null)` to make it top-level.
  Future<void> update(
    String profileId,
    String id, {
    String? name,
    Value<String?> parentId = const Value.absent(),
    Value<String?> icon = const Value.absent(),
    Value<int?> color = const Value.absent(),
  }) => _db.transaction(() async {
    final row = await _requireUserCategory(profileId, id);
    final newParent = parentId.present ? parentId.value : row.parentId;
    if (parentId.present && newParent != null) {
      await _validateParent(profileId, newParent, row.kind, childId: id);
    }
    final newName = name == null ? row.name : _cleanName(name);
    if (name != null || parentId.present) {
      await _requireUniqueName(
        profileId,
        newName,
        row.kind,
        newParent,
        exceptId: id,
      );
    }
    await _write(
      row,
      CategoryTableCompanion(
        name: Value(newName),
        parentId: parentId,
        icon: icon,
        color: color,
      ),
    );
  });

  /// Hidden from pickers; postings keep it. Children are archived too.
  Future<void> setArchived(
    String profileId,
    String id, {
    required bool archived,
  }) => _db.transaction(() async {
    final row = await _requireUserCategory(profileId, id);
    await _write(row, CategoryTableCompanion(isArchived: Value(archived)));
    if (archived) {
      final children = await _liveChildren(id);
      for (final c in children) {
        await _write(c, const CategoryTableCompanion(isArchived: Value(true)));
      }
    }
  });

  /// Soft-deletes an unused category with no children. Used categories
  /// must be archived instead, so history and restorable transactions
  /// always point at a live category.
  Future<void> delete(String profileId, String id) => _db.transaction(() async {
    final row = await _requireUserCategory(profileId, id);
    if ((await _liveChildren(id)).isNotEmpty) {
      throw const CategoryValidationException(CategoryViolation.hasChildren);
    }
    final used = await _db
        .customSelect(
          'SELECT 1 FROM ledger_entries WHERE category_id = ? LIMIT 1',
          variables: [Variable.withString(id)],
        )
        .get();
    if (used.isNotEmpty) {
      throw const CategoryValidationException(CategoryViolation.inUse);
    }
    await _write(
      row,
      CategoryTableCompanion(deletedAt: Value(_clock.nowMillis())),
    );
  });

  Future<void> _write(CategoryRow row, CategoryTableCompanion changes) async {
    final now = max(_clock.nowMillis(), row.updatedAt);
    await (_db.update(
      _db.categoryTable,
    )..where((c) => c.id.equals(row.id))).write(
      changes.copyWith(updatedAt: Value(now), version: Value(row.version + 1)),
    );
  }

  Future<String> _findOrCreate(
    String profileId,
    DefaultCategory d,
    CategoryKind kind,
    String? parentId,
    int sortOrder,
  ) async {
    final existing = await _findByName(profileId, d.name, kind, parentId);
    if (existing != null) return existing.id;
    final id = _ids.newId();
    final now = _clock.nowMillis();
    await _db
        .into(_db.categoryTable)
        .insert(
          CategoryTableCompanion.insert(
            id: id,
            createdAt: now,
            updatedAt: now,
            profileId: profileId,
            name: d.name,
            kind: kind,
            parentId: Value(parentId),
            icon: Value(d.icon),
            sortOrder: Value(sortOrder),
          ),
        );
    return id;
  }

  String _cleanName(String name) {
    final t = name.trim();
    if (t.isEmpty || t.length > maxNameLength) {
      throw const CategoryValidationException(CategoryViolation.invalidName);
    }
    return t;
  }

  Future<CategoryRow?> _findByName(
    String profileId,
    String name,
    CategoryKind kind,
    String? parentId,
  ) async {
    final rows =
        await (_db.select(_db.categoryTable)..where(
              (c) =>
                  c.profileId.equals(profileId) &
                  c.kind.equals(kind.code) &
                  c.deletedAt.isNull() &
                  c.systemKey.isNull() &
                  (parentId == null
                      ? c.parentId.isNull()
                      : c.parentId.equals(parentId)),
            ))
            .get();
    final lower = name.toLowerCase();
    for (final r in rows) {
      if (r.name.toLowerCase() == lower) return r;
    }
    return null;
  }

  /// Names are unique (case-insensitive) among live siblings of one kind.
  Future<void> _requireUniqueName(
    String profileId,
    String name,
    CategoryKind kind,
    String? parentId, {
    required String? exceptId,
  }) async {
    final clash = await _findByName(profileId, name, kind, parentId);
    if (clash != null && clash.id != exceptId) {
      throw const CategoryValidationException(CategoryViolation.duplicateName);
    }
  }

  Future<void> _validateParent(
    String profileId,
    String parentId,
    CategoryKind kind, {
    required String? childId,
  }) async {
    final parent =
        await (_db.select(_db.categoryTable)..where(
              (c) =>
                  c.id.equals(parentId) &
                  c.profileId.equals(profileId) &
                  c.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (parent == null || parent.id == childId) {
      throw const CategoryValidationException(CategoryViolation.parentNotFound);
    }
    if (parent.systemKey != null) {
      throw const CategoryValidationException(CategoryViolation.systemCategory);
    }
    if (parent.parentId != null) {
      throw const CategoryValidationException(
        CategoryViolation.parentNotTopLevel,
      );
    }
    if (parent.kind != kind) {
      throw const CategoryValidationException(
        CategoryViolation.parentKindMismatch,
      );
    }
    if (childId != null && (await _liveChildren(childId)).isNotEmpty) {
      throw const CategoryValidationException(CategoryViolation.hasChildren);
    }
  }

  Future<CategoryRow> _requireUserCategory(String profileId, String id) async {
    final row =
        await (_db.select(_db.categoryTable)..where(
              (c) =>
                  c.id.equals(id) &
                  c.profileId.equals(profileId) &
                  c.deletedAt.isNull(),
            ))
            .getSingleOrNull();
    if (row == null) {
      throw const CategoryValidationException(CategoryViolation.notFound);
    }
    if (row.systemKey != null) {
      throw const CategoryValidationException(CategoryViolation.systemCategory);
    }
    return row;
  }

  Future<List<CategoryRow>> _liveChildren(String id) => (_db.select(
    _db.categoryTable,
  )..where((c) => c.parentId.equals(id) & c.deletedAt.isNull())).get();

  Future<int> _nextSortOrder(
    String profileId,
    CategoryKind kind,
    String? parentId,
  ) async {
    final row = await _db
        .customSelect(
          'SELECT COALESCE(MAX(sort_order), -1) + 1 AS n FROM categories '
          'WHERE profile_id = ? AND kind = ? AND parent_id IS ?',
          variables: [
            Variable.withString(profileId),
            Variable.withString(kind.code),
            Variable<String>(parentId),
          ],
        )
        .getSingle();
    return row.read<int>('n');
  }
}
