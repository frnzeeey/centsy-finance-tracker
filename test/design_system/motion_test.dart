import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/transactions/presentation/add_transaction_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

const maxMotion = Duration(milliseconds: 300);

Money php(int minor) => Money(minor, Currencies.php);

/// The app, optionally with the platform's reduced-motion setting on.
Future<void> pumpApp(WidgetTester tester, {required bool reduced}) async {
  tester.view
    ..physicalSize = const Size(390, 844)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (reduced) {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
  }
  final app = await SeededApp.create();
  addTearDown(app.db.close);
  await tester.pumpWidget(
    ProviderScope(overrides: appOverrides(app.db), child: const CentsyApp()),
  );
}

/// Zero-length frames until the dashboard has loaded its figures (the
/// first frame its sections are on screen).
Future<void> pumpUntilDashboard(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    if (find.byType(Entrance).evaluate().isNotEmpty) return;
    await tester.pump(Duration.zero);
  }
  fail('dashboard never appeared');
}

double heroOpacity(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find
          .descendant(
            of: find.byType(Entrance).first,
            matching: find.byType(FadeTransition),
          )
          .first,
    )
    .opacity
    .value;

/// Lowest opacity of any fade above the add screen (page transition).
double addScreenOpacity(WidgetTester tester) => tester
    .widgetList<FadeTransition>(
      find.ancestor(
        of: find.byType(AddTransactionScreen),
        matching: find.byType(FadeTransition),
      ),
    )
    .fold(1, (low, f) => f.opacity.value < low ? f.opacity.value : low);

/// Zero-length frames until the add screen is built (go_router pushes
/// asynchronously), so its first frame of transition can be inspected.
Future<void> pumpUntilAddScreen(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    if (find.byType(AddTransactionScreen).evaluate().isNotEmpty) return;
    await tester.pump(Duration.zero);
  }
  fail('add screen never appeared');
}

Widget moneyApp(Money amount, {bool reduced = false}) => MaterialApp(
  theme: buildCentsyTheme(Brightness.light),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
    child: child!,
  ),
  home: Scaffold(body: MoneyText(amount, size: MoneySize.title, animate: true)),
);

void main() {
  test('no animation is longer than 300 ms', () {
    for (final d in [
      Motion.state,
      Motion.enter,
      Motion.exit,
      Motion.page,
      for (var order = 0; order < 10; order++) Entrance.durationFor(order),
      const CentsyPageTransitionsBuilder().transitionDuration,
      const CentsyPageTransitionsBuilder().reverseTransitionDuration,
    ]) {
      expect(d, lessThanOrEqualTo(maxMotion));
    }
    // The skeleton pulse is an ambient loop, not a transition.
    expect(Motion.pulse, greaterThan(maxMotion));
  });

  test('every platform uses the Centsy page transition', () {
    final builders = buildCentsyTheme(
      Brightness.light,
    ).pageTransitionsTheme.builders;
    for (final p in TargetPlatform.values) {
      expect(builders[p], isA<CentsyPageTransitionsBuilder>(), reason: '$p');
    }
  });

  group('normal motion', () {
    testWidgets('dashboard sections fade in, then rest', (tester) async {
      await pumpApp(tester, reduced: false);
      await pumpUntilDashboard(tester);
      expect(heroOpacity(tester), lessThan(1));
      await tester.pump(maxMotion);
      expect(heroOpacity(tester), 1);
      await tester.pumpAndSettle();
    });

    testWidgets('pages fade in', (tester) async {
      await pumpApp(tester, reduced: false);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add'));
      await pumpUntilAddScreen(tester);
      expect(addScreenOpacity(tester), lessThan(1));
      await tester.pumpAndSettle();
      expect(addScreenOpacity(tester), 1);
    });

    testWidgets('changing figures crossfade', (tester) async {
      await tester.pumpWidget(moneyApp(php(100000)));
      await tester.pumpWidget(moneyApp(php(250000)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('₱1,000.00'), findsOneWidget, reason: 'leaving');
      expect(find.text('₱2,500.00'), findsOneWidget, reason: 'arriving');
      await tester.pumpAndSettle();
      expect(find.text('₱1,000.00'), findsNothing);
    });
  });

  group('reduced motion', () {
    testWidgets('sections and pages appear at once', (tester) async {
      await pumpApp(tester, reduced: true);
      await pumpUntilDashboard(tester);
      expect(heroOpacity(tester), 1);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add'));
      // First frame of the route: already fully shown. (Flutter also
      // shortens animations to 5 % under reduced motion, so a later frame
      // could not tell the difference.)
      await pumpUntilAddScreen(tester);
      expect(addScreenOpacity(tester), 1, reason: 'no fade');
      await tester.pumpAndSettle();
    });

    testWidgets('figures switch without a crossfade', (tester) async {
      await tester.pumpWidget(moneyApp(php(100000), reduced: true));
      await tester.pumpWidget(moneyApp(php(250000), reduced: true));
      await tester.pump();
      expect(find.text('₱1,000.00'), findsNothing);
      expect(find.text('₱2,500.00'), findsOneWidget);
    });
  });
}
