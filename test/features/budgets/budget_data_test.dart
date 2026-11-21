import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/budgets/data/budget_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

void main() {
  late LedgerHarness h;
  late String dining;
  setUp(() async {
    h = await LedgerHarness.create();
    dining = await h.addCategory(
      h.profile,
      'dining',
      CategoryKind.expense,
      parentId: h.cat['food'],
    );
  });
  tearDown(() => h.db.close());

  Future<Money?> set(String category, int minor, {Currency? currency}) =>
      h.budgets.setLimit(
        profileId: h.profile,
        categoryId: category,
        limit: Money(minor, currency ?? Currencies.php),
        today: day,
      );
  Future<BudgetState?> budget() => h.budgets.watch(h.profile).first;
  Matcher violation(BudgetViolation v) => throwsA(
    isA<BudgetValidationException>().having((e) => e.violation, 'violation', v),
  );

  group('limits', () {
    test('the first limit creates a monthly budget from this month', () async {
      expect(await budget(), isNull);
      expect(await set(h.cat['food']!, 800000), isNull);
      final b = (await budget())!;
      expect(b.currency, Currencies.php);
      expect(b.startsOn, CalendarDate(2026, 11, 1));
      expect(b.lines.single.categoryId, h.cat['food']);
      expect(b.lines.single.limit, php(800000));
      final row = await h.db.select(h.db.budgetTable).getSingle();
      expect(row.periodType, BudgetPeriodType.monthly);
    });

    test('changing a limit returns the previous one for undo', () async {
      await set(h.cat['food']!, 800000);
      expect(await set(h.cat['food']!, 900000), php(800000));
      expect((await budget())!.lines.single.limit, php(900000));
      final line = await h.db.select(h.db.budgetLineTable).getSingle();
      expect(line.version, 2);
    });

    test('remove, then set again: the same row comes back', () async {
      await set(h.cat['food']!, 800000);
      await set(h.cat['shopping']!, 300000);
      final removed = await h.budgets.removeLimit(
        profileId: h.profile,
        categoryId: h.cat['food']!,
      );
      expect(removed, php(800000));
      expect((await budget())!.lines.map((l) => l.categoryId), [
        h.cat['shopping'],
      ]);
      expect(
        await h.budgets.removeLimit(
          profileId: h.profile,
          categoryId: h.cat['food']!,
        ),
        isNull,
        reason: 'already removed',
      );
      expect(await set(h.cat['food']!, 500000), isNull, reason: 'was removed');
      expect(await h.db.select(h.db.budgetLineTable).get(), hasLength(2));
      expect((await budget())!.lines, hasLength(2));
    });

    test('removing without a budget does nothing', () async {
      expect(
        await h.budgets.removeLimit(
          profileId: h.profile,
          categoryId: h.cat['food']!,
        ),
        isNull,
      );
    });

    test('refused: zero, negative, other currency', () async {
      await expectLater(
        set(h.cat['food']!, 0),
        violation(BudgetViolation.invalidLimit),
      );
      await expectLater(
        set(h.cat['food']!, -1),
        violation(BudgetViolation.invalidLimit),
      );
      await set(h.cat['food']!, 100);
      await expectLater(
        set(h.cat['shopping']!, 100, currency: Currencies.usd),
        violation(BudgetViolation.invalidLimit),
      );
    });

    test('refused: income, system, deleted or another profile\'s '
        'category', () async {
      await expectLater(
        set(h.cat['salary']!, 100),
        violation(BudgetViolation.invalidCategory),
      );
      final system = await h.db
          .customSelect(
            'SELECT id FROM categories WHERE system_key IS NOT NULL LIMIT 1',
          )
          .getSingle();
      await expectLater(
        set(system.read<String>('id'), 100),
        violation(BudgetViolation.invalidCategory),
      );
      await h.db.customStatement(
        'UPDATE categories SET deleted_at = 1 WHERE id = ?',
        [h.cat['household']],
      );
      await expectLater(
        set(h.cat['household']!, 100),
        violation(BudgetViolation.invalidCategory),
      );
      final other = await h.profiles.createProfile();
      final theirs = await h.addCategory(other, 'x', CategoryKind.expense);
      await expectLater(
        set(theirs, 100),
        violation(BudgetViolation.invalidCategory),
      );
      expect(await budget(), isNull, reason: 'nothing was created');
    });

    test('refused: a category and its subcategory both limited', () async {
      await set(dining, 100);
      await expectLater(
        set(h.cat['food']!, 100),
        violation(BudgetViolation.overlap),
      );
      await h.budgets.removeLimit(profileId: h.profile, categoryId: dining);
      await set(h.cat['food']!, 100);
      await expectLater(set(dining, 100), violation(BudgetViolation.overlap));
    });

    test('the budget stream updates on every change', () async {
      final seen = <int?>[];
      final sub = h.budgets
          .watch(h.profile)
          .listen((b) => seen.add(b?.lines.length));
      addTearDown(sub.cancel);
      await pumpEventQueue();
      await set(h.cat['food']!, 100);
      await pumpEventQueue();
      await set(h.cat['shopping']!, 100);
      await pumpEventQueue();
      await h.budgets.removeLimit(
        profileId: h.profile,
        categoryId: h.cat['food']!,
      );
      await pumpEventQueue();
      expect(seen, [null, 1, 2, 1]);
    });
  });

  group('progress', () {
    test('no budget, or a month before it started: no figures', () async {
      final nov = DatePeriod.month(2026, 11);
      expect(await h.budgetProgress.progress(h.profile, null, nov), isNull);
      await set(h.cat['food']!, 100);
      final b = await budget();
      expect(
        await h.budgetProgress.progress(
          h.profile,
          b,
          DatePeriod.month(2026, 10),
        ),
        isNull,
      );
      expect(await h.budgetProgress.progress(h.profile, b, nov), isNotNull);
    });

    test('SQL figures equal the engine reference on random data '
        '(subcategories, refunds, deletions, other months)', () async {
      final rng = Random(34);
      const accounts = ['cash', 'gcash', 'card'];
      final cats = [
        h.cat['food']!,
        dining,
        h.cat['shopping']!,
        h.cat['groceries']!,
      ];
      final expenses = <String>[];
      CalendarDate date() =>
          CalendarDate(2026, 10 + rng.nextInt(3), rng.nextInt(28) + 1);
      for (var i = 0; i < 400; i++) {
        final account = h.acct[accounts[rng.nextInt(accounts.length)]]!;
        final category = cats[rng.nextInt(cats.length)];
        if (rng.nextInt(6) == 0 && expenses.isNotEmpty) {
          await h.service.record(
            h.profile,
            RefundDraft(
              accountId: account,
              lines: [CategoryLine(category, php(rng.nextInt(3000) + 1))],
              occurredOn: date(),
              refundOfId: expenses[rng.nextInt(expenses.length)],
            ),
          );
        } else {
          expenses.add(
            await h.service.record(
              h.profile,
              ExpenseDraft(
                accountId: account,
                lines: [CategoryLine(category, php(rng.nextInt(90000) + 1))],
                occurredOn: date(),
              ),
            ),
          );
        }
      }
      await h.service.record(
        h.profile,
        ExpenseDraft(
          accountId: h.acct['usd']!,
          lines: [CategoryLine(dining, usd(1234))],
          occurredOn: CalendarDate(2026, 11, 2),
        ),
      );
      for (final id in expenses.take(15)) {
        await h.service.delete(h.profile, id);
      }
      await h.budgets.setLimit(
        profileId: h.profile,
        categoryId: h.cat['food']!,
        limit: php(2000000),
        today: CalendarDate(2026, 10, 5),
      );
      await set(h.cat['shopping']!, 1500000);
      await set(h.cat['groceries']!, 1);

      final b = (await budget())!;
      final reference = LedgerAggregator(
        await h.queries.postedEntries(h.profile),
      );
      final categories = await h.queries.categoryInfos(h.profile);
      for (final month in [10, 11, 12]) {
        final period = DatePeriod.month(2026, month);
        final actual = (await h.budgetProgress.progress(h.profile, b, period))!;
        final expected = const BudgetCalculator().progress(
          currency: Currencies.php,
          lines: b.lines,
          categories: categories,
          categorySums: reference.categorySums(period),
        );
        expect(actual.totalSpent, expected.totalSpent, reason: '$month');
        expect(actual.totalSpent.isPositive, isTrue, reason: '$month');
        expect(actual.lines, hasLength(expected.lines.length));
        for (var i = 0; i < actual.lines.length; i++) {
          final (a, e) = (actual.lines[i], expected.lines[i]);
          expect(a.spent, e.spent, reason: '$month ${a.line.categoryId}');
          expect(a.status, e.status);
          expect(a.otherCurrencies, e.otherCurrencies);
        }
      }
      final nov = (await h.budgetProgress.progress(
        h.profile,
        b,
        DatePeriod.month(2026, 11),
      ))!;
      BudgetLineProgress lineFor(String c) =>
          nov.lines.singleWhere((l) => l.line.categoryId == h.cat[c]);
      expect(lineFor('food').otherCurrencies, CurrencyTotals.of([usd(1234)]));
      expect(
        lineFor('groceries').status,
        BudgetStatus.over,
        reason: '0.01 limit',
      );
    });
  });
}
