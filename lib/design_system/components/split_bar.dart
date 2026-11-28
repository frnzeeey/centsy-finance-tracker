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
                    final w = box.maxWidth - (both ? gap : 0);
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
