import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// One choice of a [CentsySegmented].
@immutable
class CentsySegment<T> {
  const CentsySegment({
    required this.value,
    this.label,
    this.icon,
    this.tooltip,
  }) : assert(label != null || icon != null);

  final T value;
  final Widget? label;
  final Widget? icon;
  final String? tooltip;
}

/// Centsy's single segmented control (redesign v2): a pill track with a
/// thumb that slides to the chosen segment. It replaces Material's
/// `SegmentedButton` and the old filter pills, so every "pick one of a
/// few" reads the same way.
///
/// The API mirrors `SegmentedButton` for single choice ([selected] holds
/// one value; [onSelectionChanged] gets a one-value set), so screens
/// switch by renaming. Segments are equally wide, sized to the widest
/// label; a stretched parent widens them. The chosen segment is bolder and
/// on a raised thumb, never marked by colour alone. Screen readers hear
/// each segment as a selected or unselected button in one group.
class CentsySegmented<T> extends StatelessWidget {
  const CentsySegmented({
    required this.segments,
    required this.selected,
    required this.onSelectionChanged,
    this.dense = false,
    super.key,
  }) : assert(selected.length == 1);

  final List<CentsySegment<T>> segments;

  /// Less space beside each label, for four or more segments on a phone
  /// (Activity's filters). Targets stay 48 px tall.
  final bool dense;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onSelectionChanged;

  /// The track's inset around the thumb.
  static const inset = 4.0;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final index = segments.indexWhere((s) => s.value == selected.single);
    final n = segments.length;
    final dark = c.brightness == Brightness.dark;
    final thumb = dark ? c.primaryContainer : c.surface;
    return IntrinsicWidth(
      child: Container(
        constraints: const BoxConstraints(minHeight: TouchTarget.min),
        // Only sideways: the segments take the full height, so each is a
        // 48 px target; the thumb alone is inset from the top and bottom.
        padding: const EdgeInsets.symmetric(horizontal: inset),
        decoration: BoxDecoration(
          color: c.surfaceMuted,
          borderRadius: BorderRadius.circular(TouchTarget.min / 2),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              if (index >= 0)
                Positioned.fill(
                  top: inset,
                  bottom: inset,
                  child: AnimatedAlign(
                    duration: Motion.of(context, Motion.state),
                    curve: Motion.curve,
                    alignment: Alignment(
                      n == 1 ? 0 : -1 + 2 * index / (n - 1),
                      0,
                    ),
                    child: FractionallySizedBox(
                      widthFactor: 1 / n,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: thumb,
                          borderRadius: BorderRadius.circular(
                            TouchTarget.min / 2 - inset,
                          ),
                          boxShadow: Shadows.object(c),
                        ),
                      ),
                    ),
                  ),
                ),
              Row(
                children: [
                  for (final (i, s) in segments.indexed)
                    Expanded(
                      child: _Segment(
                        segment: s,
                        selected: i == index,
                        dense: dense,
                        enabled: onSelectionChanged != null,
                        style: t.labelLarge!.copyWith(
                          color: i == index
                              ? (dark ? c.onPrimaryContainer : c.textPrimary)
                              : c.textSecondary,
                          fontWeight: i == index
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                        onTap: () {
                          if (i != index) onSelectionChanged?.call({s.value});
                        },
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Segment<T> extends StatelessWidget {
  const _Segment({
    required this.segment,
    required this.selected,
    required this.dense,
    required this.enabled,
    required this.style,
    required this.onTap,
  });

  final CentsySegment<T> segment;
  final bool selected;
  final bool dense;
  final bool enabled;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? Space.sm : Space.md,
        vertical: Space.sm,
      ),
      child: IconTheme.merge(
        data: IconThemeData(
          size: IconSizes.md,
          color: style.color,
          fill: selected ? 1 : 0,
        ),
        child: DefaultTextStyle(
          style: style,
          textAlign: TextAlign.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (segment.icon != null) segment.icon!,
              if (segment.icon != null && segment.label != null)
                const SizedBox(width: Space.xs + 2),
              // One line, smaller when the segment is too narrow, never
              // broken inside a word ("Expe / nse" at 200 % text, M7.5).
              if (segment.label != null)
                Flexible(
                  child: FittedBox(fit: BoxFit.scaleDown, child: segment.label),
                ),
            ],
          ),
        ),
      ),
    );
    final button = Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      enabled: enabled,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(
          TouchTarget.min / 2 - CentsySegmented.inset,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: TouchTarget.min),
          child: Center(child: content),
        ),
      ),
    );
    return segment.tooltip == null
        ? button
        : Tooltip(message: segment.tooltip, child: button);
  }
}
