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

  /// An action rather than a place (Add): drawn as a filled pill, never
  /// selected.
  final bool action;
}

/// The phone's navigation dock (redesign N1): a floating Liquid Glass
/// pill above the system gesture area. The active place sits in a soft
/// capsule, icon and label together, that slides to the new place in
/// [Motion.enter] (instant under reduced motion). The capsule's corners
/// are concentric with the dock's ([Radii.xl] less the inset).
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

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final duration = Motion.of(context, Motion.enter);
    return FloatingGlassBar(
      inset: inset,
      sheen: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: maxLabelScale,
        child: Padding(
          padding: const EdgeInsets.all(padding),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: Heights.navBar - 2 * padding,
            ),
            child: LayoutBuilder(
              builder: (context, box) {
                final slot = box.maxWidth / items.length;
                final selected = selectedIndex;
                return Stack(
                  children: [
                    if (selected != null)
                      AnimatedPositioned(
                        duration: duration,
                        curve: Motion.curve,
                        left: slot * selected,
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
                          Expanded(
                            child: _DockSlot(
                              item: item,
                              selected: i == selected,
                              duration: duration,
                              onTap: () => onSelected(i),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _DockSlot extends StatelessWidget {
  const _DockSlot({
    required this.item,
    required this.selected,
    required this.duration,
    required this.onTap,
  });

  final GlassDockItem item;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final fg = selected ? c.onPrimaryContainer : c.onGlassSecondary;
    final icon = item.action
        ? Container(
            width: 48,
            height: 28,
            decoration: BoxDecoration(
              color: c.primary,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(item.icon, color: c.onPrimary),
          )
        : TweenAnimationBuilder<double>(
            tween: Tween(end: selected ? 1 : 0),
            duration: duration,
            curve: Motion.curve,
            builder: (context, fill, _) =>
                Icon(item.icon, fill: fill, color: fg, size: IconSizes.lg),
          );
    return Tooltip(
      message: item.tooltip ?? item.label,
      excludeFromSemantics: true,
      child: Semantics(
        container: true,
        button: true,
        selected: item.action ? null : selected,
        label: item.tooltip ?? item.label,
        excludeSemantics: true,
        onTap: onTap,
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
                SizedBox(height: 28, child: Center(child: icon)),
                const SizedBox(height: 2),
                AnimatedDefaultTextStyle(
                  duration: duration,
                  curve: Motion.curve,
                  style: t.labelMedium!.copyWith(
                    color: selected ? c.onPrimaryContainer : c.onGlassSecondary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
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
