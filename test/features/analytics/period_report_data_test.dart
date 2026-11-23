import 'dart:math';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';
import '../../support/large_ledger.dart';
import '../../support/ledger_harness.dart';

Money php(int minor) => Money(minor, Currencies.php);
Money usd(int minor) => Money(minor, Currencies.usd);

/// Reports over any period (M4.5) on the real ledger: every figure equals
/// the engine over raw postings for the plan's dates, and other currencies
/// count at the user's rates (today: Nov 21, 2026).
void main() {
  Future<ProviderContainer> containerOf(LedgerHarness h) async {
    await h.settings.write(SettingKeys.onboardingComplete, 'true');
    final container = ProviderContainer(overrides: appOverrides(h.db));
    addTearDown(container.dispose);
    await container.read(sessionProvider.future);
    return container;
  }

  // Listened to, not just read: Riverpod pauses unlistened providers.
  Future<PeriodReport> reportOf(ProviderContainer c, DatePeriod p) =>
      c.listen(periodReportProvider(p).future, (_, _) {}).read();

  test('every figure equals the engine reference on random data', () async {
    final h = await LedgerHarness.create();
    addTearDown(h.close);
    final p = h.profile;
    final rng = Random(41);
    h.cat['dining'] = await h.addCategory(
      p,
      'dining',
      CategoryKind.expense,
      parentId: h.cat['food'],
    );
    const accounts = ['cash', 'gcash', 'bpi', 'card'];
    const expenseCats = ['food', 'dining', 'shopping', 'groceries'];
    String pick(List<String> xs) => xs[rng.nextInt(xs.length)];
    // Two years and a bit: from Jan 2025 to Dec 2026 (after "today").
    for (var i = 0; i < 300; i++) {
      final on = CalendarDate(2025, 1, 1).addDays(rng.nextInt(730));
      final amount = php(rng.nextInt(500000) + 1);
      final account = h.acct[pick(accounts)]!;
      if (rng.nextInt(4) > 0) {
        await h.service.record(
          p,
          ExpenseDraft(
            accountId: account,
            lines: [CategoryLine(h.cat[pick(expenseCats)]!, amount)],
            occurredOn: on,
          ),
        );
      } else {
        await h.service.record(
          p,
          IncomeDraft(
            accountId: account,
            lines: [CategoryLine(h.cat['salary']!, amount)],
            occurredOn: on,
          ),
        );
      }
    }
    final container = await containerOf(h);
    final reference = LedgerAggregator(await h.queries.postedEntries(p));
    final categories = await h.queries.categoryInfos(p);
    const engine = FinancialCalculator();
    CashFlow expected(DatePeriod period) => engine.cashFlow(
      categories,
      reference.categorySums(period),
      rollUpToParent: true,
    );
    void same(PeriodFlow actual, String reason) {
      final f = expected(actual.period);
      expect(actual.income, f.income.of(Currencies.php), reason: reason);
      expect(actual.expenses, f.expenses.of(Currencies.php), reason: reason);
    }

    final periods = [
      DatePeriod.month(2026, 11), // under way
      DatePeriod.year(2026), // under way, previous = last year
      DatePeriod.year(2025),
      DatePeriod(CalendarDate(2026, 7, 1), CalendarDate(2026, 9, 30)),
      DatePeriod(CalendarDate(2026, 10, 10), CalendarDate(2026, 11, 15)),
      DatePeriod(CalendarDate(2025, 3, 5), CalendarDate(2025, 3, 20)),
      DatePeriod.month(2026, 12), // not started
    ];
    for (final period in periods) {
      final r = await reportOf(container, period);
      expect(r.current.period, period);
      same(r.current, '$period current');
      if (r.soFar case final s?) same(s, '$period so far');
      same(r.previous, '$period previous');
      same(r.lastYear, '$period last year');
      expect(r.buckets, hasLength(r.plan.buckets.length));
      for (final b in r.buckets) {
        same(b.current, '$period bucket ${b.current.period}');
        same(b.lastYear, '$period bucket ${b.lastYear.period}');
      }
      final flow = expected(period);
      expect(
        {for (final c in r.spending) c.categoryId: c.amount},
        {
          for (final e in flow.expensesByCategory.entries)
            if (!e.value.of(Currencies.php).isZero)
              e.key: e.value.of(Currencies.php),
        },
        reason: '$period spending',
      );
      expect(r.spending.map((c) => c.categoryId), isNot(contains('dining')));
      final counted = r.plan.counted;
      final last = expected(r.plan.lastYear);
      for (final c in r.spending) {
        expect(
          c.lastYear,
          last.expensesByCategory[c.categoryId]?.of(Currencies.php) ?? php(0),
          reason: '$period ${c.categoryId} last year',
        );
        if (counted != null) {
          expect(
            c.amountSoFar,
            expected(
                  counted,
                ).expensesByCategory[c.categoryId]?.of(Currencies.php) ??
                php(0),
            reason: '$period ${c.categoryId} so far',
          );
        }
      }
    }

    // The month as a period equals the monthly report and the dashboard.
    final november = await reportOf(container, DatePeriod.month(2026, 11));
    final monthly = await container
        .listen(analyticsMonthProvider((2026, 11)).future, (_, _) {})
        .read();
    final dashboard = await container
        .listen(dashboardLiveProvider.future, (_, _) {})
        .read();
    expect(november.current.income, monthly.current.income);
    expect(november.current.expenses, monthly.current.expenses);
    expect(november.current.expenses, dashboard.monthExpenses);
  });

  test('other currencies count at the rate of each figure\'s last day; '
      'saving a rate updates the reports', () async {
    final h = await LedgerHarness.create();
    addTearDown(h.close);
    final p = h.profile;
    Future<void> spendUsd(CalendarDate on) => h.service.record(
      p,
      ExpenseDraft(
        accountId: h.acct['usd']!,
        lines: [CategoryLine(h.cat['food']!, usd(1000))],
        occurredOn: on,
      ),
    );
    await spendUsd(CalendarDate(2025, 11, 3));
    await spendUsd(CalendarDate(2026, 11, 3));
    await h.service.record(
      p,
      ExpenseDraft(
        accountId: h.acct['cash']!,
        lines: [CategoryLine(h.cat['food']!, php(50000))],
        occurredOn: CalendarDate(2026, 11, 4),
      ),
    );
    final container = await containerOf(h);
    final november = DatePeriod.month(2026, 11);
    // Saves a rate, then waits until the live rates have it (a database
    // stream: it emits after the write).
    Future<void> saveRate(String text, CalendarDate asOf) async {
      await h.rates.save(
        p,
        ExchangeRate.parse(Currencies.usd, Currencies.php, text),
        asOf: asOf,
        today: sampleToday,
      );
      final rates = container.listen(exchangeRatesProvider, (_, _) {});
      for (var i = 0; i < 100; i++) {
        final now = rates.read().value ?? const [];
        if (now.any((r) => r.asOf == asOf)) break;
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      rates.close();
    }

    // No rate: pesos only, the dollars kept apart.
    var r = await reportOf(container, november);
    expect(r.current.expenses, php(50000));
    expect(r.otherExpenses.of(Currencies.usd), usd(1000));
    var monthly = await container
        .listen(analyticsMonthProvider((2026, 11)).future, (_, _) {})
        .read();
    expect(monthly.current.expenses, php(50000));
    expect(monthly.otherCurrencyNotes, ['Also spent \$10.00']);

    // A rate from Nov 1, 2026: this November converts, last year's doesn't.
    await saveRate('58', CalendarDate(2026, 11, 1));
    r = await reportOf(container, november);
    expect(r.current.expenses, php(50000 + 58000));
    expect(r.otherExpenses.isZero, isTrue);
    expect(r.lastYear.period.end, CalendarDate(2025, 11, 21));
    expect(r.lastYear.expenses, php(0)); // no rate in 2025
    expect(r.spending.single.amount, php(108000));
    monthly = await container
        .listen(analyticsMonthProvider((2026, 11)).future, (_, _) {})
        .read();
    expect(monthly.current.expenses, php(108000));
    expect(monthly.otherCurrencyNotes, isEmpty);

    // An older rate reaches last year too.
    await saveRate('55', CalendarDate(2025, 1, 1));
    r = await reportOf(container, november);
    expect(r.lastYear.expenses, php(55000));
    expect(r.spending.single.lastYear, php(55000));
    expect(r.current.expenses, php(108000));
  });

  test('advanced reports are Pro, but not enforced until billing exists', () {
    const stub = EntitlementService();
    expect(stub.isPro(Feature.advancedReports), isTrue);
    expect(stub.isPro(Feature.activeGoals), isFalse);
    expect(stub.allows(Feature.advancedReports), isTrue);
    const strict = EntitlementService(enforcesLimits: true);
    expect(strict.allows(Feature.advancedReports), isFalse);
    expect(strict.allows(Feature.activeGoals), isTrue);
    const pro = EntitlementService(tier: Tier.pro, enforcesLimits: true);
    expect(pro.allows(Feature.advancedReports), isTrue);
  });

  // Timed: tagged `benchmark` so the gate runs it alone (tool/check.ps1).
  test(
    'a year report with last year beside it in < 500 ms at 50,000 '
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
      final cold = Stopwatch()..start();
      final r = await reportOf(container, DatePeriod.year(2026));
      cold.stop();
      // ignore: avoid_print
      print('BENCH year report cold at 50k: ${cold.elapsedMilliseconds} ms');
      expect(r.buckets, hasLength(12));
      expect(r.current.expenses.isPositive, isTrue);
      expect(cold.elapsed, lessThan(const Duration(milliseconds: 500)));
    },
    timeout: const Timeout(Duration(minutes: 5)),
    tags: ['benchmark'],
  );
}
