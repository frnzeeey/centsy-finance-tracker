import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

/// Redesign N1: the phone's Liquid Glass dock.
void main() {
  const items = [
    GlassDockItem(icon: Symbols.space_dashboard_rounded, label: 'Home'),
    GlassDockItem(icon: Symbols.receipt_long_rounded, label: 'Activity'),
    GlassDockItem(
      icon: Symbols.add_rounded,
      label: 'Add',
      tooltip: 'New transaction',
      action: true,
    ),
    GlassDockItem(icon: Symbols.insights_rounded, label: 'Reports'),
    GlassDockItem(
      icon: Symbols.menu_rounded,
      label: 'More',
      tooltip: 'More, Budgets open',
    ),
  ];

  Future<List<int>> pump(
    WidgetTester tester, {
    int? selected = 0,
    Size size = const Size(360, 640),
    double textScale = 1,
    bool reduceTransparency = false,
    bool reduceMotion = false,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final taps = <int>[];
    var index = selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCentsyTheme(brightness),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: GlassScope(
          reduceTransparency: reduceTransparency,
          child: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              extendBody: true,
              body: const SizedBox.expand(),
              bottomNavigationBar: GlassDock(
                items: items,
                selectedIndex: index,
                onSelected: (i) {
                  taps.add(i);
                  if (!items[i].action) setState(() => index = i);
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return taps;
  }

  Finder capsule() => find.descendant(
    of: find.byType(AnimatedPositioned),
    matching: find.byType(DecoratedBox),
  );
  Finder slot(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(InkWell));

  testWidgets('the capsule holds the selected place, icon and label', (
    tester,
  ) async {
    await pump(tester, selected: 1);
    final capsuleRect = tester.getRect(capsule());
    expect(
      capsuleRect.contains(tester.getCenter(find.text('Activity'))),
      isTrue,
    );
    expect(
      capsuleRect.contains(
        tester.getCenter(find.byIcon(Symbols.receipt_long_rounded)),
      ),
      isTrue,
    );
    final box =
        tester.widget<DecoratedBox>(capsule()).decoration as BoxDecoration;
    expect(
      box.borderRadius,
      BorderRadius.circular(Radii.xl - GlassDock.padding),
      reason: 'concentric with the dock',
    );
  });

  testWidgets('tapping a place slides the capsule there; Add is an action', (
    tester,
  ) async {
    final taps = await pump(tester);
    await tester.tap(find.text('Reports'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final home = tester.getCenter(find.text('Home')).dx;
    final reports = tester.getCenter(find.text('Reports')).dx;
    final mid = tester.getRect(capsule()).center.dx;
    expect(mid, inExclusiveRange(home, reports), reason: 'moving');
    await tester.pumpAndSettle();
    expect(tester.getRect(capsule()).center.dx, closeTo(reports, 1));

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(taps, [3, 2]);
    expect(
      tester.getRect(capsule()).center.dx,
      closeTo(reports, 1),
      reason: 'an action is never selected',
    );
  });

  testWidgets('reduced motion: the capsule moves at once', (tester) async {
    await pump(tester, reduceMotion: true);
    await tester.tap(find.text('Reports'));
    await tester.pump();
    await tester.pump();
    expect(
      tester.getRect(capsule()).center.dx,
      closeTo(tester.getCenter(find.text('Reports')).dx, 1),
    );
  });

  testWidgets('screen readers: labelled buttons, the place selected, '
      'More names the open place', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    expect(
      tester.getSemantics(slot('Home')),
      isSemantics(
        label: 'Home',
        isButton: true,
        isSelected: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(slot('Add')),
      isSemantics(label: 'New transaction', isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(slot('More')),
      isSemantics(
        label: 'More, Budgets open',
        isButton: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
    semantics.dispose();
  });

  testWidgets('targets are at least 48 px', (tester) async {
    await pump(tester);
    for (final l in ['Home', 'Activity', 'Add', 'Reports', 'More']) {
      final s = tester.getSize(slot(l));
      expect(s.width, greaterThanOrEqualTo(TouchTarget.min), reason: l);
      expect(s.height, greaterThanOrEqualTo(TouchTarget.min), reason: l);
    }
  });

  testWidgets('200 % text at 360 px: one line of labels, no overflow', (
    tester,
  ) async {
    await pump(tester, textScale: 2);
    expect(tester.takeException(), isNull);
    final heights = {
      for (final l in ['Home', 'Activity', 'Add', 'Reports', 'More'])
        tester.getSize(find.text(l)).height,
    };
    expect(heights, hasLength(1));
  });

  for (final brightness in Brightness.values) {
    testWidgets('sheen on glass, none with reduced transparency '
        '(${brightness.name})', (tester) async {
      Finder sheen() => find.descendant(
        of: find.byType(GlassDock),
        matching: find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).gradient != null,
        ),
      );
      await pump(tester, brightness: brightness);
      expect(sheen(), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);
      await pump(tester, brightness: brightness, reduceTransparency: true);
      expect(sheen(), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
    });
  }
}
