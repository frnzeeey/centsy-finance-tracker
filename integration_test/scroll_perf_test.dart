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

/// Frame timings while scrolling under the floating glass nav bar, with the
/// blur and without it (Reduce transparency), on the two long screens of
/// redesign v2: the dashboard (hero stage, wallets, list groups) and
/// Activity (glass header with pinned search, days as list groups).
/// Measures what the blur costs (REDESIGN_V2_AUDIT §5, D10). Run in
/// profile mode:
///
/// ```sh
/// flutter drive --profile --driver=test_driver/perf_driver.dart \
///   --target=integration_test/scroll_perf_test.dart -d DEVICE
/// ```
///
/// Writes `build/scroll_SCREEN_MODE.json`. Uses its own database
/// file and key name (2,000 seeded transactions); the app's real data is
/// untouched.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  late CentsyDatabase db;

  setUpAll(() async {
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'integration_test'),
    );
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, 'scroll_perf.db'));
    for (final f in [
      file,
      File('${file.path}-wal'),
      File('${file.path}-shm'),
    ]) {
      if (f.existsSync()) await f.delete();
    }
    db = await CentsyDatabase.open(
      file,
      SecureStorageDatabaseKeyStore(
        keyName: 'centsy.integration_test.scroll_perf.key',
      ),
    );
    await seedLargeLedger(db, transactions: 2000);
    await SettingsRepository(
      db,
      clock: const SystemClock(),
    ).write(SettingKeys.onboardingComplete, 'true');
  });

  // The page's own vertical list, not a horizontal strip inside it.
  final page = find
      .byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      )
      .first;

  for (final (screen, location, ready) in [
    ('dashboard', '/', find.byType(HeroStage)),
    (
      'activity',
      '/transactions',
      find.byWidgetPredicate(
        (w) =>
            w.runtimeType.toString() == 'TransactionRow' ||
            w.runtimeType.toString() == '_TableRow',
      ),
    ),
  ]) {
    for (final (mode, reduce) in [('glass', false), ('opaque', true)]) {
      testWidgets('scroll $screen: $mode', (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWith((ref) async => db),
              routerProvider.overrideWithValue(
                buildRouter(initialLocation: location),
              ),
            ],
            child: GlassScope(
              reduceTransparency: reduce,
              child: const CentsyApp(),
            ),
          ),
        );
        // Real I/O on a background isolate: wait for content, not settle.
        for (var i = 0; i < 300 && ready.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(ready, findsWidgets);
        await tester.pump(const Duration(seconds: 1));

        final timings = <FrameTiming>[];
        void collect(List<FrameTiming> t) => timings.addAll(t);
        SchedulerBinding.instance.addTimingsCallback(collect);
        for (var i = 0; i < 5; i++) {
          await tester.fling(page, const Offset(0, -700), 2500);
          for (var j = 0; j < 60; j++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          await tester.fling(page, const Offset(0, 700), 2500);
          for (var j = 0; j < 60; j++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
        }
        // Timings arrive in batches; give the last batch time to land.
        await Future<void>.delayed(const Duration(milliseconds: 500));
        SchedulerBinding.instance.removeTimingsCallback(collect);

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
        const budget = Duration(microseconds: 16667); // 60 Hz
        binding.reportData ??= {};
        binding.reportData!['scroll_${screen}_$mode'] = {
          'frames': timings.length,
          'build': stats(timings.map((t) => t.buildDuration)),
          'raster': stats(timings.map((t) => t.rasterDuration)),
          'over_16ms': timings
              .where((t) => t.buildDuration + t.rasterDuration > budget)
              .length,
        };
      });
    }
  }
}
