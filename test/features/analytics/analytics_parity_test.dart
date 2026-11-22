import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/ledger_harness.dart';

/// M3.7 acceptance: "month totals equal engine". Every month of the report
/// (SQL aggregates) equals the engine over raw postings summed in Dart, on
/// random data; and the report's current month equals the dashboard's.
void main() {
  test('report months equal the engine reference on random data', () async {
    final h = await LedgerHarness.create();
    addTearDown(h.close);
    final p = h.profile;
    final rng = Random(37);
    h.cat['dining'] = await h.addCategory(
      p,
      'dining',
      CategoryKind.expense,
      parentId: h.cat['food'],
    );
    const accounts = ['cash', 'gcash', 'bpi', 'card'];
    const expenseCats = ['food', 'dining', 'shopping', 'groceries'];
    Money php(int minor) => Money(minor, Currencies.php);
    String pick(List<String> xs) => xs[rng.nextInt(xs.length)];
    final expenses = <String>[];
    for (var i = 0; i < 400; i++) {
      final kind = rng.nextInt(10);
      // Spread over May–December 2026 (December is after "today").
      final on = CalendarDate(2026, 5 + rng.nextInt(8), rng.nextInt(28) + 1);
      final amount = php(rng.nextInt(500000) + 1);
      final account = h.acct[pick(accounts)]!;
      if (kind < 6) {
        expenses.add(
          await h.service.record(
            p,
            ExpenseDraft(
              accountId: account,
              lines: [CategoryLine(h.cat[pick(expenseCats)]!, amount)],
              occurredOn: on,
            ),
          ),
        );
      } else if (kind < 8) {
        await h.service.record(
          p,
          IncomeDraft(
            accountId: account,
            lines: [CategoryLine(h.cat['salary']!, amount)],
            occurredOn: on,
          ),
        );
      } else if (kind == 8 && expenses.isNotEmpty) {
        await h.service.record(
          p,
          RefundDraft(
            accountId: account,
            lines: [CategoryLine(h.cat['food']!, php(rng.nextInt(5000) + 1))],
            occurredOn: on,
            refundOfId: expenses[rng.nextInt(expenses.length)],
          ),
        );
      } else {
        await h.service.record(
          p,
          TransferDraft(
            fromAccountId: account,
            toAccountId: h.acct[account == h.acct['cash'] ? 'bpi' : 'cash']!,
            amount: amount,
            occurredOn: on,
          ),
        );
      }
    }
    await h.service.record(
      p,
      IncomeDraft(
        accountId: h.acct['usd']!,
        lines: [CategoryLine(h.cat['salary']!, Money(25000, Currencies.usd))],
        occurredOn: CalendarDate(2026, 11, 3),
      ),
    );
    for (final id in expenses.take(15)) {
      await h.service.delete(p, id);
    }

    await h.settings.write(SettingKeys.onboardingComplete, 'true');
    final container = ProviderContainer(overrides: appOverrides(h.db));
    addTearDown(container.dispose);
    await container.read(sessionProvider.future);

    final reference = LedgerAggregator(await h.queries.postedEntries(p));
    final categories = await h.queries.categoryInfos(p);
    const engine = FinancialCalculator();
    const php$ = Currencies.php;
    for (var month = 5; month <= 12; month++) {
      final vm = await container
          .listen(analyticsMonthProvider((2026, month)).future, (_, _) {})
          .read();
      // Each trend month against the engine over raw postings.
      for (final m in vm.report.trend) {
        final flow = engine.cashFlow(
          categories,
          reference.categorySums(m.period),
        );
        expect(m.income, flow.income.of(php$), reason: '${m.period} in');
        expect(m.expenses, flow.expenses.of(php$), reason: '${m.period} out');
      }
      final flow = engine.cashFlow(
        categories,
        reference.categorySums(DatePeriod.month(2026, month)),
        rollUpToParent: true,
      );
      // Categories rolled up to their parent, each equal to the engine.
      expect(
        {for (final l in vm.spending) l.categoryId: l.amount},
        {
          for (final e in flow.expensesByCategory.entries)
            if (!e.value.of(php$).isZero) e.key: e.value.of(php$),
        },
        reason: 'month $month spending',
      );
      expect(
        {for (final l in vm.income) l.categoryId: l.amount},
        {
          for (final e in flow.incomeByCategory.entries)
            if (!e.value.of(php$).isZero) e.key: e.value.of(php$),
        },
        reason: 'month $month income',
      );
      expect(vm.spending.map((l) => l.name), isNot(contains('dining')));
      if (month == 11) {
        expect(vm.report.otherIncome.of(Currencies.usd).minorUnits, 25000);
      }
    }

    // The same month on the dashboard and in the report.
    final dashboard = await container
        .listen(dashboardLiveProvider.future, (_, _) {})
        .read();
    final november = await container
        .listen(analyticsMonthProvider((2026, 11)).future, (_, _) {})
        .read();
    expect(november.current.income, dashboard.monthIncome);
    expect(november.current.expenses, dashboard.monthExpenses);
  });
}
