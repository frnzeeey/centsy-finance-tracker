import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// A deck of cards, one in front and the next ones peeking below it
/// (redesign N4, ADR-059): the dashboard's accounts on phones.
///
/// Every way of moving does the same thing:
/// - **Drag** up for the next card, down for the previous one. The deck
///   owns vertical drags inside its own area (a product-owner decision);
///   the page scrolls from anywhere else.
/// - **Buttons** below it ("Previous card", "Next card"), with "2 of 5".
/// - **Keys:** with the deck focused, the arrow keys move and Enter or
///   Space opens the front card ([onOpen]).
/// - **Screen readers:** the deck is adjustable (swipe up or down in
///   TalkBack, increase and decrease elsewhere) and its value names the
///   front card ("GCash, 2 of 5"). Only the front card is in the
///   semantics tree, with its own tap action.
///
/// Every card is laid out (unseen ones are not painted) so the deck is as
/// tall as its tallest card and every card takes that height: nothing
/// jumps as cards come forward, and 200 % text never clips.
class CardStack extends StatefulWidget {
  const CardStack({
    required this.itemCount,
    required this.itemBuilder,
    required this.labelFor,
    this.onOpen,
    this.onChanged,
    this.semanticLabel = 'Cards',
    super.key,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// What a screen reader calls card [index] ("GCash").
  final String Function(int index) labelFor;

  /// Opens card [index] from the keyboard (taps go to the card itself).
  final ValueChanged<int>? onOpen;
  final ValueChanged<int>? onChanged;

  /// The deck's own name for screen readers ("Accounts").
  final String semanticLabel;

  /// How much of each card behind shows below the one in front.
  static const peek = Space.md;

  /// Cards drawn behind the front one.
  static const behind = 2;

  /// Each card behind is this much narrower than the one in front of it.
  static const shrink = 0.05;

  /// How far a drag travels for one card.
  static const dragPerCard = 120.0;

  /// A fling faster than this (logical px/s) moves a card on its own.
  static const flingVelocity = 300.0;

  @override
  State<CardStack> createState() => CardStackState();
}

/// Public for tests: [index] and [position].
class CardStackState extends State<CardStack>
    with SingleTickerProviderStateMixin {
  /// Index of the front card plus how far a drag or animation has moved
  /// toward the next one (1.4 = card 1, 40 % of the way to card 2).
  late final AnimationController _position = AnimationController.unbounded(
    vsync: this,
  );
  final _focus = FocusNode(debugLabel: 'CardStack');
  var _index = 0;
  var _focused = false;

  int get index => _index;
  double get position => _position.value;
  int get _last => math.max(widget.itemCount - 1, 0);

  @override
  void didUpdateWidget(CardStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Accounts removed (archived elsewhere): stay on a card that exists.
    if (_index > _last) {
      _index = _last;
      _position.value = _index.toDouble();
    }
  }

  @override
  void dispose() {
    _position.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Brings card [to] to the front (clamped to the deck).
  void show(int to) {
    final target = to.clamp(0, _last);
    if (target != _index) {
      setState(() => _index = target);
      widget.onChanged?.call(target);
    }
    final duration = Motion.of(context, Motion.enter);
    if (duration == Duration.zero) {
      _position.value = target.toDouble();
    } else {
      _position.animateTo(
        target.toDouble(),
        duration: duration,
        curve: Motion.curve,
      );
    }
  }

  void _next() => show(_index + 1);
  void _previous() => show(_index - 1);

  void _dragStart(DragStartDetails _) => _position.stop();

  void _dragUpdate(DragUpdateDetails d) {
    // Up (negative dy) moves toward the next card; past either end the
    // deck gives a little and springs back.
    var p = _position.value - d.primaryDelta! / CardStack.dragPerCard;
    const give = 0.15;
    if (p < 0) p = math.max(p, -give);
    if (p > _last) p = math.min(p, _last + give);
    _position.value = p;
  }

  void _dragEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    final p = _position.value;
    final target = v <= -CardStack.flingVelocity
        ? p.floor() + 1
        : v >= CardStack.flingVelocity
        ? p.ceil() - 1
        : p.round();
    // A fling moves at most one card from where the drag started.
    show(target.clamp(_index - 1, _index + 1));
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = e.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown && _index < _last) {
      _next();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp && _index > 0) {
      _previous();
      return KeyEventResult.handled;
    }
    if (e is KeyDownEvent &&
        widget.onOpen != null &&
        (key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter ||
            key == LogicalKeyboardKey.space)) {
      widget.onOpen!(_index);
      return KeyEventResult.handled;
    }
    // At either end the page keeps its arrow keys.
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.itemCount == 0) return const SizedBox.shrink();
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final n = widget.itemCount;
    final reserve = math.min(n - 1, CardStack.behind) * CardStack.peek;
    final hasPrevious = _index > 0;
    final hasNext = _index < _last;
    final value = '${widget.labelFor(_index)}, ${_index + 1} of $n';
    // Built once per build, not on every frame of a drag: the animation
    // only moves and fades them, and the same instances let Flutter skip
    // rebuilding each card (found on a phone, M7.5).
    final cards = [for (var i = 0; i < n; i++) widget.itemBuilder(context, i)];

    final deck = AnimatedBuilder(
      animation: _position,
      builder: (context, _) {
        final p = _position.value;
        // Back to front: deepest first, so the card leaving is on top.
        return IntrinsicHeight(
          child: Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              for (var i = n - 1; i >= 0; i--)
                _card(cards[i], i, i - p, reserve),
            ],
          ),
        );
      },
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          container: true,
          label: widget.semanticLabel,
          value: value,
          increasedValue: hasNext
              ? '${widget.labelFor(_index + 1)}, ${_index + 2} of $n'
              : null,
          decreasedValue: hasPrevious
              ? '${widget.labelFor(_index - 1)}, $_index of $n'
              : null,
          onIncrease: hasNext ? _next : null,
          onDecrease: hasPrevious ? _previous : null,
          child: Focus(
            focusNode: _focus,
            onKeyEvent: _onKey,
            onFocusChange: (f) => setState(() => _focused = f),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragStart: _dragStart,
              onVerticalDragUpdate: _dragUpdate,
              onVerticalDragEnd: _dragEnd,
              // The focus ring goes around the front card only, and only
              // for the keyboard.
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  deck,
                  if (_focused &&
                      FocusManager.instance.highlightMode ==
                          FocusHighlightMode.traditional)
                    Positioned(
                      left: -3,
                      top: -3,
                      right: -3,
                      bottom: reserve - 3,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(Radii.lg + 3),
                            border: Border.all(color: c.primary, width: 2),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (n > 1) ...[
          const SizedBox(height: Space.xs),
          Row(
            children: [
              Expanded(
                child: ExcludeSemantics(
                  // The deck's own value says this to screen readers.
                  child: Text(
                    '${_index + 1} of $n',
                    style: t.bodySmall?.copyWith(color: c.textSecondary),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Previous card',
                onPressed: hasPrevious ? _previous : null,
                icon: const Icon(Symbols.keyboard_arrow_up_rounded),
              ),
              IconButton(
                tooltip: 'Next card',
                onPressed: hasNext ? _next : null,
                icon: const Icon(Symbols.keyboard_arrow_down_rounded),
              ),
            ],
          ),
        ],
      ],
    );
  }

  /// Card [i] at depth [d] from the front: 0 in front, 1 and 2 peeking
  /// below it, negative while leaving upward.
  Widget _card(Widget card, int i, double d, double reserve) {
    final visible = d > -1 && d < CardStack.behind + 1;
    final front = d.abs() < 0.5;
    final double dy;
    final double scale;
    final double opacity;
    if (!visible) {
      // Not painted (Visibility below); the same wrappers keep the card's
      // element, so it is not rebuilt when it comes back into view.
      dy = 0;
      scale = 1;
      opacity = 0;
    } else if (d >= 0) {
      // Behind: lower and narrower, fading out past the last peek.
      dy = d * CardStack.peek;
      scale = 1 - d * CardStack.shrink;
      opacity = (CardStack.behind + 1 - d).clamp(0.0, 1.0);
    } else {
      // Leaving: up and away.
      dy = d * CardStack.dragPerCard;
      scale = 1;
      opacity = (1 + d).clamp(0.0, 1.0);
    }
    card = Opacity(
      opacity: opacity,
      child: Transform(
        // Scaled about the bottom edge, so the peeks stay even.
        alignment: Alignment.bottomCenter,
        transform: Matrix4.translationValues(0, dy, 0)
          ..scaleByDouble(scale, scale, 1, 1),
        child: card,
      ),
    );
    return Padding(
      key: ValueKey(i),
      padding: EdgeInsets.only(bottom: reserve),
      child: Visibility(
        // Laid out always (the deck's height), painted only when seen.
        visible: visible,
        maintainSize: true,
        maintainAnimation: true,
        maintainState: true,
        child: IgnorePointer(
          ignoring: !front,
          child: ExcludeSemantics(
            excluding: !front,
            // The deck takes focus, never the cards (it moves; they swap).
            child: ExcludeFocus(child: card),
          ),
        ),
      ),
    );
  }
}
