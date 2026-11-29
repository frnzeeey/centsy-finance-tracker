import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'glass.dart';

/// One place in a [GlassDock].
class GlassDockItem {
  const GlassDockItem({
    required this.icon,
    required this.label,
    this.tooltip,
    this.action = false,
  });

  final IconData icon;

  /// Shown under the icon and read by screen readers.
  final String label;

  /// Read and shown on long press instead of [label] when set (e.g.
  /// "More, Budgets open").
  final String? tooltip;

  /// An action rather than a place (Add): never selected. In the middle
  /// of an odd number of items it is the raised round button.
  final bool action;
}

/// The phone's navigation dock (redesign N1, raised Add in F1): a floating
/// Liquid Glass pill above the system gesture area.
///
/// - The active place shows a small round pill behind its icon (and a
///   heavier label), which slides to the new place in [Motion.enter]
///   (instant under reduced motion). It stays light, so the raised Add
///   keeps the eye and neither side of the dock looks heavier (refined
///   in F3; N1's capsule filled the whole slot).
/// - An action in the middle (Add) is a round button raised on the dock's
///   top edge, sitting in a notch cut into the glass
///   ([NotchedPillBorder]). Its label is written under it, in line with
///   the others; the button and the label are one target, and the button
///   is the one stop for screen readers and Tab.
///
/// The glass, the blur budget and Reduce transparency are
/// [FloatingGlassBar]'s and [GlassSurface]'s; labels follow the text size
/// up to 130 %, then the tooltip carries the name, so the dock keeps one
/// line of labels at any size.
class GlassDock extends StatelessWidget {
  const GlassDock({
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.inset = true,
    super.key,
  });

  /// False draws the dock without the screen-edge margins (previews).
  final bool inset;

  final List<GlassDockItem> items;

  /// The selected place; null when none is (an action slot is never
  /// selected).
  final int? selectedIndex;
  final ValueChanged<int> onSelected;

  /// Space above and below the places (the glass breathes around them).
  static const padding = Space.sm;

  /// Space between the dock's ends and its places.
  static const sidePadding = Space.xs + 2;

  /// The glass's height at the default text size.
  static const height = 2 * padding + _placeHeight;

  /// A place: the icon's box, a small gap, one 16 px line of label; also
  /// the 48 px touch target.
  static const _placeHeight = indicatorHeight + _labelGap + 16;
  static const _labelGap = Space.xs;

  /// The active place's pill behind its icon, at most this wide (narrower
  /// slots get a narrower pill) and fully rounded.
  static const indicatorWidth = 56.0;
  static const indicatorHeight = 32.0;

  /// The press ripple's corners: concentric with the dock.
  static const capsuleRadius = Radii.xl - sidePadding;

  /// Largest text scale for the labels (the tooltip names the place above
  /// it).
  static const maxLabelScale = 1.3;

  /// The raised button's diameter.
  static const actionSize = 56.0;

  /// The gap between the raised button and the notch around it.
  static const notchGap = Space.xs + 2;

  /// The notch's radius.
  static const notchRadius = actionSize / 2 + notchGap;

  /// How far the raised button rises above the glass: its centre sits on
  /// the dock's top edge.
  static const actionRise = actionSize / 2;

  /// Width kept free in the row under the notch (its shoulders included).
  static const centreWidth = 2 * notchRadius + 2 * Space.sm;

  /// The raised button's fill, top to bottom: [CentsyColors.primary]
  /// deepening away from its ink, so [CentsyColors.onPrimary] only gains
  /// contrast down the button (contrast_test.dart).
  static List<Color> actionGradient(CentsyColors c) {
    final away = c.onPrimary.computeLuminance() > 0.5
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);
    return [c.primary, Color.lerp(c.primary, away, 0.16)!];
  }

  /// Index of the raised action, if the middle item is one.
  int? get _raised {
    final mid = items.length ~/ 2;
    return items.length.isOdd && items[mid].action ? mid : null;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final duration = Motion.of(context, Motion.enter);
    final raised = _raised;
    assert(
      items.indexed.every((e) => !e.$2.action || e.$1 == raised),
      'An action must be the middle item of an odd number of items.',
    );

    final row = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: sidePadding,
        vertical: padding,
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final gap = raised == null ? 0.0 : centreWidth;
          final places = raised == null ? items.length : items.length - 1;
          final slot = (box.maxWidth - gap) / places;
          double left(int i) =>
              raised == null || i < raised ? slot * i : slot * (i - 1) + gap;
          final pill = slot - Space.xs < indicatorWidth
              ? slot - Space.xs
              : indicatorWidth;
          final selected = selectedIndex;
          return Stack(
            children: [
              if (selected != null && selected != raised)
                AnimatedPositioned(
                  duration: duration,
                  curve: Motion.curve,
                  left: left(selected) + (slot - pill) / 2,
                  width: pill,
                  top: 0,
                  height: indicatorHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.primaryContainer,
                      borderRadius: BorderRadius.circular(indicatorHeight / 2),
                    ),
                  ),
                ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, item) in items.indexed)
                    if (i == raised)
                      SizedBox(
                        width: gap,
                        child: _CentreLabel(
                          item: item,
                          onTap: () => onSelected(i),
                        ),
                      )
                    else
                      Expanded(
                        child: FocusTraversalOrder(
                          order: NumericFocusOrder(i.toDouble()),
                          child: _DockSlot(
                            item: item,
                            order: i,
                            selected: i == selected,
                            duration: duration,
                            onTap: () => onSelected(i),
                          ),
                        ),
                      ),
                ],
              ),
            ],
          );
        },
      ),
    );

    return FocusTraversalGroup(
      // The raised button sits higher than the row: keep reading order
      // left to right for Tab and screen readers.
      policy: OrderedTraversalPolicy(),
      child: Semantics(
        explicitChildNodes: true,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: maxLabelScale,
          child: FloatingGlassBar(
            inset: inset,
            sheen: true,
            shape: raised == null
                ? null
                : NotchedPillBorder(
                    borderRadius: Radii.xlAll,
                    notchRadius: notchRadius,
                  ),
            rise: raised == null ? 0 : actionRise,
            raised: raised == null
                ? null
                : FocusTraversalOrder(
                    order: NumericFocusOrder(raised.toDouble()),
                    child: _RaisedAction(
                      item: items[raised],
                      order: raised,
                      onTap: () => onSelected(raised),
                    ),
                  ),
            child: row,
          ),
        ),
      ),
    );
  }
}

/// One place's column: the icon's box (where the pill sits), a small gap,
/// the label; at least the 48 px target tall, top-aligned so every label
/// shares one line and the pill lines up with every icon.
class _Place extends StatelessWidget {
  const _Place({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: GlassDock._placeHeight),
    child: Column(mainAxisSize: MainAxisSize.min, children: children),
  );
}

class _DockSlot extends StatelessWidget {
  const _DockSlot({
    required this.item,
    required this.order,
    required this.selected,
    required this.duration,
    required this.onTap,
  });

  final GlassDockItem item;
  final int order;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    // The icon sits on the pill when selected; the label stays on glass.
    final fg = selected ? c.onPrimaryContainer : c.onGlassSecondary;
    // The sort key sits outermost, so it orders this slot among the
    // dock's others (and the raised button); the tooltip is inside.
    return Semantics(
      container: true,
      button: true,
      selected: item.action ? null : selected,
      label: item.tooltip ?? item.label,
      sortKey: OrdinalSortKey(order.toDouble()),
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: item.tooltip ?? item.label,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: onTap,
          customBorder: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(GlassDock.capsuleRadius),
          ),
          child: _Place(
            children: [
              SizedBox(
                height: GlassDock.indicatorHeight,
                child: Center(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: selected ? 1 : 0),
                    duration: duration,
                    curve: Motion.curve,
                    builder: (context, fill, _) => Icon(
                      item.icon,
                      fill: fill,
                      color: fg,
                      size: IconSizes.lg,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: GlassDock._labelGap),
              AnimatedDefaultTextStyle(
                duration: duration,
                curve: Motion.curve,
                style: _labelStyle(t, c, selected: selected),
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Labels: 12/16 like the rest of the app's small labels; the active one
/// a step heavier in the glass's main ink, the others secondary.
TextStyle _labelStyle(TextTheme t, CentsyColors c, {required bool selected}) =>
    t.labelSmall!.copyWith(
      color: selected ? c.onGlass : c.onGlassSecondary,
      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
    );

/// The action's label under the notch, in line with the other labels.
/// Part of the raised button's target; screen readers and Tab use the
/// button.
class _CentreLabel extends StatelessWidget {
  const _CentreLabel({required this.item, required this.onTap});

  final GlassDockItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return ExcludeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: _Place(
          children: [
            // Where the other slots draw their icon (the notch is above).
            const SizedBox(
              height: GlassDock.indicatorHeight + GlassDock._labelGap,
            ),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: _labelStyle(t, c, selected: false),
            ),
          ],
        ),
      ),
    );
  }
}

/// The round Add button raised on the dock (F1): the brand fill with a
/// slight deepening, one soft shadow, pressing in a little (none under
/// reduced motion).
class _RaisedAction extends StatefulWidget {
  const _RaisedAction({
    required this.item,
    required this.order,
    required this.onTap,
  });

  final GlassDockItem item;
  final int order;
  final VoidCallback onTap;

  @override
  State<_RaisedAction> createState() => _RaisedActionState();
}

class _RaisedActionState extends State<_RaisedAction> {
  var _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final still = MediaQuery.disableAnimationsOf(context);
    final duration = Motion.of(context, Motion.state);
    final pressed = _pressed && !still;
    final label = widget.item.tooltip ?? widget.item.label;
    return Semantics(
      container: true,
      button: true,
      label: label,
      sortKey: OrdinalSortKey(widget.order.toDouble()),
      excludeSemantics: true,
      onTap: widget.onTap,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: AnimatedScale(
          scale: pressed ? 0.94 : 1,
          duration: duration,
          curve: Motion.curve,
          child: AnimatedContainer(
            duration: duration,
            curve: Motion.curve,
            width: GlassDock.actionSize,
            height: GlassDock.actionSize,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: GlassDock.actionGradient(c),
              ),
              // Pressed, it sits closer to the dock: a tighter shadow.
              boxShadow: pressed
                  ? [
                      BoxShadow(
                        color: c.glassShadow,
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : Shadows.floating(c),
            ),
            child: Material(
              type: MaterialType.transparency,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: widget.onTap,
                onHighlightChanged: (v) => setState(() => _pressed = v),
                customBorder: const CircleBorder(),
                child: Icon(
                  widget.item.icon,
                  color: c.onPrimary,
                  size: IconSizes.lg + 4,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
