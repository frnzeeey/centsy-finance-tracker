import 'dart:math' as math;

import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'money_text.dart';

/// One piece of [ComparisonChart]: an amount and the same dates a year
/// earlier.
@immutable
class ComparisonChartBar {
  const ComparisonChartBar({
    required this.label,
    required this.spokenLabel,
    required this.current,
    required this.lastYear,
  });

  /// Under the bars ("Oct", "23").
  final String label;

  /// For screen readers ("October 2026").
  final String spokenLabel;

  /// Drawn as nothing when not positive (refunds above spending).
  final Money current;
  final Money lastYear;
}

/// One measure per piece of a period, with the same dates last year as a
/// neutral bar beside it, and a legend (M4.5b). Each piece is read as one
/// unit ("October 2026: 18,240.00 Philippine Peso, last year 16,400.00
/// Philippine Peso") so the figures are available without the chart
/// (DESIGN_SYSTEM §8). Labels thin out when there are more pieces than
/// fit (a month by day); every piece keeps its spoken label. Tapping a
/// piece calls [onSelect] with its index.
class ComparisonChart extends StatelessWidget {
  const ComparisonChart({
    required this.bars,
    required this.color,
    required this.currentLabel,
    this.lastYearLabel = 'Last year',
    this.onSelect,
    this.barsHeight = 120,
    super.key,
  });

  final List<ComparisonChartBar> bars;

  /// This period's bars (last year's are neutral).
  final Color color;

  /// The legend's names for the two bars.
  final String currentLabel;
  final String lastYearLabel;
  final ValueChanged<int>? onSelect;
  final double barsHeight;

  /// Room each visible label needs under the bars.
  static const _labelWidth = 32.0;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    // Bar heights picture the amounts; a double ratio is fine here, and
    // every figure is also given exactly in the spoken label.
    var top = 0;
    for (final b in bars) {
      top = math.max(
        top,
        math.max(b.current.minorUnits, b.lastYear.minorUnits),
      );
    }
    double heightOf(Money m) {
      if (top == 0 || !m.isPositive) return 0;
      final h = barsHeight * m.minorUnits / top;
      return h < 2 ? 2 : h;
    }

    // Muted, so this period's colour is the only emphasis (redesign v2);
    // still 3:1 against the surface.
    final lastYearColor = c.borderStrong;

    Widget legend(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: Space.xs),
        Text(label, style: t.bodySmall),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final n = bars.isEmpty ? 1 : bars.length;
            final slot = box.maxWidth / n;
            final barWidth = ((slot - 4) / 2.4).clamp(1.5, 12.0);
            final gap = barWidth < 4 ? 1.0 : 3.0;
            final fit = math.max(1, (box.maxWidth / _labelWidth).floor());
            final every = (n / fit).ceil();

            Widget bar(Money m, Color color) => Container(
              width: barWidth,
              height: heightOf(m),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(barWidth < 4 ? 1 : 3),
                ),
              ),
            );

            return Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, b) in bars.indexed)
                  Expanded(
                    child: Semantics(
                      button: onSelect != null,
                      label:
                          '${b.spokenLabel}: '
                          '${MoneyText(b.current).semanticsLabel}, '
                          '${lastYearLabel.toLowerCase()} '
                          '${MoneyText(b.lastYear).semanticsLabel}',
                      excludeSemantics: true,
                      child: InkWell(
                        borderRadius: Radii.smAll,
                        onTap: onSelect == null ? null : () => onSelect!(i),
                        child: Padding(
                          padding: const EdgeInsets.only(
                            top: Space.sm,
                            bottom: Space.xs,
                          ),
                          child: Column(
                            children: [
                              SizedBox(
                                height: barsHeight,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    bar(b.lastYear, lastYearColor),
                                    SizedBox(width: gap),
                                    bar(b.current, color),
                                  ],
                                ),
                              ),
                              const SizedBox(height: Space.xs),
                              Text(
                                i % every == 0 ? b.label : '',
                                style: t.labelMedium?.copyWith(
                                  color: c.textSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.visible,
                                softWrap: false,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: Space.md),
        ExcludeSemantics(
          child: Wrap(
            spacing: Space.lg,
            runSpacing: Space.xs,
            children: [
              legend(lastYearColor, lastYearLabel),
              legend(color, currentLabel),
            ],
          ),
        ),
      ],
    );
  }
}
