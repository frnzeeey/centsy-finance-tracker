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
/// - The active place sits in a soft capsule, icon and label together,
///   that slides to the new place in [Motion.enter] (instant under reduced
///   motion). The capsule's corners are concentric with the dock's
///   ([Radii.xl] less the inset).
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

  /// Space between the dock's edge and the capsule.
  static const padding = Space.xs + 2;

  /// The capsule's corner radius: concentric with the dock.
  static const capsuleRadius = Radii.xl - padding;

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
      padding: const EdgeInsets.all(padding),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: Heights.navBar - 2 * padding,
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final gap = raised == null ? 0.0 : centreWidth;
            final places = raised == null ? items.length : items.length - 1;
            final slot = (box.maxWidth - gap) / places;
            double left(int i) =>
                raised == null || i < raised ? slot * i : slot * (i - 1) + gap;
            final selected = selectedIndex;
            return Stack(
              children: [
                if (selected != null && selected != raised)
                  AnimatedPositioned(
                    duration: duration,
                    curve: Motion.curve,
                    left: left(selected),
                    width: slot,
                    top: 0,
                    bottom: 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: c.primaryContainer,
                        borderRadius: BorderRadius.circular(capsuleRadius),
                      ),
                    ),
                  ),
                Row(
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
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.xs - 1),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  height: 28,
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
                const SizedBox(height: 2),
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
      ),
    );
  }
}

TextStyle _labelStyle(TextTheme t, CentsyColors c, {required bool selected}) =>
    t.labelMedium!.copyWith(
      color: selected ? c.onPrimaryContainer : c.onGlassSecondary,
      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Space.xs - 1),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              // Where the other slots draw their icon (the notch is above).
              const SizedBox(height: 30),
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
