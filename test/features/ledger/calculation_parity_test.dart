import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_integrity_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

/// SQL aggregates must equal the engine's reference aggregation, on a
/// 10,000-transaction random dataset written through the real service
/// (with edits, deletions, future dates, FX, nested categories, flags).
void main() {
  test(
    'SQL and engine agree on 10k random transactions',
    () async {
      final h = await LedgerHarness.create();
      addTearDown(h.close);
      final p = h.profile;
      final rng = Random(20261121);

      // Nested categories and account flags.
      h.cat['dining'] = await h.addCategory(
        p,
        'dining',
        CategoryKind.expense,
        parentId: h.cat['food'],
      );
      h.cat['bonus'] = await h.addCategory(
        p,
        'bonus',
        CategoryKind.income,
        parentId: h.cat['salary'],
      );
      await h.db.customStatement(
        'UPDATE accounts SET include_in_net_worth = 0 WHERE id = ?',
        [h.acct['gcash']],
      );
      await h.db.customStatement(
        'UPDATE accounts SET is_spendable = 0 WHERE id = ?',
        [h.acct['bpi']],
      );

      const phpAccounts = ['cash', 'gcash', 'bpi', 'card', 'loan', 'juan'];
      const expenseCats = [
        'food',
        'dining',
        'shopping',
        'groceries',
        'household',
      ];
      const incomeCats = ['salary', 'bonus', 'rewards'];
      int amt() => rng.nextInt(2000000) + 1;
      T pick<T>(List<T> xs) => xs[rng.nextInt(xs.length)];
      CalendarDate date() => rng.nextInt(20) == 0
          ? CalendarDate(
              2027,
              rng.nextInt(3) + 1,
              rng.nextInt(28) + 1,
            ) // future
          : CalendarDate(2026, rng.nextInt(12) + 1, rng.nextInt(28) + 1);

      TransactionDraft draft() {
        final on = date();
        switch (rng.nextInt(8)) {
          case 0 || 1 || 2:
            final cats = (List.of(
              expenseCats,
            )..shuffle(rng)).take(rng.nextInt(2) + 1);
            return ExpenseDraft(
              accountId: h.acct[pick(phpAccounts)]!,
              lines: [
                for (final c in cats) CategoryLine(h.cat[c]!, php(amt())),
              ],
              occurredOn: on,
            );
          case 3:
            return IncomeDraft(
              accountId: h.acct[pick(phpAccounts)]!,
              lines: [CategoryLine(h.cat[pick(incomeCats)]!, php(amt()))],
              occurredOn: on,
            );
          case 4:
            return RefundDraft(
              accountId: h.acct[pick(phpAccounts)]!,
              lines: [CategoryLine(h.cat[pick(expenseCats)]!, php(amt()))],
              occurredOn: on,
            );
          case 5:
            final pair = (List.of(phpAccounts)..shuffle(rng)).take(2).toList();
            return TransferDraft(
              fromAccountId: h.acct[pair[0]]!,
              toAccountId: h.acct[pair[1]]!,
              amount: php(amt()),
              occurredOn: on,
            );
          case 6:
            return rng.nextBool()
                ? DebtRepaymentDraft(
                    fromAccountId: h.acct['bpi']!,
                    debtAccountId: h.acct[pick(['card', 'loan'])]!,
                    principal: php(amt()),
                    interest: php(amt()),
                    interestCategoryId: h.cat['interest'],
                    occurredOn: on,
                  )
                : AdjustmentDraft(
                    accountId: h.acct[pick(phpAccounts)]!,
                    delta: php(amt() - 1000000),
                    occurredOn: on,
                  );
          default:
            return FxTransferDraft(
              fromAccountId: h.acct['usd']!,
              fromAmount: usd(amt()),
              toAccountId: h.acct[pick(['bpi', 'cash'])]!,
              toAmount: php(amt()),
              occurredOn: on,
            );
        }
      }

      final ids = <String>[];
      await h.db.transaction(() async {
        for (var i = 0; i < 10000; i++) {
          ids.add(await h.service.record(p, draft()));
        }
        for (var i = 0; i < 1000; i++) {
          await h.service.delete(p, ids.removeAt(rng.nextInt(ids.length)));
        }
        for (var i = 0; i < 500; i++) {
          await h.service.edit(p, pick(ids), draft());
        }
      });
      expect(await h.count('transactions'), 10000);
      expect(await h.count('transactions', 'deleted_at IS NULL'), 9000);

      final entries = await h.queries.postedEntries(p);
      final reference = LedgerAggregator(entries);
      final accounts = await h.queries.accountInfos(p);
      final categories = await h.queries.categoryInfos(p);
      const calc = FinancialCalculator();

      // Balances at several points, including projected (null).
      for (final asOf in <CalendarDate?>[
        CalendarDate(2026, 1, 1),
        CalendarDate(2026, 6, 15),
        CalendarDate(2026, 12, 31),
        CalendarDate(2027, 2, 28),
        null,
      ]) {
        final sql = await h.queries.accountBalances(p, asOf: asOf);
        expect(
          sql,
          reference.accountBalances(asOf: asOf),
          reason: 'balances asOf=$asOf',
        );
        final sheet = await h.summary.balanceSheet(p, asOf: asOf);
        final refSheet = calc.balanceSheet(
          accounts,
          reference.accountBalances(asOf: asOf),
        );
        expect(sheet.assets, refSheet.assets);
        expect(sheet.liabilities, refSheet.liabilities);
        expect(sheet.availableToSpend, refSheet.availableToSpend);
        expect(sheet.displayBalances, refSheet.displayBalances);
      }

      // Category sums for every month, the year, and an odd range.
      final periods = [
        for (var m = 1; m <= 12; m++) DatePeriod.month(2026, m),
        DatePeriod.year(2026),
        DatePeriod(CalendarDate(2026, 2, 14), CalendarDate(2027, 1, 9)),
      ];
      for (final period in periods) {
        final sql = await h.queries.categorySums(p, period);
        expect(
          sql,
          reference.categorySums(period),
          reason: 'category sums $period',
        );
        for (final rollUp in [false, true]) {
          final flow = await h.summary.cashFlow(
            p,
            period,
            rollUpToParent: rollUp,
          );
          final refFlow = calc.cashFlow(
            categories,
            reference.categorySums(period),
            rollUpToParent: rollUp,
          );
          expect(flow.income, refFlow.income);
          expect(flow.expenses, refFlow.expenses);
          expect(flow.expensesByCategory, refFlow.expensesByCategory);
          expect(flow.incomeByCategory, refFlow.incomeByCategory);
        }
      }

      // Independent cross-checks on the full dataset.
      final all = DatePeriod(
        CalendarDate(2000, 1, 1),
        CalendarDate(2099, 12, 31),
      );
      final allBalances = await h.queries.accountBalances(p);
      final allCategories = await h.queries.categorySums(p, all);
      final global =
          CurrencyTotals.of(allBalances.values) +
          allCategories.values.fold(CurrencyTotals.zero, (s, t) => s + t);
      expect(
        global.isZero,
        isTrue,
        reason: 'every posting is balanced: global sum is zero',
      );

      final yearFlow = await h.summary.cashFlow(
        p,
        DatePeriod.year(2026),
        rollUpToParent: true,
      );
      expect(
        yearFlow.expensesByCategory.keys,
        isNot(contains(h.cat['dining'])),
        reason: 'rolled up',
      );
      final unrolled = await h.summary.cashFlow(p, DatePeriod.year(2026));
      expect(
        yearFlow.expenses,
        unrolled.expenses,
        reason: 'rollup moves amounts, never changes totals',
      );

      final integrity = await LedgerIntegrityService(h.db).check();
      expect(integrity.isHealthy, isTrue, reason: '$integrity');
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
