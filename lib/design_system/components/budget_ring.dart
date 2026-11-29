import 'dart:math' as math;

import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'budget_progress_bar.dart';

/// The whole month's budget at a glance: a ring filled to the share spent,
/// coloured by the same bands as the category bars (80 % and 100 %), with
/// the percentage written inside (never colour alone).
class BudgetRing extends StatelessWidget {
  const BudgetRing({
    required this.spent,
    required this.limit,
    this.size = 128,
    super.key,
  });

  final Money spent;
  final Money limit;
  final double size;

  static const stroke = 12.0;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final percent = budgetPercent(spent, limit);
    final status = limit.isPositive
        ? BudgetCalculator.statusOf(spent, limit)
        : BudgetStatus.onTrack;
    final color = budgetStatusColor(c, status);
    return Semantics(
      label: percent == null
          ? 'No budget limit'
          : 'Spent $percent percent of budget'
                '${status == BudgetStatus.over ? ', over budget' : ''}',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        // The ring sweeps to a new value (e.g. another month); instant
        // under reduced motion. Drawing only: the figure comes from exact
        // integers.
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: (percent ?? 0).clamp(0, 100) / 100),
          duration: Motion.of(context, Motion.enter),
          curve: Motion.curve,
          builder: (context, fraction, child) => CustomPaint(
            painter: _RingPainter(
              fraction: fraction,
              color: color,
              track: c.surfaceMuted,
            ),
            child: child,
          ),
          // Inside the stroke, scaled down rather than overflowing when the
          // text is large (found at 200 % text in D7).
          child: Padding(
            padding: const EdgeInsets.all(stroke + 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    percent == null ? '–' : '$percent%',
                    style: t.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: status == BudgetStatus.onTrack
                          ? c.textPrimary
                          : color,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text('used', style: t.bodySmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.fraction,
    required this.color,
    required this.track,
  });

  final double fraction;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(BudgetRing.stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = BudgetRing.stroke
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
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.color != color || old.track != track;
}
