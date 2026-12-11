import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

const c = CentsyColors.light;

Widget app(Widget home, {bool highContrast = false}) => MaterialApp(
  theme: buildCentsyTheme(Brightness.light),
  builder: highContrast
      ? (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(highContrast: true),
          child: child!,
        )
      : null,
  home: home,
);

/// Fill colour of the (single) glass surface on screen.
Color? glassFill(WidgetTester tester) {
  final boxes = tester.widgetList<DecoratedBox>(
    find.descendant(
      of: find.byType(GlassSurface),
      matching: find.byType(DecoratedBox),
    ),
  );
  for (final b in boxes) {
    final d = b.decoration;
    if (d is BoxDecoration && d.color != null) return d.color;
  }
  return null;
}

Color? textColor(WidgetTester tester, String text) =>
    tester.renderObject<RenderParagraph>(find.text(text)).text.style?.color;

NavigationBar navBar() => NavigationBar(
  destinations: const [
    NavigationDestination(icon: Icon(Symbols.home_rounded), label: 'Home'),
    NavigationDestination(icon: Icon(Symbols.menu_rounded), label: 'More'),
  ],
);

void main() {
  group('GlassSurface', () {
    testWidgets('blurs and tints by default', (tester) async {
      await tester.pumpWidget(
        app(const Scaffold(body: GlassSurface(child: Text('Glass')))),
      );
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(glassFill(tester), c.glassFill);
      expect(textColor(tester, 'Glass'), c.onGlass);
    });

    testWidgets('reduce transparency: opaque surface, no blur', (tester) async {
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: GlassScope(
              reduceTransparency: true,
              child: GlassSurface(child: Text('Glass')),
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(glassFill(tester), c.surface);
    });

    testWidgets('platform high contrast also turns glass opaque', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          const Scaffold(body: GlassSurface(child: Text('Glass'))),
          highContrast: true,
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
      expect(glassFill(tester), c.surface);
    });
  });

  group('FloatingGlassBar', () {
    Future<double> pumpBar(WidgetTester tester, {double safeBottom = 0}) async {
      tester.view
        ..physicalSize = const Size(390, 800)
        ..devicePixelRatio = 1
        ..padding = FakeViewPadding(bottom: safeBottom);
      addTearDown(tester.view.reset);
      late double bodyBottomPadding;
      await tester.pumpWidget(
        app(
          Scaffold(
            extendBody: true,
            body: Builder(
              builder: (context) {
                bodyBottomPadding = MediaQuery.paddingOf(context).bottom;
                return const SizedBox.expand();
              },
            ),
            bottomNavigationBar: FloatingGlassBar(child: navBar()),
          ),
        ),
      );
      return bodyBottomPadding;
    }

    Rect glassRect(WidgetTester tester) => tester.getRect(
      find.descendant(
        of: find.byType(FloatingGlassBar),
        matching: find.byType(GlassSurface),
      ),
    );

    testWidgets('floats inset from the edges, glass colours on labels', (
      tester,
    ) async {
      final bodyPadding = await pumpBar(tester);
      final r = glassRect(tester);
      expect(r.left, Space.md);
      expect(r.right, 390 - Space.md);
      expect(r.bottom, 800 - Space.md);
      expect(r.height, Heights.navBar);
      // Pages learn how much to pad so their end clears the bar.
      expect(bodyPadding, Heights.navBar + Space.md);
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(textColor(tester, 'More'), c.onGlassSecondary);
    });

    testWidgets('sits above the system gesture area', (tester) async {
      final bodyPadding = await pumpBar(tester, safeBottom: 34);
      expect(glassRect(tester).bottom, 800 - 34);
      expect(bodyPadding, Heights.navBar + 34);
    });
  });

  group('sheets and dialogs', () {
    Future<void> open(
      WidgetTester tester,
      void Function(BuildContext) show,
    ) async {
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => show(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
    }

    testWidgets('glass sheet: frosted, own drag handle, glass list colours', (
      tester,
    ) async {
      await open(
        tester,
        (context) => showCentsySheet<void>(
          context: context,
          glass: true,
          builder: (_) => ListTile(
            leading: const Icon(Symbols.savings_rounded),
            title: const Text('Budgets'),
            onTap: () {},
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(textColor(tester, 'Budgets'), c.onGlass);
      final sheet = tester.widget<BottomSheet>(find.byType(BottomSheet));
      expect(sheet.showDragHandle, isFalse);
      expect(sheet.backgroundColor, Colors.transparent);
    });

    testWidgets('content sheet stays opaque (amounts never on glass)', (
      tester,
    ) async {
      await open(
        tester,
        (context) => showCentsySheet<void>(
          context: context,
          builder: (_) => const Text('₱1,234.00'),
        ),
      );
      expect(find.text('₱1,234.00'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets('glass dialog names its route and returns the choice', (
      tester,
    ) async {
      bool? result;
      await open(tester, (context) async {
        result = await showGlassDialog<bool>(
          context: context,
          builder: (d) => GlassDialog(
            title: 'Delete transaction?',
            message: 'This cannot be undone.',
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(d, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
      });
      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              (w.properties.namesRoute ?? false) &&
              w.properties.label == 'Delete transaction?',
        ),
        findsOneWidget,
      );
      expect(textColor(tester, 'This cannot be undone.'), c.onGlassSecondary);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(result, isTrue);
      expect(find.byType(GlassDialog), findsNothing);
    });
  });

  group('toast', () {
    testWidgets('shows a glass message with tone icon and an action', (
      tester,
    ) async {
      var undone = 0;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showToast(
                  context,
                  'Transaction saved',
                  tone: ToastTone.success,
                  actionLabel: 'Undo',
                  onAction: () => undone++,
                ),
                child: const Text('Save'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Transaction saved'), findsOneWidget);
      expect(textColor(tester, 'Transaction saved'), c.onGlass);
      expect(find.byIcon(Symbols.check_circle_rounded), findsOneWidget);
      expect(find.byType(BackdropFilter), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(undone, 1);
      expect(find.text('Transaction saved'), findsNothing);
    });

    // M7.5: with TalkBack, "Transaction deleted" went before its Undo could
    // be reached, so deletes meant to be undone stayed.
    for (final reader in [false, true]) {
      testWidgets('a toast with an action ${reader ? 'stays while a screen '
                    'reader is on' : 'goes after a few seconds'}; one without '
          'goes either way', (tester) async {
        if (reader) {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(accessibleNavigation: true);
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
        }
        await tester.pumpWidget(
          app(
            Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    TextButton(
                      onPressed: () => showToast(
                        context,
                        'Transaction deleted',
                        actionLabel: 'Undo',
                        onAction: () {},
                      ),
                      child: const Text('A'),
                    ),
                    TextButton(
                      onPressed: () => showToast(context, 'Saved'),
                      child: const Text('B'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('A'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 30));
        await tester.pumpAndSettle();
        expect(
          find.text('Transaction deleted'),
          reader ? findsOneWidget : findsNothing,
        );

        await tester.tap(find.text('B'));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 30));
        await tester.pumpAndSettle();
        expect(find.text('Transaction deleted'), findsNothing);
        expect(find.text('Saved'), findsNothing);
      });
    }

    testWidgets('a new toast replaces the current one', (tester) async {
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => showToast(context, 'First'),
                    child: const Text('A'),
                  ),
                  TextButton(
                    onPressed: () =>
                        showToast(context, 'Second', tone: ToastTone.problem),
                    child: const Text('B'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('A'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('B'));
      await tester.pumpAndSettle();
      expect(find.text('First'), findsNothing);
      expect(find.text('Second'), findsOneWidget);
      expect(find.byIcon(Symbols.error_rounded), findsOneWidget);
    });
  });

  group('loading and error states', () {
    double opacity(WidgetTester tester) => tester
        .widget<FadeTransition>(
          find.descendant(
            of: find.byType(Skeleton),
            matching: find.byType(FadeTransition),
          ),
        )
        .opacity
        .value;

    testWidgets('skeleton pulses and reads as one "Loading"', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        app(const Scaffold(body: SkeletonRows(count: 3))),
      );
      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      expect(find.byType(SkeletonBox), findsNWidgets(12));
      await tester.pump(Motion.pulse ~/ 2);
      expect(opacity(tester), lessThan(1));
      // Replace it so the repeating animation stops before teardown.
      await tester.pumpWidget(const SizedBox());
      semantics.dispose();
    });

    testWidgets('skeleton stays still under reduced motion', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCentsyTheme(Brightness.light),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const Scaffold(body: SkeletonRows()),
        ),
      );
      await tester.pumpAndSettle(); // would time out if it animated
      expect(opacity(tester), 1);
    });

    testWidgets('error state announces itself and offers a retry', (
      tester,
    ) async {
      var retries = 0;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: ErrorState(
              title: "Couldn't load",
              message: 'Your data is safe.',
              onRetry: () => retries++,
            ),
          ),
        ),
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && (w.properties.liveRegion ?? false),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Try again'));
      expect(retries, 1);
    });

    testWidgets('error state without a retry has no button', (tester) async {
      await tester.pumpWidget(
        app(
          const Scaffold(
            body: ErrorState(title: 'Failed', message: 'Details.'),
          ),
        ),
      );
      expect(find.text('Try again'), findsNothing);
      expect(find.byIcon(Symbols.error_rounded), findsOneWidget);
    });
  });

  group('CategoryTile', () {
    testWidgets('long single words shrink instead of breaking mid-word', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final label in ['Food', 'Transportation', 'Entertainment'])
                  SizedBox(
                    width: 88,
                    child: CategoryTile(
                      icon: Symbols.label_rounded,
                      label: label,
                      selected: label == 'Food',
                      onTap: () => taps++,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      final oneLine = tester.getSize(find.text('Food')).height;
      for (final word in ['Transportation', 'Entertainment']) {
        expect(
          tester.getSize(find.text(word)).height,
          lessThan(oneLine * 1.5),
          reason: '$word stays on one line',
        );
      }
      await tester.tap(find.text('Transportation'));
      expect(taps, 1);
      expect(
        tester.getSemantics(find.byType(CategoryTile).first),
        isSemantics(label: 'Food', isButton: true, isSelected: true),
      );
    });

    test('columns: about 84 px each, 3 to 6', () {
      expect(CategoryTile.columnsFor(200), 3);
      expect(CategoryTile.columnsFor(358), 4);
      expect(CategoryTile.columnsFor(2000), 6);
    });

    for (final (labels, cols) in [
      (['Food', 'Bills', 'Groceries', 'Health'], 4),
      (['Food', 'Bills', 'Transportation', 'Health'], 3),
    ]) {
      testWidgets('a 358 px grid of $labels: $cols columns, all at 13 px', (
        tester,
      ) async {
        tester.view
          ..physicalSize = const Size(358, 600)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          app(
            Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: CategoryGrid(
                  children: [
                    for (final l in labels)
                      CategoryTile(
                        icon: Symbols.label_rounded,
                        label: l,
                        onTap: () {},
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        final tops = {
          for (final l in labels) tester.getTopLeft(find.text(l)).dy.round(),
        };
        expect(tops, hasLength(cols == 4 ? 1 : 2));
        for (final l in labels) {
          expect(tester.widget<Text>(find.text(l)).style?.fontSize, 13);
        }
      });
    }

    test('columns: fewer, down to 3, until the widest word fits (B7)', () {
      // 358 px: 4 columns leave 74.5 px for a label; "Transportation"
      // needs about 91 px at 13 px.
      expect(CategoryTile.columnsFor(358, widestWord: 60), 4);
      expect(CategoryTile.columnsFor(358, widestWord: 91), 3);
      expect(CategoryTile.columnsFor(358, widestWord: 500), 3);
      expect(CategoryTile.columnsFor(600, widestWord: 91), 5);
    });
  });

  group('BudgetRing', () {
    Future<void> pumpRing(WidgetTester tester, int spent) => tester.pumpWidget(
      app(
        Scaffold(
          body: BudgetRing(
            spent: Money(spent, Currencies.php),
            limit: Money(10000, Currencies.php),
          ),
        ),
      ),
    );

    testWidgets('percent in words and text; colour by band', (tester) async {
      for (final (spent, label, color) in [
        (4500, 'Spent 45 percent of budget', c.textPrimary),
        (8600, 'Spent 86 percent of budget', c.warning),
        (11200, 'Spent 112 percent of budget, over budget', c.error),
      ]) {
        await pumpRing(tester, spent);
        expect(find.bySemanticsLabel(label), findsOneWidget);
        final percent = '${spent ~/ 100}%';
        expect(textColor(tester, percent), color, reason: percent);
      }
    });
  });

  group('CategoryIcon', () {
    testWidgets('tinted glyph on a soft container; sage by default', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          Scaffold(
            body: Row(
              children: [
                const CategoryIcon(Symbols.label_rounded),
                CategoryIcon(Symbols.restaurant_rounded, tint: c.chart[0]),
              ],
            ),
          ),
        ),
      );
      Color? fill(int i) =>
          (tester
                      .widgetList<Container>(find.byType(Container))
                      .elementAt(i)
                      .decoration
                  as BoxDecoration?)
              ?.color;
      expect(fill(0), tintContainer(c, c.primary));
      expect(fill(1), tintContainer(c, c.chart[0]));
      expect(
        tester.widget<Icon>(find.byIcon(Symbols.restaurant_rounded)).color,
        c.chart[0],
      );
      expect(
        tester.getSize(find.byType(CategoryIcon).first),
        const Size(40, 40),
      );
    });
  });
}
