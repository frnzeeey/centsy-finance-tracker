// M7.3 performance audit on a real device or desktop: start-up to the
// dashboard, an account register and a first reconciliation, on screen,
// with a large ledger. Run in profile mode:
//
//   flutter drive --profile --driver=test_driver/perf_driver.dart \
//     --target=integration_test/startup_perf_test.dart -d <device> \
//     [--dart-define=CENTSY_PERF_N=200000]
//
// Writes build/startup_<n>.json. Uses its own database file and key name;
// the app's real data is untouched. Process start (engine and Dart VM) is
// not included: `flutter run --profile --trace-startup` measures that.
import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/app/router.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/database_key_store.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../test/support/large_ledger.dart';

const _n = int.fromEnvironment('CENTSY_PERF_N', defaultValue: 50000);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('$_n transactions: start-up, register, reconcile', (
    tester,
  ) async {
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'integration_test'),
    );
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, 'startup_$_n.db'));
    for (final f in [
      file,
      File('${file.path}-wal'),
      File('${file.path}-shm'),
    ]) {
      if (f.existsSync()) await f.delete();
    }
    final keyStore = SecureStorageDatabaseKeyStore(
      keyName: 'centsy.integration_test.startup_$_n.key',
    );
    var db = await CentsyDatabase.open(file, keyStore);
    final seeding = Stopwatch()..start();
    await seedLargeLedger(db, transactions: _n, chronological: true);
    await SettingsRepository(
      db,
      clock: const SystemClock(),
    ).write(SettingKeys.onboardingComplete, 'true');
    final accountId =
        (await db
                .customSelect(
                  "SELECT id FROM accounts WHERE kind = 'bank' ORDER BY name LIMIT 1",
                )
                .getSingle())
            .read<String>('id');
    await db.close();
    seeding.stop();

    Future<int> until(bool Function() shown) async {
      final sw = Stopwatch()..start();
      for (var i = 0; i < 2000 && !shown(); i++) {
        await tester.pump(const Duration(milliseconds: 5));
      }
      expect(shown(), isTrue);
      return sw.elapsedMilliseconds;
    }

    bool text(String s) => find.text(s).evaluate().isNotEmpty;

    final timings = <FrameTiming>[];
    void collect(List<FrameTiming> t) => timings.addAll(t);
    SchedulerBinding.instance.addTimingsCallback(collect);

    // Start-up: open the database (key, cipher, checks) and show the
    // dashboard's figures.
    final start = Stopwatch()..start();
    db = await CentsyDatabase.open(file, keyStore);
    final openMs = start.elapsedMilliseconds;
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWith((ref) async => db)],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CentsyApp()),
    );
    await until(() => text('Net worth'));
    final startupMs = start.elapsedMilliseconds;

    // The account register, while the start-up ledger check may still run.
    container.read(routerProvider).go('/accounts/$accountId');
    final registerMs = await until(() => text('Show earlier transactions'));

    // A first reconciliation of that account: every posting to tick off.
    // Started through the service (the form is covered by widget tests);
    // timed from opening the screen to its items.
    await container
        .read(reconciliationServiceProvider)
        .start(
          container.read(profileIdProvider),
          accountId: accountId,
          statementOn: CalendarDate(2026, 10, 31),
          statementBalance: Money.zero(Currencies.php),
          today: CalendarDate(2026, 11, 21),
        );
    container.read(routerProvider).go('/accounts/$accountId/reconcile');
    final reconcileMs = await until(() => text('Show more transactions'));

    await Future<void>.delayed(const Duration(milliseconds: 500));
    SchedulerBinding.instance.removeTimingsCallback(collect);

    double percentile(List<double> xs, double q) {
      final s = [...xs]..sort();
      return s[((s.length - 1) * q).round()];
    }

    final frameMs = [
      for (final t in timings)
        (t.buildDuration + t.rasterDuration).inMicroseconds / 1000,
    ];
    binding.reportData ??= {};
    binding.reportData!['startup_$_n'] = {
      'transactions': _n,
      'seed_ms': seeding.elapsedMilliseconds,
      'open_ms': openMs,
      'startup_to_dashboard_ms': startupMs,
      'register_ms': registerMs,
      'reconcile_ms': reconcileMs,
      'frames': frameMs.length,
      'frame_p90_ms': frameMs.isEmpty ? 0 : percentile(frameMs, 0.9),
      'frame_worst_ms': frameMs.isEmpty ? 0 : percentile(frameMs, 1),
      'over_16ms': frameMs.where((m) => m > 16.667).length,
    };
  });
}
