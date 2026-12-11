import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

/// Redesign N4: the vertical card deck on the phone dashboard.
void main() {
  late List<int> taps;
  late List<int> opened;
  late List<int> builds;

  /// A deck of [count] cards labelled "Card 0"…; card 2 is taller, so the
  /// deck must take the tallest card's height.
  Future<void> pump(
    WidgetTester tester, {
    int count = 5,
    double textScale = 1,
    bool reduceMotion = false,
  }) async {
    tester.view
      ..physicalSize = const Size(360, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    taps = [];
    opened = [];
    builds = [];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildCentsyTheme(Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(disableAnimations: reduceMotion),
          child: child!,
        ),
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(Space.lg),
            children: [
              const SizedBox(height: 100),
              CardStack(
                semanticLabel: 'Accounts',
                itemCount: count,
                labelFor: (i) => 'Card $i',
                onOpen: opened.add,
                itemBuilder: (context, i) => ObjectSurface(
                  padding: EdgeInsets.zero,
                  child: InkWell(
                    onTap: () => taps.add(i),
                    child: Builder(
                      builder: (_) {
                        builds.add(i);
                        return Padding(
                          padding: EdgeInsets.all(i == 2 ? 40 : Space.lg),
                          child: Text('Card $i'),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 1000),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  CardStackState deck(WidgetTester tester) =>
      tester.state<CardStackState>(find.byType(CardStack));

  Finder surfaceOf(int i) => find.ancestor(
    of: find.text('Card $i'),
    matching: find.byType(ObjectSurface),
  );

  Finder button(IconData icon) => find.widgetWithIcon(IconButton, icon);
  final next = button(Symbols.keyboard_arrow_down_rounded);
  final previous = button(Symbols.keyboard_arrow_up_rounded);

  bool painted(WidgetTester tester, int i) => tester
      .widget<Visibility>(
        find.ancestor(of: surfaceOf(i), matching: find.byType(Visibility)),
      )
      .visible;

  testWidgets('one card in front, the next two peeking below it, every '
      'card the tallest one\'s height', (tester) async {
    await pump(tester);
    final front = tester.getRect(surfaceOf(0));
    final tall = tester.getRect(surfaceOf(2));
    // Laid out at one height (getRect is after the narrowing).
    expect(
      tester.getSize(surfaceOf(0)).height,
      tester.getSize(surfaceOf(2)).height,
    );
    // Card 1 shows a peek below card 0; card 2 another below that.
    expect(tester.getRect(surfaceOf(1)).bottom - front.bottom, CardStack.peek);
    expect(tall.bottom - front.bottom, 2 * CardStack.peek);
    // Narrower behind.
    expect(tester.getRect(surfaceOf(1)).width, lessThan(front.width));
    expect(
      [for (var i = 0; i < 5; i++) painted(tester, i)],
      [true, true, true, false, false],
    );
    expect(find.text('1 of 5'), findsOneWidget);
  });

  testWidgets('drag up for the next card, down for the previous; a short '
      'drag springs back', (tester) async {
    await pump(tester);
    final area = find.byType(CardStack);
    await tester.timedDrag(
      surfaceOf(0),
      const Offset(0, -150),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(deck(tester).index, 1);
    expect(deck(tester).position, 1);
    expect(find.text('2 of 5'), findsOneWidget);

    await tester.timedDrag(
      area,
      const Offset(0, -40),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(deck(tester).index, 1, reason: 'not far enough');

    await tester.timedDrag(
      area,
      const Offset(0, 150),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(deck(tester).index, 0);
  });

  testWidgets('a drag only moves and fades the cards: each card is built '
      'once per card change, not on every frame (M7.5, a phone)', (
    tester,
  ) async {
    await pump(tester);
    builds.clear();
    // About 60 frames of dragging, across one card; card 3 comes into
    // view and card 0 leaves it.
    await tester.timedDrag(
      find.byType(CardStack),
      const Offset(0, -150),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(deck(tester).index, 1);
    // The front card changed once, so the deck was built once: each of
    // the 5 cards at most once more.
    expect(builds.length, lessThanOrEqualTo(5), reason: '$builds');
    expect(painted(tester, 3), isTrue);
  });

  testWidgets('a fling moves one card; past either end the deck gives and '
      'springs back', (tester) async {
    await pump(tester);
    final area = find.byType(CardStack);
    await tester.fling(area, const Offset(0, -60), 1500);
    await tester.pumpAndSettle();
    expect(deck(tester).index, 1);

    await tester.fling(area, const Offset(0, 60), 1500);
    await tester.pumpAndSettle();
    expect(deck(tester).index, 0);

    await tester.timedDrag(
      area,
      const Offset(0, 300),
      const Duration(seconds: 1),
    );
    await tester.pump();
    expect(deck(tester).position, greaterThanOrEqualTo(-0.15));
    await tester.pumpAndSettle();
    expect(deck(tester).position, 0);
  });

  testWidgets('the deck owns vertical drags; the page scrolls from outside '
      'it', (tester) async {
    await pump(tester);
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    await tester.timedDrag(
      surfaceOf(0),
      const Offset(0, -150),
      const Duration(seconds: 1),
    );
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, 0);
    await tester.dragFrom(const Offset(180, 60), const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, greaterThan(0));
  });

  testWidgets('buttons move it, each off at its end', (tester) async {
    await pump(tester);
    expect(tester.widget<IconButton>(previous).onPressed, isNull);
    for (var i = 0; i < 4; i++) {
      await tester.tap(next);
      await tester.pumpAndSettle();
    }
    expect(deck(tester).index, 4);
    expect(find.text('5 of 5'), findsOneWidget);
    expect(tester.widget<IconButton>(next).onPressed, isNull);
    // The last cards: nothing left to peek but the ones gone by.
    expect(painted(tester, 4), isTrue);
    expect(painted(tester, 3), isFalse);
    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(deck(tester).index, 3);
  });

  testWidgets('taps open only the front card', (tester) async {
    await pump(tester);
    await tester.tap(surfaceOf(0));
    expect(taps, [0]);
    // The peek of card 1, below the front card.
    final peek = tester.getRect(surfaceOf(1)).bottomCenter;
    await tester.tapAt(peek - const Offset(0, CardStack.peek / 2));
    expect(taps, [0]);
    await tester.tap(next);
    await tester.pumpAndSettle();
    await tester.tap(surfaceOf(1));
    expect(taps, [0, 1]);
  });

  testWidgets('keys: Tab reaches the deck, arrows move it, Enter opens the '
      'front card; at either end it stays put', (tester) async {
    await pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(deck(tester).index, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(opened, [1]);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(deck(tester).index, 0);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(deck(tester).index, 0);
  });

  testWidgets('screen readers: adjustable, its value names the front card; '
      'only that card is heard', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    final node = tester.getSemantics(find.bySemanticsLabel('Accounts'));
    expect(node.value, 'Card 0, 1 of 5');
    expect(node.increasedValue, 'Card 1, 2 of 5');
    expect(node.getSemanticsData().hasAction(SemanticsAction.increase), isTrue);
    expect(
      node.getSemanticsData().hasAction(SemanticsAction.decrease),
      isFalse,
    );
    expect(find.bySemanticsLabel('Card 0'), findsOneWidget);
    expect(find.bySemanticsLabel('Card 1'), findsNothing);
    // The counter is the deck's value, not said twice.
    expect(find.bySemanticsLabel('1 of 5'), findsNothing);

    node.owner!.performAction(node.id, SemanticsAction.increase);
    await tester.pumpAndSettle();
    expect(deck(tester).index, 1);
    final after = tester.getSemantics(find.bySemanticsLabel('Accounts'));
    expect(after.value, 'Card 1, 2 of 5');
    expect(after.decreasedValue, 'Card 0, 1 of 5');
    expect(find.bySemanticsLabel('Card 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Card 0'), findsNothing);
    semantics.dispose();
  });

  testWidgets('reduced motion: the card comes forward at once', (tester) async {
    await pump(tester, reduceMotion: true);
    await tester.tap(next);
    await tester.pump();
    expect(deck(tester).position, 1);
  });

  testWidgets('one card: no buttons, no peeks; none: nothing', (tester) async {
    await pump(tester, count: 1);
    expect(next, findsNothing);
    final card = tester.getRect(surfaceOf(0));
    expect(tester.getRect(find.byType(CardStack)).height, card.height);
    await pump(tester, count: 0);
    expect(tester.getRect(find.byType(CardStack)).height, 0);
  });

  testWidgets('200 % text: no overflow, the deck grows with its cards', (
    tester,
  ) async {
    await pump(tester, textScale: 2);
    expect(tester.takeException(), isNull);
    expect(
      tester.getSize(surfaceOf(0)).height,
      tester.getSize(surfaceOf(2)).height,
    );
  });
}
