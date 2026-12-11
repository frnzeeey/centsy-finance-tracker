import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'category_icon.dart';
import 'whole_words_text.dart';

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
  ///
  /// With [widestWord] (the longest single word among the labels shown,
  /// [widestWordOf]), fewer columns, down to 3, until that word fits at
  /// full size: a grid drops a column rather than shrinking one label
  /// below its neighbours (redesign v2 audit B7).
  static int columnsFor(double width, {double widestWord = 0}) {
    var cols = (width / 84).floor().clamp(3, 6);
    while (cols > 3 && labelRoom(width, cols) < widestWord) {
      cols--;
    }
    return cols;
  }

  /// The width a label gets in a grid [width] wide with [cols] columns
  /// (the tile less its padding, and 1 px spare for subpixel rounding).
  static double labelRoom(double width, int cols) =>
      (width - Space.sm * (cols - 1)) / cols - 2 * Space.xs - 1;

  /// The widest single word of [labels] in the tile label style at the
  /// current text size. Names wrap at spaces, so a word is the unit that
  /// must fit.
  static double widestWordOf(BuildContext context, Iterable<String> labels) {
    final style = Theme.of(context).textTheme.labelMedium!;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    var widest = 0.0;
    for (final label in labels) {
      for (final word in label.split(' ')) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: style),
          textDirection: direction,
          textScaler: scaler,
        )..layout();
        widest = math.max(widest, painter.width);
        painter.dispose();
      }
    }
    return widest;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      // The tap goes here too: excludeSemantics drops the InkWell's, and
      // without it TalkBack announces a button that does nothing (M7.5).
      onTap: onTap,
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
/// wider than the tile, the font shrinks just enough (never drawn below
/// 10 px: breaking a word mid-way would read worse);
/// names with spaces wrap at the spaces. In a [CategoryGrid] this is the
/// last resort: the grid first drops columns (down to 3) so the word fits
/// at full size.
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
        var factor = 1.0;
        if (widest > room) {
          // The drawn size shrinks, not the font size: Android scales
          // text non-linearly, so a smaller font size is enlarged more
          // and the word still broke ("Shoppin / g" on a 360 dp phone at
          // 200 %, M7.5). The floor is on the drawn size too.
          final drawn = scaler.scale(base.fontSize!);
          factor = math.min(1, math.max(_minFontSize / drawn, room / widest));
        }
        return Text(
          label,
          style: base,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textScaler: factor < 1 ? ShrunkTextScaler(scaler, factor) : null,
        );
      },
    );
  }
}

/// Lays [CategoryTile]s out in equal columns ([CategoryTile.columnsFor]),
/// as many as the widest word among their labels allows at full size.
class CategoryGrid extends StatelessWidget {
  const CategoryGrid({required this.children, this.columns, super.key});

  final List<Widget> children;

  /// A column count already chosen by the caller (Add's quick picks,
  /// which choose their picks and columns together); measured otherwise.
  final int? columns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final cols =
          columns ??
          CategoryTile.columnsFor(
            box.maxWidth,
            widestWord: CategoryTile.widestWordOf(context, [
              for (final c in children)
                if (c is CategoryTile) c.label,
            ]),
          );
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
