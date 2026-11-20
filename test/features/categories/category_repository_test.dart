import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/categories/data/category_repository.dart';
import 'package:centsy_finance_tracker/features/categories/domain/default_categories.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_integrity_service.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

Matcher violates(CategoryViolation v) => throwsA(
  isA<CategoryValidationException>().having((e) => e.violation, 'violation', v),
);

void main() {
  late LedgerHarness h;
  late CategoryRepository repo;
  late String p;

  setUp(() async {
    h = await LedgerHarness.create();
    repo = CategoryRepository(h.db, clock: h.clock, ids: h.ids);
    p = h.profile;
  });
  tearDown(() => h.close());

  Future<CategoryRow> row(String id) => (h.db.select(
    h.db.categoryTable,
  )..where((c) => c.id.equals(id))).getSingle();

  group('default categories', () {
    test('definitions: unique keys, unique sibling names, one level deep', () {
      for (final kind in [CategoryKind.expense, CategoryKind.income]) {
        final tops = DefaultCategories.of(kind);
        expect(
          tops.map((c) => c.name.toLowerCase()).toSet(),
          hasLength(tops.length),
        );
        for (final t in tops) {
          expect(
            t.children.map((c) => c.name.toLowerCase()).toSet(),
            hasLength(t.children.length),
          );
          expect(t.children.every((c) => c.children.isEmpty), isTrue);
        }
      }
      final keys = [
        for (final t in [
          ...DefaultCategories.expense,
          ...DefaultCategories.income,
        ]) ...[t.key, ...t.children.map((c) => c.key)],
      ];
      expect(keys.toSet(), hasLength(keys.length));
      expect(DefaultCategories.of(CategoryKind.equity), isEmpty);
    });

    test('seeding creates the hierarchy and is idempotent', () async {
      final before = await h.count('categories');
      final ids = await repo.seedDefaults(p);
      final expectedCount = [
        for (final t in [
          ...DefaultCategories.expense,
          ...DefaultCategories.income,
        ])
          1 + t.children.length,
      ].fold(0, (a, b) => a + b);
      expect(ids, hasLength(expectedCount));
      expect(
        await h.count('categories') - before,
        expectedCount - 3,
        reason:
            'the harness already has top-level food, shopping (expense) and '
            'salary (income); same-name siblings are reused, case-insensitive. '
            'Its top-level "groceries" is not reused: the default sits under Food',
      );
      expect(ids['food'], h.cat['food']);
      expect(ids['shopping'], h.cat['shopping']);
      expect(ids['salary'], h.cat['salary']);
      expect(ids['food.groceries'], isNot(h.cat['groceries']));

      final groceries = await row(ids['food.groceries']!);
      expect(groceries.parentId, ids['food']);
      expect(groceries.kind, CategoryKind.expense);
      expect(groceries.icon, 'local_grocery_store');
      expect((await row(ids['salary']!)).kind, CategoryKind.income);

      final again = await repo.seedDefaults(p);
      expect(again, ids, reason: 'same ids, nothing duplicated');
      expect(await h.count('categories') - before, expectedCount - 3);
      expect((await LedgerIntegrityService(h.db).check()).isHealthy, isTrue);
    });

    test('seeding a selection: children come with their parent only', () async {
      final ids = await repo.seedDefaults(
        p,
        keys: {'food', 'freelance', 'bills.water'},
      );
      expect(ids.keys.toSet(), {
        'food',
        'food.groceries',
        'food.dining',
        'food.coffee',
        'freelance',
      });
    });
  });

  group('create', () {
    test('trims names, appends sort order, stores icon and colour', () async {
      final a = await repo.create(
        profileId: p,
        name: '  Pets  ',
        kind: CategoryKind.expense,
        icon: 'pets',
        color: 0xFF657A68,
      );
      final b = await repo.create(
        profileId: p,
        name: 'Hobbies',
        kind: CategoryKind.expense,
      );
      final ra = await row(a);
      expect(ra.name, 'Pets');
      expect(ra.icon, 'pets');
      expect(ra.color, 0xFF657A68);
      expect((await row(b)).sortOrder, ra.sortOrder + 1);
    });

    test('rejects equity, blank and over-long names', () async {
      await expectLater(
        repo.create(profileId: p, name: 'X', kind: CategoryKind.equity),
        violates(CategoryViolation.invalidKind),
      );
      await expectLater(
        repo.create(profileId: p, name: '   ', kind: CategoryKind.expense),
        violates(CategoryViolation.invalidName),
      );
      await expectLater(
        repo.create(profileId: p, name: 'x' * 101, kind: CategoryKind.expense),
        violates(CategoryViolation.invalidName),
      );
    });

    test(
      'names unique (case-insensitive) among live siblings of a kind',
      () async {
        await expectLater(
          repo.create(profileId: p, name: 'FOOD', kind: CategoryKind.expense),
          violates(CategoryViolation.duplicateName),
        );
        await repo.create(
          profileId: p,
          name: 'Food',
          kind: CategoryKind.income,
        ); // other kind: fine
        await repo.create(
          profileId: p,
          name: 'Food',
          kind: CategoryKind.expense,
          parentId: h.cat['shopping'],
        ); // other parent: fine
      },
    );

    test('parent must be live, top-level, user, same kind', () async {
      final child = await repo.create(
        profileId: p,
        name: 'Dining',
        kind: CategoryKind.expense,
        parentId: h.cat['food'],
      );
      final system =
          (await h.db
                  .customSelect(
                    "SELECT id FROM categories WHERE system_key = 'adjustment'",
                  )
                  .getSingle())
              .read<String>('id');
      await expectLater(
        repo.create(
          profileId: p,
          name: 'A',
          kind: CategoryKind.expense,
          parentId: h.ids.newId(),
        ),
        violates(CategoryViolation.parentNotFound),
      );
      await expectLater(
        repo.create(
          profileId: p,
          name: 'A',
          kind: CategoryKind.expense,
          parentId: child,
        ),
        violates(CategoryViolation.parentNotTopLevel),
      );
      await expectLater(
        repo.create(
          profileId: p,
          name: 'A',
          kind: CategoryKind.expense,
          parentId: h.cat['salary'],
        ),
        violates(CategoryViolation.parentKindMismatch),
      );
      await expectLater(
        repo.create(
          profileId: p,
          name: 'A',
          kind: CategoryKind.expense,
          parentId: system,
        ),
        violates(CategoryViolation.systemCategory),
      );
      final other = await h.profiles.createProfile();
      await expectLater(
        repo.create(
          profileId: other,
          name: 'A',
          kind: CategoryKind.expense,
          parentId: h.cat['food'],
        ),
        violates(CategoryViolation.parentNotFound),
      );
    });
  });

  group('update', () {
    test('rename and move, with version bump', () async {
      final id = await repo.create(
        profileId: p,
        name: 'Dining',
        kind: CategoryKind.expense,
      );
      h.clock.advance(const Duration(minutes: 1));
      await repo.update(
        p,
        id,
        name: 'Restaurants',
        parentId: Value(h.cat['food']),
      );
      var r = await row(id);
      expect(
        (r.name, r.parentId, r.version),
        ('Restaurants', h.cat['food'], 2),
      );
      await repo.update(p, id, parentId: const Value(null));
      r = await row(id);
      expect((r.parentId, r.version), (null, 3));
      await repo.update(
        p,
        id,
        icon: const Value('restaurant'),
        color: const Value(1),
      );
      expect((await row(id)).icon, 'restaurant');
    });

    test('invalid moves are rejected with clear reasons', () async {
      final dining = await repo.create(
        profileId: p,
        name: 'Dining',
        kind: CategoryKind.expense,
        parentId: h.cat['food'],
      );
      await expectLater(
        repo.update(p, h.cat['food']!, parentId: Value(h.cat['shopping'])),
        violates(CategoryViolation.hasChildren),
      );
      await expectLater(
        repo.update(p, h.cat['shopping']!, parentId: Value(h.cat['shopping'])),
        violates(CategoryViolation.parentNotFound),
      );
      await expectLater(
        repo.update(p, h.cat['shopping']!, parentId: Value(dining)),
        violates(CategoryViolation.parentNotTopLevel),
      );
      await expectLater(
        repo.update(p, h.cat['household']!, name: 'food'),
        violates(CategoryViolation.duplicateName),
      );
      await repo.update(
        p,
        h.cat['food']!,
        name: 'FOOD',
      ); // renaming itself is fine
    });

    test('system categories cannot be changed here', () async {
      final system =
          (await h.db
                  .customSelect(
                    "SELECT id FROM categories WHERE system_key = 'opening_balance'",
                  )
                  .getSingle())
              .read<String>('id');
      await expectLater(
        repo.update(p, system, name: 'X'),
        violates(CategoryViolation.systemCategory),
      );
      await expectLater(
        repo.setArchived(p, system, archived: true),
        violates(CategoryViolation.systemCategory),
      );
      await expectLater(
        repo.delete(p, system),
        violates(CategoryViolation.systemCategory),
      );
    });
  });

  group('archive and delete', () {
    test(
      'archiving a parent archives its children; unarchive is per category',
      () async {
        final dining = await repo.create(
          profileId: p,
          name: 'Dining',
          kind: CategoryKind.expense,
          parentId: h.cat['food'],
        );
        await repo.setArchived(p, h.cat['food']!, archived: true);
        expect((await row(h.cat['food']!)).isArchived, isTrue);
        expect((await row(dining)).isArchived, isTrue);
        await repo.setArchived(p, h.cat['food']!, archived: false);
        expect((await row(h.cat['food']!)).isArchived, isFalse);
        expect((await row(dining)).isArchived, isTrue);
      },
    );

    test(
      'archived categories still accept postings (old transactions stay editable)',
      () async {
        await repo.setArchived(p, h.cat['food']!, archived: true);
        await h.service.record(
          p,
          ExpenseDraft(
            accountId: h.acct['cash']!,
            lines: [CategoryLine(h.cat['food']!, php(100))],
            occurredOn: day,
          ),
        );
      },
    );

    test('delete: only unused categories without children', () async {
      final unused = await repo.create(
        profileId: p,
        name: 'Unused',
        kind: CategoryKind.expense,
      );
      await repo.delete(p, unused);
      expect((await row(unused)).deletedAt, isNotNull);
      await expectLater(
        repo.delete(p, unused),
        violates(CategoryViolation.notFound),
      );

      await repo.create(
        profileId: p,
        name: 'Dining',
        kind: CategoryKind.expense,
        parentId: h.cat['food'],
      );
      await expectLater(
        repo.delete(p, h.cat['food']!),
        violates(CategoryViolation.hasChildren),
      );

      final tx = await h.service.record(
        p,
        ExpenseDraft(
          accountId: h.acct['cash']!,
          lines: [CategoryLine(h.cat['shopping']!, php(100))],
          occurredOn: day,
        ),
      );
      await h.service.delete(p, tx);
      await expectLater(
        repo.delete(p, h.cat['shopping']!),
        violates(CategoryViolation.inUse),
        reason: 'even a deleted (restorable) transaction counts',
      );
      expect((await LedgerIntegrityService(h.db).check()).isHealthy, isTrue);
    });

    test('a deleted name can be reused', () async {
      final id = await repo.create(
        profileId: p,
        name: 'Temp',
        kind: CategoryKind.expense,
      );
      await repo.delete(p, id);
      await repo.create(profileId: p, name: 'Temp', kind: CategoryKind.expense);
    });
  });
}
