import 'dart:math' as math;

import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// A savings goal at a glance: a ring in the savings colour filled to the
/// share saved, with the percentage written inside (never colour alone).
/// Once the target is reached the ring is full and shows a check.
class GoalRing extends StatelessWidget {
  const GoalRing({
    required this.saved,
    required this.target,
    this.size = 96,
    super.key,
  });

  final Money saved;
  final Money target;
  final double size;

  /// saved ÷ target as a whole percentage, rounded down (exact integers);
  /// 0 when nothing (or less than nothing) is saved.
  static int percentOf(Money saved, Money target) =>
      saved.isPositive && target.isPositive
      ? BudgetCalculator.basisPoints(saved, target) ~/ 100
      : 0;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final percent = percentOf(saved, target);
    final reached = saved >= target;
    // Row-sized rings (40 px, in a list group) keep room for "100%".
    final stroke = size >= 96 ? 10.0 : (size >= 56 ? 8.0 : 4.0);
    final figure = size >= 96
        ? t.titleLarge
        : (size >= 56 ? t.titleMedium : t.labelSmall);
    return Semantics(
      label: reached
          ? 'Goal reached, $percent percent saved'
          : '$percent percent saved',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        // Drawing only: the figure comes from exact integers. Instant
        // under reduced motion.
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: reached ? 1 : percent.clamp(0, 100) / 100),
          duration: Motion.of(context, Motion.enter),
          curve: Motion.curve,
          builder: (context, fraction, child) => CustomPaint(
            painter: _GoalRingPainter(
              fraction: fraction,
              color: c.savings,
              track: c.surfaceMuted,
              stroke: stroke,
            ),
            child: child,
          ),
          // Inside the stroke, scaled down rather than spilling over when
          // the text is large (found at 200 % text in D7).
          child: Padding(
            padding: EdgeInsets.all(stroke + 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: reached
                  ? Icon(
                      Symbols.check_rounded,
                      size: size * 0.4,
                      color: c.savings,
                      weight: 600,
                    )
                  : Text(
                      '$percent%',
                      style: figure?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: c.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GoalRingPainter extends CustomPainter {
  _GoalRingPainter({
    required this.fraction,
    required this.color,
    required this.track,
    required this.stroke,
  });

  final double fraction;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = track);
    if (fraction > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        math.pi * 2 * fraction,
        false,
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_GoalRingPainter old) =>
      old.fraction != fraction ||
      old.color != color ||
      old.track != track ||
      old.stroke != stroke;
}
