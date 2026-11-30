import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/providers.dart';
import 'package:centsy_finance_tracker/features/transactions/presentation/transactions_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../support/app_harness.dart';
import '../support/fake_key_store.dart';
import '../support/large_ledger.dart';

/// Performance audit (M7.3, ADR-064): start-up and every screen's data,
/// cold, on an encrypted file database opened the production way (key,
/// background isolate), through the app's own providers.
///
/// The gate runs it at 50,000 transactions (PRODUCT_REQUIREMENTS §7) with
/// the host limits below; they sit well above the measured times (in
/// TESTING_STRATEGY §3) so only a real regression fails them, like the
/// quadratic register or the per-start currency upsert M7.3 found. Larger
/// ledgers on request, printed without limits:
///   CENTSY_AUDIT_SIZES=100000,200000 flutter test --tags benchmark \
///     test/performance/performance_audit_test.dart
const _limitsAt50k = {
  'start-up': 400, // open → session → dashboard figures
  // Opened just as the check starts (it runs in short chunks).
  'transactions during start-up check': 300,
  'transactions page': 100,
  'transactions 1,500 rows': 250,
  'transactions filter': 100,
  'search, a category': 300,
  'search, nothing found': 300,
  'accounts': 100,
  'account register': 150,
  'reconcile, first time': 400,
  'analytics month': 100,
  'analytics year': 500,
  'budgets': 100,
  'goals': 100,
  'debts': 100,
  'recurring': 100,
  'category use': 100,
};

/// Memory the process may grow by over one size's whole audit.
const _rssLimitMb = 300;

Future<({Map<String, int> ms, int rssMb, int fileMb, int seedMs})> _audit(
  int n,
) async {
  final dir = Directory.systemTemp.createTempSync('centsy_audit_');
  final file = File(p.join(dir.path, 'centsy.db'));
  final keys = FakeKeyStore();
  final seed = Stopwatch()..start();
  var db = await CentsyDatabase.open(file, keys);
  await seedLargeLedger(db, transactions: n);
  await SettingsRepository(
    db,
    clock: const SystemClock(),
  ).write(SettingKeys.onboardingComplete, 'true');
  await db.close();
  final seedMs = seed.elapsedMilliseconds;

  final rss0 = ProcessInfo.currentRss;
  var peak = rss0;
  final ms = <String, int>{};
  Future<T> time<T>(String what, Future<T> Function() run) async {
    final sw = Stopwatch()..start();
    final r = await run();
    ms[what] = sw.elapsedMilliseconds;
    peak = ProcessInfo.currentRss > peak ? ProcessInfo.currentRss : peak;
    return r;
  }

  late ProviderContainer c;
  // Start-up as the app runs it: the database opens, the session loads,
  // the dashboard computes; its data-check banner, built with the figures,
  // then starts the start-up ledger check in the background.
  late Future<Object?> check;
  await time('start-up', () async {
    db = await CentsyDatabase.open(file, keys);
    c = ProviderContainer(overrides: appOverrides(db));
    await c.read(sessionProvider.future);
    return c.listen(dashboardLiveProvider.future, (_, _) {}).read();
  });
  final checkTime = Stopwatch()..start();
  check = c.read(startupIntegrityProvider.future);
  Future<void> watch(ProviderListenable<Future<Object?>> provider) =>
      c.listen(provider, (_, _) {}).read();
  TransactionPageKey page(TxFilter f, String s, int count) =>
      (filter: f, search: s, count: count);
  await time(
    'transactions during start-up check',
    () =>
        watch(transactionPageProvider(page(TxFilter.expenses, '', 150)).future),
  );
  await check;
  // From its start: it runs beside the screen opened meanwhile.
  ms['start-up ledger check (background)'] = checkTime.elapsedMilliseconds;
  await time(
    'transactions page',
    () => watch(transactionPageProvider(page(TxFilter.all, '', 150)).future),
  );
  await time(
    'transactions 1,500 rows',
    () => watch(transactionPageProvider(page(TxFilter.all, '', 1500)).future),
  );
  await time(
    'transactions filter',
    () => watch(transactionPageProvider(page(TxFilter.income, '', 150)).future),
  );
  await time(
    'search, a category',
    () => watch(transactionPageProvider(page(TxFilter.all, 'c3', 150)).future),
  );
  await time(
    'search, nothing found',
    () => watch(transactionPageProvider(page(TxFilter.all, 'zzz', 150)).future),
  );
  final accounts = await time(
    'accounts',
    () => c.listen(accountListProvider.future, (_, _) {}).read(),
  );
  await time(
    'account register',
    () => watch(
      accountDetailLiveProvider((
        accountId: accounts.first.id,
        count: registerPageSize,
      )).future,
    ),
  );
  final profile = c.read(profileIdProvider);
  final recs = c.read(reconciliationServiceProvider);
  await time('reconcile, first time', () async {
    final rec = await recs.start(
      profile,
      accountId: accounts.first.id,
      statementOn: CalendarDate(2026, 10, 31),
      statementBalance: Money.zero(Currencies.php),
      today: CalendarDate(2026, 11, 21),
    );
    return recs.items(profile, rec);
  });
  await time(
    'analytics month',
    () => watch(analyticsMonthProvider((2026, 11)).future),
  );
  await time(
    'analytics year',
    () => watch(analyticsPeriodProvider(DatePeriod.year(2026)).future),
  );
  await time('budgets', () => watch(budgetMonthProvider((2026, 11)).future));
  await time('goals', () => watch(goalsViewModelProvider.future));
  await time('debts', () => watch(debtsViewModelProvider.future));
  await time('recurring', () => watch(recurringViewModelProvider.future));
  await time('category use', () => watch(categoryUseProvider.future));
  final full = await time(
    'full data check (before a backup)',
    () => c.read(integrityServiceProvider).check(),
  );
  expect(full.isHealthy, isTrue);

  c.dispose();
  await db.close();
  final fileMb = (file.lengthSync() / 1e6).round();
  try {
    dir.deleteSync(recursive: true);
  } on FileSystemException {
    // best effort on Windows
  }
  return (
    ms: ms,
    rssMb: ((peak - rss0) / 1e6).round(),
    fileMb: fileMb,
    seedMs: seedMs,
  );
}

void main() {
  final sizes = (Platform.environment['CENTSY_AUDIT_SIZES'] ?? '50000')
      .split(',')
      .map(int.parse);
  for (final n in sizes) {
    test(
      'performance audit at $n transactions (host)',
      () async {
        final r = await _audit(n);
        // ignore: avoid_print
        print(
          'BENCH audit n=$n file=${r.fileMb} MB seed=${r.seedMs} ms '
          'rss +${r.rssMb} MB\n'
          '${[for (final e in r.ms.entries) '  ${e.key.padRight(36)} ${e.value.toString().padLeft(5)} ms'].join('\n')}',
        );
        if (n != 50000) return;
        for (final e in _limitsAt50k.entries) {
          expect(r.ms[e.key], lessThan(e.value), reason: e.key);
        }
        expect(r.rssMb, lessThan(_rssLimitMb), reason: 'memory');
      },
      timeout: const Timeout(Duration(minutes: 20)),
      tags: ['benchmark'],
    );
  }
}
