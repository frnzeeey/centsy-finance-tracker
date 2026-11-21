import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'category_icon.dart';

/// A selectable category in a picker grid: tinted icon above a short
/// name. Selection shows as a filled container *and* an outline.
class CategoryTile extends StatelessWidget {
  const CategoryTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.tint,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color? tint;
  final VoidCallback onTap;

  /// Grid columns for [width]: tiles of about 84 px, 3 to 6 per row.
  static int columnsFor(double width) => (width / 84).floor().clamp(3, 6);

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? c.primaryContainer : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: Radii.mdAll,
          side: selected
              ? BorderSide(color: c.primary, width: 1.5)
              : BorderSide.none,
        ),
        child: InkWell(
          customBorder: RoundedRectangleBorder(borderRadius: Radii.mdAll),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: TouchTarget.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.xs,
                vertical: Space.sm,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CategoryIcon(icon, tint: tint, size: 44),
                  const SizedBox(height: Space.xs),
                  _TileLabel(label),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A tile name that never breaks inside a word: when its longest word is
/// wider than the tile ("Transportation"), the font shrinks just enough
/// (not below 10 px); names with spaces wrap at the spaces.
class _TileLabel extends StatelessWidget {
  const _TileLabel(this.label);
  final String label;

  static const _minFontSize = 10.0;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.labelMedium!;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        var widest = 0.0;
        for (final word in label.split(' ')) {
          final painter = TextPainter(
            text: TextSpan(text: word, style: base),
            textDirection: direction,
            textScaler: scaler,
          )..layout();
          widest = math.max(widest, painter.width);
          painter.dispose();
        }
        // 1 px spare so subpixel rounding cannot wrap the word anyway.
        final room = box.maxWidth - 1;
        var style = base;
        if (widest > room) {
          final size = base.fontSize!;
          style = base.copyWith(
            fontSize: math.max(_minFontSize, size * room / widest),
          );
        }
        return Text(
          label,
          style: style,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}

/// Lays [CategoryTile]s out in equal columns ([CategoryTile.columnsFor]).
class CategoryGrid extends StatelessWidget {
  const CategoryGrid({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final cols = CategoryTile.columnsFor(box.maxWidth);
      final width = (box.maxWidth - Space.sm * (cols - 1)) / cols;
      return Wrap(
        spacing: Space.sm,
        runSpacing: Space.sm,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}
