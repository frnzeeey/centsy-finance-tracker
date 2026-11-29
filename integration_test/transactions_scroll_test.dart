// M3.2 acceptance (MASTER_ROADMAP): 50,000 transactions scroll smoothly
// and filters stay correct. Run in profile mode:
//
//   flutter drive --profile --driver=test_driver/perf_driver.dart \
//     --target=integration_test/transactions_scroll_test.dart -d <device>
//
// Writes build/transactions_50k.json. Uses its own database file and key
// name; the app's real data is untouched.
import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/app/router.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/database_key_store.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../test/support/large_ledger.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('50,000 transactions: open, scroll deep, filter', (tester) async {
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'integration_test'),
    );
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, 'scroll_50k.db'));
    for (final f in [
      file,
      File('${file.path}-wal'),
      File('${file.path}-shm'),
    ]) {
      if (f.existsSync()) await f.delete();
    }
    final keyStore = SecureStorageDatabaseKeyStore(
      keyName: 'centsy.integration_test.scroll_50k.key',
    );
    final db = await CentsyDatabase.open(file, keyStore);
    final seeding = Stopwatch()..start();
    await seedLargeLedger(db);
    await SettingsRepository(
      db,
      clock: const SystemClock(),
    ).write(SettingKeys.onboardingComplete, 'true');
    seeding.stop();

    Future<void> waitFor(Finder f) async {
      for (var i = 0; i < 300 && f.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(f, findsWidgets);
    }

    final open = Stopwatch()..start();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) async => db),
          routerProvider.overrideWithValue(
            buildRouter(initialLocation: '/transactions'),
          ),
        ],
        child: const CentsyApp(),
      ),
    );
    // Phone rows or the wide table's rows, whichever layout the window gets.
    final rows = find.byWidgetPredicate(
      (w) =>
          w.runtimeType.toString() == 'TransactionRow' ||
          w.runtimeType.toString() == '_TableRow',
    );
    await waitFor(rows);
    open.stop();

    // Scroll deep: each fling travels far; pages load on the way.
    final timings = <FrameTiming>[];
    void collect(List<FrameTiming> t) => timings.addAll(t);
    SchedulerBinding.instance.addTimingsCallback(collect);
    final list = find.byType(Scrollable).first;
    for (var i = 0; i < 25; i++) {
      await tester.fling(list, const Offset(0, -1500), 6000);
      for (var j = 0; j < 30; j++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
    SchedulerBinding.instance.removeTimingsCallback(collect);

    // Filters: switch to Income and wait for the list to show only income.
    tester.state<ScrollableState>(list).position.jumpTo(0);
    await tester.pumpAndSettle();
    final filter = Stopwatch()..start();
    await tester.tap(
      find.descendant(
        of: find.byWidgetPredicate((w) => w is CentsySegmented),
        matching: find.text('Income'),
      ),
    );
    // Done when no expense category (C0–C11 in this dataset) is listed any
    // more: C12 alone is already on screen before filtering.
    final expense = RegExp(r'^C([0-9]|1[01])$');
    bool expensesShown() => find
        .byWidgetPredicate((w) => w is Text && expense.hasMatch(w.data ?? ''))
        .evaluate()
        .isNotEmpty;
    expect(expensesShown(), isTrue, reason: 'mixed before filtering');
    for (var i = 0; i < 600 && expensesShown(); i++) {
      await tester.pump(const Duration(milliseconds: 5));
    }
    filter.stop();
    expect(expensesShown(), isFalse, reason: 'only income after filtering');
    expect(find.text('C12'), findsWidgets);

    double percentile(List<double> xs, double q) {
      final s = [...xs]..sort();
      return s[((s.length - 1) * q).round()];
    }

    Map<String, num> stats(Iterable<Duration> ds) {
      final ms = [for (final d in ds) d.inMicroseconds / 1000];
      return {
        'average_ms': ms.reduce((a, b) => a + b) / ms.length,
        'p90_ms': percentile(ms, 0.9),
        'p99_ms': percentile(ms, 0.99),
        'worst_ms': percentile(ms, 1),
      };
    }

    expect(timings, isNotEmpty);
    binding.reportData ??= {};
    binding.reportData!['transactions_50k'] = {
      'seed_ms': seeding.elapsedMilliseconds,
      'first_rows_ms': open.elapsedMilliseconds,
      'filter_ms': filter.elapsedMilliseconds,
      'frames': timings.length,
      'build': stats(timings.map((t) => t.buildDuration)),
      'raster': stats(timings.map((t) => t.rasterDuration)),
      'over_16ms': timings
          .where(
            (t) =>
                t.buildDuration + t.rasterDuration >
                const Duration(microseconds: 16667),
          )
          .length,
    };
    // The database stays open: the screen's live queries still use it
    // while the driver collects the report.
  });
}
