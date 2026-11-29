// The dashboard's account deck (redesign N4) in the real app on a device:
// drag, fling, the page scrolling from outside the deck, the buttons, the
// keys, the screen-reader value and adjust actions, and frame times while
// dragging. Uses its own database file and key name (10 accounts, 50
// transactions, onboarding done); the app's real data is untouched.
//
// The deck is the phone layout. A phone runs at its own size; a desktop
// window is set to a 390 × 844 view first (the deck is not shown wide).
//
// ```sh
// flutter test integration_test/card_deck_test.dart -d DEVICE
// # Frame times (build/deck_drag.json):
// flutter drive --profile --driver=test_driver/perf_driver.dart \
//   --target=integration_test/card_deck_test.dart -d DEVICE
// ```
import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/app/layout/window_size.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/database_key_store.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../test/support/large_ledger.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  late CentsyDatabase db;

  setUpAll(() async {
    final dir = Directory(
      p.join((await getApplicationSupportDirectory()).path, 'integration_test'),
    );
    await dir.create(recursive: true);
    final file = File(p.join(dir.path, 'card_deck.db'));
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
        keyName: 'centsy.integration_test.card_deck.key',
      ),
    );
    await seedLargeLedger(db, transactions: 50);
    await SettingsRepository(
      db,
      clock: const SystemClock(),
    ).write(SettingKeys.onboardingComplete, 'true');
  });

  final deckFinder = find.byType(CardStack);
  // The deck's own drag area (the outermost detector inside it).
  final area = find
      .descendant(of: deckFinder, matching: find.byType(GestureDetector))
      .first;
  final page = find
      .byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      )
      .first;

  CardStackState deck(WidgetTester tester) =>
      tester.state<CardStackState>(deckFinder);

  /// Opens the dashboard with the deck in view.
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWith((ref) async => db)],
        child: const CentsyApp(),
      ),
    );
    final shell = find.byWidgetPredicate(
      (w) => w is GlassDock || w is NavigationRail,
    );
    for (var i = 0; i < 200 && shell.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    final context = tester.element(find.byType(Scaffold).first);
    if (WindowSizeClass.of(context) != WindowSizeClass.compact) {
      final dpr = tester.view.devicePixelRatio;
      tester.view.physicalSize = const Size(390, 844) * dpr;
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpAndSettle();
    }
    for (var i = 0; i < 200 && deckFinder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(deckFinder, findsOneWidget);
    // Centred: at the top the floating header would cover it.
    await Scrollable.ensureVisible(tester.element(area), alignment: 0.5);
    await tester.pumpAndSettle();
    final size = MediaQuery.sizeOf(tester.element(deckFinder));
    debugPrint(
      'DECK window=${size.width.round()}x${size.height.round()} '
      'deck=${tester.getSize(area).width.round()}x${tester.getSize(area).height.round()} cards=${tester.widget<CardStack>(deckFinder).itemCount}',
    );
  }

  testWidgets(
    'drag, fling, buttons, keys and screen-reader actions move '
    'the deck; the page scrolls from outside it',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await open(tester);
      final widget = tester.widget<CardStack>(deckFinder);
      final n = widget.itemCount;
      expect(n, greaterThan(2));

      // Drag up: the next card; a short drag springs back; down: back.
      await tester.timedDrag(
        area,
        const Offset(0, -150),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(deck(tester).index, 1);
      await tester.timedDrag(
        area,
        const Offset(0, -40),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(deck(tester).index, 1, reason: 'a short drag springs back');
      await tester.timedDrag(
        area,
        const Offset(0, 150),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(deck(tester).index, 0);

      // A hard fling moves one card, never more.
      await tester.fling(area, const Offset(0, -200), 4000);
      await tester.pumpAndSettle();
      expect(deck(tester).index, 1);
      await tester.fling(area, const Offset(0, 200), 4000);
      await tester.pumpAndSettle();
      expect(deck(tester).index, 0);
      expect(deck(tester).position, 0);

      // Past the first card the deck gives and springs back.
      await tester.timedDrag(
        area,
        const Offset(0, 300),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(deck(tester).position, 0);

      // The deck owns its drags; the page scrolls from outside it.
      final scroll = tester.state<ScrollableState>(page).position;
      final before = scroll.pixels;
      await tester.timedDrag(
        area,
        const Offset(0, -150),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(scroll.pixels, before, reason: 'a drag on the deck');
      expect(deck(tester).index, 1);
      final header = find.widgetWithText(SectionHeader, 'Accounts');
      await tester.timedDrag(
        header,
        const Offset(0, 100),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(scroll.pixels, lessThan(before), reason: 'a drag beside it');
      // Centred: at the top the floating header would cover it.
      await Scrollable.ensureVisible(tester.element(area), alignment: 0.5);
      await tester.pumpAndSettle();

      // Buttons.
      await tester.tap(
        find.widgetWithIcon(IconButton, Symbols.keyboard_arrow_up_rounded),
      );
      await tester.pumpAndSettle();
      expect(deck(tester).index, 0);
      await tester.tap(
        find.widgetWithIcon(IconButton, Symbols.keyboard_arrow_down_rounded),
      );
      await tester.pumpAndSettle();
      expect(deck(tester).index, 1);
      expect(find.text('2 of $n'), findsOneWidget);

      // Screen readers: the value names the front card; increase and
      // decrease move it.
      SemanticsNode node() => tester.getSemantics(
        find.descendant(of: deckFinder, matching: find.byType(Focus)).first,
      );
      expect(node().value, '${widget.labelFor(1)}, 2 of $n');
      expect(node().increasedValue, '${widget.labelFor(2)}, 3 of $n');
      node().owner!.performAction(node().id, SemanticsAction.increase);
      await tester.pumpAndSettle();
      expect(deck(tester).index, 2);
      node().owner!.performAction(node().id, SemanticsAction.decrease);
      await tester.pumpAndSettle();
      expect(deck(tester).index, 1);

      // Keys: with the deck focused, arrows move it and Enter opens the
      // front card.
      final focus = tester
          .widget<Focus>(
            find.descendant(of: deckFinder, matching: find.byType(Focus)).first,
          )
          .focusNode!;
      focus.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pumpAndSettle();
      expect(deck(tester).index, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(deck(tester).index, 2);
      final name = widget.labelFor(2);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      for (var i = 0; i < 100 && deckFinder.evaluate().isNotEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.pumpAndSettle();
      expect(deckFinder, findsNothing, reason: 'the account page is open');
      expect(find.text(name), findsWidgets);
      semantics.dispose();
    },
    // Profile builds drop the key tables sendKeyEvent needs; profile
    // runs measure frame times only.
    skip: kProfileMode,
  );

  testWidgets('frame times while dragging the deck', (tester) async {
    await open(tester);
    final timings = <FrameTiming>[];
    void collect(List<FrameTiming> t) => timings.addAll(t);
    SchedulerBinding.instance.addTimingsCallback(collect);
    for (var i = 0; i < 5; i++) {
      for (final dy in [-150.0, -150.0, 150.0, 150.0]) {
        await tester.timedDrag(
          area,
          Offset(0, dy),
          const Duration(milliseconds: 400),
        );
        for (var j = 0; j < 20; j++) {
          await tester.pump(const Duration(milliseconds: 16));
        }
      }
      await tester.fling(area, const Offset(0, -120), 3000);
      for (var j = 0; j < 20; j++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.fling(area, const Offset(0, 120), 3000);
      for (var j = 0; j < 20; j++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
    SchedulerBinding.instance.removeTimingsCallback(collect);
    expect(deck(tester).index, 0);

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
    final report = {
      'frames': timings.length,
      'build': stats(timings.map((t) => t.buildDuration)),
      'raster': stats(timings.map((t) => t.rasterDuration)),
      'over_16ms': timings
          .where((t) => t.buildDuration + t.rasterDuration > budget)
          .length,
    };
    debugPrint('DECK_FRAMES $report');
    binding.reportData ??= {};
    binding.reportData!['deck_drag'] = report;
  });
}
