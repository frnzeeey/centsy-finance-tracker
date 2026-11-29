import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'money_text.dart';

/// Per-mille share of [a] in [a] + [b], in exact integer arithmetic
/// (negative amounts count as zero). Null when both are zero.
int? splitPerMille(Money a, Money b) {
  final x = BigInt.from(a.minorUnits < 0 ? 0 : a.minorUnits);
  final y = BigInt.from(b.minorUnits < 0 ? 0 : b.minorUnits);
  final total = x + y;
  if (total == BigInt.zero) return null;
  return (x * BigInt.from(1000) ~/ total).toInt();
}

/// Centsy's signature visual (redesign v2, "the split"): money with two
/// sides as one bar split at a seam, the brass cent marking the seam, like
/// the logo's two halves. Used for money in versus spent, paid back versus
/// still owed, saved versus to go.
///
/// Each side keeps a sliver when it is not zero, so a small side never
/// disappears. The bar is one screen-reader node naming both sides with
/// their amounts; the shape itself is decorative. The seam slides in once
/// (instant under reduced motion).
class SplitBar extends StatelessWidget {
  const SplitBar({
    required this.first,
    required this.second,
    required this.firstLabel,
    required this.secondLabel,
    this.firstColor,
    this.secondColor,
    this.height = 10,
    super.key,
  });

  final Money first;
  final Money second;
  final String firstLabel;
  final String secondLabel;

  /// Defaults: [CentsyColors.success] and [CentsyColors.borderStrong].
  final Color? firstColor;
  final Color? secondColor;
  final double height;

  /// Smallest visible share of a side that is not zero (per mille).
  static const minShare = 30;

  /// The gap between the two sides.
  static const gap = 3.0;

  /// What screen readers hear.
  String get semanticsLabel =>
      '$firstLabel ${MoneyText(first).semanticsLabel}, '
      '$secondLabel ${MoneyText(second).semanticsLabel}';

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final raw = splitPerMille(first, second);
    final share = raw == null
        ? null
        : switch (raw) {
            0 => 0,
            1000 => 1000,
            _ => raw.clamp(minShare, 1000 - minShare),
          };
    final dot = height + 6;
    return Semantics(
      label: semanticsLabel,
      excludeSemantics: true,
      child: SizedBox(
        height: dot,
        child: share == null
            ? Center(child: _track(c.surfaceMuted, double.infinity))
            : TweenAnimationBuilder<double>(
                tween: Tween(end: share / 1000),
                duration: Motion.of(context, Motion.page),
                curve: Motion.curve,
                builder: (context, f, _) => LayoutBuilder(
                  builder: (context, box) {
                    final both = share > 0 && share < 1000;
                    // Never negative: at zero width the gap alone would be.
                    final w = (box.maxWidth - (both ? gap : 0)).clamp(
                      0.0,
                      double.infinity,
                    );
                    final a = w * f;
                    return Stack(
                      clipBehavior: Clip.none,
                      alignment: AlignmentDirectional.centerStart,
                      children: [
                        Row(
                          children: [
                            if (share > 0) _track(firstColor ?? c.success, a),
                            if (both) const SizedBox(width: gap),
                            if (share < 1000)
                              _track(secondColor ?? c.borderStrong, w - a),
                          ],
                        ),
                        if (both)
                          PositionedDirectional(
                            start: a + gap / 2 - dot / 2,
                            child: Container(
                              width: dot,
                              height: dot,
                              decoration: BoxDecoration(
                                color: c.accent,
                                shape: BoxShape.circle,
                                border: Border.all(color: c.surface, width: 3),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
      ),
    );
  }

  Widget _track(Color color, double width) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(height / 2),
    ),
  );
}

/// The split with its figures (redesign v2): [firstLabel] and its amount
/// at the start, [secondLabel] and its amount at the end, each marked
/// with its side's colour, and the [SplitBar] below them. On narrow
/// widths or large text the two figures stack as label/amount rows.
///
/// Each figure is one spoken unit ("Money in, plus 36,500.00 Philippine
/// Peso"); the bar repeats them, so it is left out of semantics here.
class SplitSummary extends StatelessWidget {
  const SplitSummary({
    required this.first,
    required this.second,
    required this.firstLabel,
    required this.secondLabel,
    this.firstRole = MoneyRole.balance,
    this.secondRole = MoneyRole.balance,
    this.firstColor,
    this.secondColor,
    this.minFigureWidth = 140,
    super.key,
  });

  final Money first;
  final Money second;
  final String firstLabel;
  final String secondLabel;
  final MoneyRole firstRole;
  final MoneyRole secondRole;

  /// As in [SplitBar].
  final Color? firstColor;
  final Color? secondColor;

  /// Narrower halves than this (scaled with the text) stack the figures.
  final double minFigureWidth;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final colors = (firstColor ?? c.success, secondColor ?? c.borderStrong);
    final label = t.bodyMedium?.copyWith(color: c.textSecondary);
    Widget dot(Color color) => Container(
      width: 8,
      height: 8,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
    Widget money(Money m, MoneyRole role, {required bool end}) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: end
          ? AlignmentDirectional.centerEnd
          : AlignmentDirectional.centerStart,
      child: MoneyText(m, role: role, size: MoneySize.title),
    );
    final sides = [
      (firstLabel, first, firstRole, colors.$1),
      (secondLabel, second, secondRole, colors.$2),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final sideBySide =
                box.maxWidth / 2 >= minFigureWidth * textGrowth(context);
            if (sideBySide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, (name, m, role, color)) in sides.indexed)
                    Expanded(
                      child: MergeSemantics(
                        child: Column(
                          crossAxisAlignment: i == 0
                              ? CrossAxisAlignment.start
                              : CrossAxisAlignment.end,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: Space.sm,
                              children: [
                                dot(color),
                                Flexible(child: Text(name, style: label)),
                              ],
                            ),
                            money(m, role, end: i == 1),
                          ],
                        ),
                      ),
                    ),
                ],
              );
            }
            // Stacked: each label above its amount, so a long amount never
            // squeezes its label (it wrapped a letter a line at 200 %).
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.sm,
              children: [
                for (final (name, m, role, color) in sides)
                  MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          spacing: Space.sm,
                          children: [
                            dot(color),
                            Expanded(child: Text(name, style: label)),
                          ],
                        ),
                        money(m, role, end: false),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: Space.md),
        ExcludeSemantics(
          child: SplitBar(
            first: first,
            second: second,
            firstLabel: firstLabel,
            secondLabel: secondLabel,
            firstColor: colors.$1,
            secondColor: colors.$2,
          ),
        ),
      ],
    );
  }
}
