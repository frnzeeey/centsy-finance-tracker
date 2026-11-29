import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

/// Redesign N1: the phone's Liquid Glass dock; F1: Add raised in a notch.
void main() {
  /// Taps that reached the page under the dock.
  var pageTaps = 0;

  const items = [
    GlassDockItem(icon: Symbols.home_rounded, label: 'Home'),
    GlassDockItem(icon: Symbols.receipt_long_rounded, label: 'Activity'),
    GlassDockItem(
      icon: Symbols.add_rounded,
      label: 'Add',
      tooltip: 'New transaction',
      action: true,
    ),
    GlassDockItem(icon: Symbols.analytics_rounded, label: 'Reports'),
    GlassDockItem(
      icon: Symbols.grid_view_rounded,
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
    pageTaps = 0;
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
              body: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => pageTaps++,
                child: const SizedBox.expand(),
              ),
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

  /// The raised Add button.
  final add = find.ancestor(
    of: find.byIcon(Symbols.add_rounded),
    matching: find.byType(InkWell),
  );
  final glass = find.descendant(
    of: find.byType(GlassDock),
    matching: find.byType(GlassSurface),
  );

  testWidgets('a small round pill sits behind the selected icon only (F3)', (
    tester,
  ) async {
    await pump(tester, selected: 1);
    final pill = tester.getRect(capsule());
    final icon = tester.getRect(find.byIcon(Symbols.receipt_long_rounded));
    expect(pill.center.dx, closeTo(icon.center.dx, 0.5));
    expect(pill.center.dy, closeTo(icon.center.dy, 0.5));
    expect(pill.size, const Size(56, 32));
    expect(
      pill.contains(tester.getCenter(find.text('Activity'))),
      isFalse,
      reason: 'the label stays on the glass',
    );
    final box =
        tester.widget<DecoratedBox>(capsule()).decoration as BoxDecoration;
    expect(box.borderRadius, BorderRadius.circular(16), reason: 'a pill');
    final label = tester.widget<RichText>(
      find.descendant(
        of: find.text('Activity'),
        matching: find.byType(RichText),
      ),
    );
    expect(label.text.style!.fontWeight, FontWeight.w600);
    expect(label.text.style!.fontSize, 12);
  });

  testWidgets('the glass is 68 px; the pill narrows on narrow screens', (
    tester,
  ) async {
    await pump(tester, size: const Size(320, 640));
    expect(tester.getSize(glass).height, GlassDock.height);
    expect(GlassDock.height, 68);
    final pill = tester.getRect(capsule());
    final home = tester.getRect(find.byIcon(Symbols.home_rounded));
    expect(pill.width, lessThan(56));
    expect(pill.center.dx, closeTo(home.center.dx, 0.5));
    expect(
      pill.left,
      greaterThan(tester.getRect(glass).left + GlassDock.sidePadding),
      reason: 'clear of the rounded end',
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
      tester.getSemantics(add),
      isSemantics(label: 'New transaction', isButton: true, hasTapAction: true),
    );
    // The label under it is part of the button, not a second stop.
    expect(find.bySemanticsLabel('Add'), findsNothing);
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
    for (final s in [
      for (final l in ['Home', 'Activity', 'Reports', 'More'])
        tester.getSize(slot(l)),
      tester.getSize(add),
    ]) {
      expect(s.width, greaterThanOrEqualTo(TouchTarget.min));
      expect(s.height, greaterThanOrEqualTo(TouchTarget.min));
    }
    expect(tester.getSize(add), const Size.square(GlassDock.actionSize));
  });

  group('raised Add (F1)', () {
    for (final width in [320.0, 360.0, 390.0, 412.0, 430.0]) {
      testWidgets('${width.round()} px: centred on the dock\'s top edge, in '
          'a centred notch, fully on screen', (tester) async {
        await pump(tester, size: Size(width, 640));
        expect(tester.takeException(), isNull);
        final button = tester.getRect(add);
        final dock = tester.getRect(glass);
        expect(button.center.dx, closeTo(width / 2, 0.5));
        expect(dock.center.dx, closeTo(width / 2, 0.5));
        expect(button.center.dy, closeTo(dock.top, 0.5));
        expect(button.top, greaterThan(0));
        final shape = tester.widget<GlassSurface>(glass).shape;
        expect(shape, isA<NotchedPillBorder>());
        expect(
          (shape! as NotchedPillBorder).notchRadius,
          GlassDock.actionSize / 2 + GlassDock.notchGap,
        );
        // The label sits under the button, on the others' line.
        expect(tester.getCenter(find.text('Add')).dx, closeTo(width / 2, 0.5));
        expect(
          tester.getCenter(find.text('Add')).dy,
          closeTo(tester.getCenter(find.text('Home')).dy, 0.5),
        );
        // Every place keeps a full target beside the notch.
        for (final l in ['Home', 'Activity', 'Reports', 'More']) {
          expect(
            tester.getSize(slot(l)).width,
            greaterThanOrEqualTo(TouchTarget.min),
            reason: l,
          );
        }
      });
    }

    testWidgets('the button and its label open Add; taps beside the button '
        'and in the notch reach the page', (tester) async {
      final taps = await pump(tester);
      await tester.tap(add);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(taps, [2, 2]);
      expect(pageTaps, 0);

      final button = tester.getRect(add);
      // Above the glass, beside the button.
      await tester.tapAt(button.centerLeft - const Offset(24, 8));
      // In the notch's gap, under the button.
      await tester.tapAt(
        button.bottomCenter + const Offset(0, GlassDock.notchGap / 2),
      );
      await tester.pumpAndSettle();
      expect(pageTaps, 2);
      expect(taps, [2, 2]);
    });

    testWidgets('screen readers and Tab go left to right, the raised '
        'button in the middle', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester);
      const order = [
        'Home',
        'Activity',
        'New transaction',
        'Reports',
        'More, Budgets open',
      ];
      expect([
        for (final n in tester.semantics.simulatedAccessibilityTraversal())
          if (order.contains(n.label)) n.label,
      ], order);
      semantics.dispose();

      final centres = [
        for (final l in ['Home', 'Activity']) tester.getCenter(slot(l)).dx,
        tester.getCenter(add).dx,
        for (final l in ['Reports', 'More']) tester.getCenter(slot(l)).dx,
      ];
      final visited = <double>[];
      for (var i = 0; i < 5; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        visited.add(FocusManager.instance.primaryFocus!.rect.center.dx);
      }
      for (final (i, x) in visited.indexed) {
        expect(x, closeTo(centres[i], 1), reason: 'stop $i');
      }
    });

    testWidgets('pressing sinks it a little; not under reduced motion', (
      tester,
    ) async {
      double scale() => tester
          .widget<AnimatedScale>(
            find.ancestor(of: add, matching: find.byType(AnimatedScale)),
          )
          .scale;
      await pump(tester);
      final press = await tester.startGesture(tester.getCenter(add));
      await tester.pump(const Duration(milliseconds: 200));
      expect(scale(), 0.94);
      await press.up();
      await tester.pumpAndSettle();
      expect(scale(), 1);

      await pump(tester, reduceMotion: true);
      final still = await tester.startGesture(tester.getCenter(add));
      await tester.pump(const Duration(milliseconds: 200));
      expect(scale(), 1);
      await still.up();
    });

    testWidgets('reduce transparency: still notched, solid, no blur', (
      tester,
    ) async {
      await pump(tester, reduceTransparency: true);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(
        find.descendant(
          of: glass,
          matching: find.byWidgetPredicate(
            (w) =>
                w is ClipPath &&
                w.clipper is ShapeBorderClipper &&
                (w.clipper! as ShapeBorderClipper).shape is NotchedPillBorder,
          ),
        ),
        findsOneWidget,
      );
      expect(tester.getRect(add).center.dy, tester.getRect(glass).top);
    });

    testWidgets('a dock without an action stays a plain pill', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCentsyTheme(Brightness.light),
          home: Scaffold(
            bottomNavigationBar: GlassDock(
              selectedIndex: 0,
              onSelected: (_) {},
              items: [items[0], items[1], items[3]],
            ),
          ),
        ),
      );
      expect(tester.widget<GlassSurface>(glass).shape, isNull);
      expect(find.byIcon(Symbols.add_rounded), findsNothing);
    });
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
        of: glass,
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
