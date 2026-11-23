import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/providers.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/view_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/large_ledger.dart';
import '../../support/ledger_harness.dart';

/// M3.3 acceptance: every dashboard figure equals the engine's reference
/// aggregation (raw postings summed in Dart, not SQL) on random data.
void main() {
  Future<DashboardViewModel> dashboardOf(LedgerHarness h) async {
    await h.settings.write(SettingKeys.onboardingComplete, 'true');
    final container = ProviderContainer(overrides: appOverrides(h.db));
    addTearDown(container.dispose);
    await container.read(sessionProvider.future);
    // Listened to, not just read: Riverpod pauses unlistened providers and
    // their database streams.
    return container.listen(dashboardLiveProvider.future, (_, _) {}).read();
  }

  test('dashboard figures equal the engine reference on random data', () async {
    final h = await LedgerHarness.create();
    addTearDown(h.close);
    final p = h.profile;
    final rng = Random(33);
    h.cat['dining'] = await h.addCategory(
      p,
      'dining',
      CategoryKind.expense,
      parentId: h.cat['food'],
    );
    const accounts = ['cash', 'gcash', 'bpi', 'card', 'loan'];
    const expenseCats = ['food', 'dining', 'shopping', 'groceries'];
    final today = sampleToday;
    CalendarDate date() {
      // Mostly this month (the dashboard's period), some earlier, a few
      // after today (future-dated entries must not count as of today).
      final r = rng.nextInt(10);
      if (r == 0) return CalendarDate(2026, 12, rng.nextInt(28) + 1);
      if (r < 4) return CalendarDate(2026, rng.nextInt(10) + 1, 15);
      return CalendarDate(2026, 11, rng.nextInt(today.day) + 1);
    }

    Money php(int minor) => Money(minor, Currencies.php);
    String pick(List<String> xs) => xs[rng.nextInt(xs.length)];
    final expenses = <String>[];
    for (var i = 0; i < 600; i++) {
      final kind = rng.nextInt(10);
      final on = date();
      final amount = php(rng.nextInt(500000) + 1);
      final account = h.acct[pick(accounts)]!;
      if (kind < 6) {
        final first = pick(expenseCats);
        final lines = [CategoryLine(h.cat[first]!, amount)];
        if (rng.nextInt(5) == 0) {
          final second = first == 'shopping' ? 'groceries' : 'shopping';
          lines.add(CategoryLine(h.cat[second]!, php(rng.nextInt(9000) + 1)));
        }
        expenses.add(
          await h.service.record(
            p,
            ExpenseDraft(accountId: account, lines: lines, occurredOn: on),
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
            toAccountId:
                h.acct[pick([
                  for (final a in accounts)
                    if (h.acct[a] != account) a,
                ])]!,
            amount: amount,
            occurredOn: on,
          ),
        );
      }
    }
    // A foreign-currency account and some deleted transactions.
    await h.service.record(
      p,
      IncomeDraft(
        accountId: h.acct['usd']!,
        lines: [CategoryLine(h.cat['salary']!, Money(25000, Currencies.usd))],
        occurredOn: CalendarDate(2026, 11, 3),
      ),
    );
    for (final id in expenses.take(20)) {
      await h.service.delete(p, id);
    }

    final vm = await dashboardOf(h);

    // The reference: every live posting, aggregated in plain Dart.
    final reference = LedgerAggregator(await h.queries.postedEntries(p));
    const calc = FinancialCalculator();
    final sheet = calc.balanceSheet(
      await h.queries.accountInfos(p),
      reference.accountBalances(asOf: today),
    );
    final flow = calc.cashFlow(
      await h.queries.categoryInfos(p),
      reference.categorySums(DatePeriod.month(2026, 11)),
      rollUpToParent: true,
    );
    const php$ = Currencies.php;

    expect(vm.availableToSpend, sheet.availableToSpend.of(php$));
    expect(vm.assets, sheet.assets.of(php$));
    expect(vm.owed, sheet.liabilities.of(php$));
    expect(vm.netWorth, sheet.netWorth.of(php$));
    expect(vm.netWorth, vm.assets - vm.owed, reason: 'PRD §6 definition');
    expect(vm.otherCurrencies, [Money(25000, Currencies.usd)]);
    expect(vm.monthIncome, flow.income.of(php$));
    expect(vm.monthExpenses, flow.expenses.of(php$));
    expect(
      vm.monthNet,
      flow.income.of(php$) - flow.expenses.of(php$),
      reason: 'cash flow excludes transfers',
    );
    // "Where it went": the positive per-category totals, all of them.
    expect(
      Money.sum(vm.spendingByCategory.map((s) => s.amount), php$),
      Money.sum([
        for (final t in flow.expensesByCategory.values)
          if (t.of(php$).isPositive) t.of(php$),
      ], php$),
    );
    // Each named slice is its category's total with subcategories rolled
    // into their parent ("dining" never shows on its own).
    final nameOf = {for (final e in h.cat.entries) e.value: e.key};
    final expectedByName = {
      for (final e in flow.expensesByCategory.entries)
        nameOf[e.key]!: e.value.of(php$),
    };
    final named = vm.spendingByCategory.where((s) => s.category != 'Other');
    expect(named, isNotEmpty);
    expect(named.map((s) => s.category), isNot(contains('dining')));
    for (final s in named) {
      expect(s.amount, expectedByName[s.category], reason: s.category);
    }
    // Account cards: projected balances (future-dated entries included),
    // like each account's own page.
    final projected = calc.balanceSheet(
      await h.queries.accountInfos(p),
      reference.accountBalances(),
    );
    for (final a in vm.accounts) {
      expect(a.balance, projected.displayBalances[a.id], reason: a.name);
    }
    // Recent: the newest live transactions, newest first.
    expect(vm.recent, hasLength(recentCount));
    for (var i = 1; i < vm.recent.length; i++) {
      expect(
        vm.recent[i - 1].date.compareTo(vm.recent[i].date),
        greaterThanOrEqualTo(0),
      );
    }
  });

  test('other currencies count at the latest rate on or before today; '
      'without one they are listed, never added 1:1 (M4.4)', () async {
    final h = await LedgerHarness.create();
    addTearDown(h.close);
    final p = h.profile;
    Money php(int minor) => Money(minor, Currencies.php);
    Money usd(int minor) => Money(minor, Currencies.usd);
    final nov3 = CalendarDate(2026, 11, 3);
    await h.service.record(
      p,
      IncomeDraft(
        accountId: h.acct['cash']!,
        lines: [CategoryLine(h.cat['salary']!, php(100000))],
        occurredOn: nov3,
      ),
    );
    await h.service.record(
      p,
      IncomeDraft(
        accountId: h.acct['usd']!,
        lines: [CategoryLine(h.cat['salary']!, usd(25000))],
        occurredOn: nov3,
      ),
    );
    await h.service.record(
      p,
      ExpenseDraft(
        accountId: h.acct['usd']!,
        lines: [CategoryLine(h.cat['food']!, usd(1000))],
        occurredOn: nov3,
      ),
    );

    // No rate yet: the figures hold the pesos; the dollars are listed.
    var vm = await dashboardOf(h);
    expect(vm.netWorth, php(100000));
    expect(vm.monthIncome, php(100000));
    expect(vm.monthExpenses, php(0));
    expect(vm.otherCurrencies, [usd(24000)]);

    // The rate of today wins over an older one.
    Future<void> rate(String text, int day) => h.rates.save(
      p,
      ExchangeRate.parse(Currencies.usd, Currencies.php, text),
      asOf: CalendarDate(2026, 11, day),
      today: sampleToday,
    );
    await rate('57', 1);
    await rate('58', sampleToday.day);
    vm = await dashboardOf(h);
    // $240 × 58 = ₱13,920.
    expect(vm.netWorth, php(100000 + 1392000));
    expect(vm.assets, vm.netWorth);
    expect(vm.availableToSpend, php(100000 + 1392000));
    expect(vm.monthIncome, php(100000 + 1450000));
    expect(vm.monthExpenses, php(58000));
    expect(vm.spendingByCategory.single.amount, php(58000));
    expect(vm.otherCurrencies, isEmpty);
  });

  // Timed: tagged `benchmark` so the gate runs it alone, after the
  // parallel suite (tool/check.ps1); sharing the CPU with other tests
  // measured load, not the dashboard.
  test(
    'PRODUCT_REQUIREMENTS §7: dashboard in < 150 ms at 50,000 '
    'transactions (host)',
    () async {
      final db = emptyDatabase();
      addTearDown(db.close);
      await seedLargeLedger(db);
      await SettingsRepository(
        db,
        clock: const SystemClock(),
      ).write(SettingKeys.onboardingComplete, 'true');
      final container = ProviderContainer(overrides: appOverrides(db));
      addTearDown(container.dispose);
      await container.read(sessionProvider.future);
      // Cold: every query the dashboard needs, from nothing.
      final cold = Stopwatch()..start();
      final vm = await container
          .listen(dashboardLiveProvider.future, (_, _) {})
          .read();
      cold.stop();
      // ignore: avoid_print
      print('BENCH dashboard cold at 50k: ${cold.elapsedMilliseconds} ms');
      expect(vm.recent, hasLength(recentCount));
      expect(cold.elapsed, lessThan(const Duration(milliseconds: 150)));
    },
    timeout: const Timeout(Duration(minutes: 5)),
    tags: ['benchmark'],
  );
}
