import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

/// Frame timings while scrolling the dashboard under the floating glass
/// bar, with the blur and without it (reduce transparency), to measure
/// what the blur costs (REDESIGN_AUDIT §7). Run in profile mode:
///
///   flutter drive --profile --driver=test_driver/perf_driver.dart \
///     --target=integration_test/scroll_perf_test.dart
///
/// Writes build/scroll_glass.json and build/scroll_opaque.json.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  for (final (name, reduce) in [('glass', false), ('opaque', true)]) {
    testWidgets('scroll the dashboard: $name bar', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: GlassScope(
            reduceTransparency: reduce,
            child: const CentsyApp(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final page = find.byType(SingleChildScrollView).first;

      final timings = <FrameTiming>[];
      void collect(List<FrameTiming> t) => timings.addAll(t);
      SchedulerBinding.instance.addTimingsCallback(collect);
      for (var i = 0; i < 5; i++) {
        await tester.fling(page, const Offset(0, -700), 2500);
        await tester.pumpAndSettle();
        await tester.fling(page, const Offset(0, 700), 2500);
        await tester.pumpAndSettle();
      }
      // Timings arrive in batches; give the last batch time to land.
      await Future<void>.delayed(const Duration(milliseconds: 500));
      SchedulerBinding.instance.removeTimingsCallback(collect);

      double percentile(List<double> xs, double p) {
        final s = [...xs]..sort();
        return s[((s.length - 1) * p).round()];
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
      binding.reportData!['scroll_$name'] = {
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
