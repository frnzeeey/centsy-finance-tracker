import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/dashboard/presentation/dashboard_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';

/// The redesigned dashboard (redesign v2 D3): the hero without repeated
/// figures, the month as a split with its result, the accounts strip.
void main() {
  Money php(int minor) => Money(minor, Currencies.php);

  group('keptPercent', () {
    test('to the nearest percent of money in', () {
      // The sample month: 29,185.25 of 36,500.00 is 79.96 %.
      expect(keptPercent(php(2918525), php(3650000)), 80);
      expect(keptPercent(php(50), php(100)), 50);
      expect(keptPercent(php(1049), php(10000)), 10);
      expect(keptPercent(php(1050), php(10000)), 11);
    });

    test('never 100 while anything was spent, never 0 while kept', () {
      expect(keptPercent(php(99999), php(100000)), 99);
      expect(keptPercent(php(1), php(1000000)), 1);
      expect(keptPercent(php(100000), php(100000)), 100);
    });

    test('nothing to say when nothing came in or nothing was kept', () {
      expect(keptPercent(php(0), php(100000)), isNull);
      expect(keptPercent(php(-500), php(100000)), isNull);
      expect(keptPercent(php(500), php(0)), isNull);
    });
  });

  Future<SeededApp> pump(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    Future<void> Function(SeededApp app)? before,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = await SeededApp.create();
    addTearDown(app.db.close);
    await before?.call(app);
    await tester.pumpWidget(
      ProviderScope(overrides: appOverrides(app.db), child: const CentsyApp()),
    );
    await tester.pumpAndSettle();
    return app;
  }

  testWidgets('the month: a split, then its result in words', (tester) async {
    await pump(tester);
    expect(find.byType(SplitSummary), findsOneWidget);
    expect(find.text('Cash flow'), findsOneWidget);
    expect(find.text('Kept 80% of money in'), findsOneWidget);
    expect(find.text('₱29,185.25'), findsOneWidget);
    // The v1 pill is gone; the hero is the only hero-size figure.
    expect(
      find.byWidgetPredicate((w) => w is MoneyText && w.size == MoneySize.hero),
      findsOneWidget,
    );
  });

  testWidgets('"What you have" shows when it differs from available', (
    tester,
  ) async {
    // BPI Savings no longer counted as spendable: what you have (52,000)
    // now differs from what is available to spend (8,370.50).
    await pump(
      tester,
      before: (app) => app.db.customStatement(
        'UPDATE accounts SET is_spendable = 0 WHERE id = ?',
        [app.accountIds['bpi']],
      ),
    );
    expect(find.text('₱8,370.50'), findsOneWidget);
    expect(find.text('What you have'), findsOneWidget);
    expect(find.text('₱52,000.00'), findsOneWidget);
    // In the order of the equation: have, owed, net worth.
    final have = tester.getRect(find.text('What you have'));
    final owed = tester.getRect(find.text('Owed on cards & loans'));
    final net = tester.getRect(find.text('Net worth'));
    expect(have.top, lessThan(owed.top));
    expect(owed.top, lessThan(net.top));
  });

  for (final width in [360.0, 390.0]) {
    testWidgets('$width px: accounts run to the edge, the next one peeks', (
      tester,
    ) async {
      await pump(tester, size: Size(width, 844));
      // Below the fold at this height: bring it into view first.
      // (By scrolling the page: ensureVisible on a card scrolls the strip
      // as well.)
      await tester.drag(find.byType(SplitSummary), const Offset(0, -500));
      await tester.pumpAndSettle();
      final cards = find.byType(WalletCard);
      final first = tester.getRect(cards.at(0));
      final third = tester.getRect(cards.at(2));
      // Lined up with the page's content at the start…
      expect(first.left, Space.lg);
      // …and part of the third card shows at the window's edge.
      expect(third.left, lessThan(width - 16));
      expect(third.right, greaterThan(width));
      expect(first.width, greaterThanOrEqualTo(150));

      // It scrolls to the last account.
      await tester.drag(cards.at(1), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(cards.last).right,
        moreOrLessEquals(width - Space.lg),
      );
    });
  }
}
