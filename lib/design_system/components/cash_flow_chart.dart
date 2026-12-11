import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'money_text.dart';

/// One month of [CashFlowChart].
@immutable
class CashFlowMonth {
  const CashFlowMonth({
    required this.label,
    required this.spokenLabel,
    required this.income,
    required this.expenses,
    this.selected = false,
  });

  /// Under the bars ("Oct").
  final String label;

  /// For screen readers ("October 2026").
  final String spokenLabel;
  final Money income;

  /// Net of refunds; drawn as nothing when negative.
  final Money expenses;
  final bool selected;
}

/// Money in and money spent per month as paired bars, with a legend. Each
/// month is read as one unit ("October 2026: money in plus 36,500.00
/// Philippine Peso, spent 18,240.00 Philippine Peso") so the figures are
/// available without the chart (DESIGN_SYSTEM §8). Tapping a month calls
/// [onSelect] with its index.
class CashFlowChart extends StatelessWidget {
  const CashFlowChart({
    required this.months,
    this.onSelect,
    this.barsHeight = 120,
    super.key,
  });

  final List<CashFlowMonth> months;
  final ValueChanged<int>? onSelect;
  final double barsHeight;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    // Bar heights are a picture of the amounts, not money arithmetic: a
    // double ratio is fine here. Every figure is also given exactly.
    var top = 0;
    for (final m in months) {
      if (m.income.minorUnits > top) top = m.income.minorUnits;
      if (m.expenses.minorUnits > top) top = m.expenses.minorUnits;
    }
    double heightOf(Money m) {
      if (top == 0 || !m.isPositive) return 0;
      final h = barsHeight * m.minorUnits / top;
      return h < 2 ? 2 : h; // a small amount is still visible
    }

    Widget bar(Money m, Color color) => Container(
      width: 12,
      height: heightOf(m),
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
      ),
    );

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

    // The split's colours (redesign v2): money in is the one emphasis
    // colour, spent the muted neutral, as in the bar under every summary.
    final spentColor = c.borderStrong;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (i, m) in months.indexed)
              Expanded(
                child: Semantics(
                  button: onSelect != null,
                  selected: m.selected,
                  label:
                      '${m.spokenLabel}: money in '
                      '${MoneyText(m.income, role: MoneyRole.income).semanticsLabel}, '
                      'spent ${MoneyText(m.expenses).semanticsLabel}',
                  excludeSemantics: true,
                  // The tap goes here too: excludeSemantics drops the
                  // InkWell's, and a screen reader heard a button that
                  // did nothing (M7.5).
                  onTap: onSelect == null ? null : () => onSelect!(i),
                  child: InkWell(
                    borderRadius: Radii.smAll,
                    onTap: onSelect == null ? null : () => onSelect!(i),
                    child: Container(
                      padding: const EdgeInsets.only(
                        top: Space.sm,
                        bottom: Space.xs,
                      ),
                      decoration: BoxDecoration(
                        color: m.selected ? c.surfaceMuted : null,
                        borderRadius: Radii.smAll,
                      ),
                      child: Column(
                        children: [
                          SizedBox(
                            height: barsHeight,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                bar(m.income, c.success),
                                const SizedBox(width: 3),
                                bar(m.expenses, spentColor),
                              ],
                            ),
                          ),
                          const SizedBox(height: Space.xs),
                          Text(
                            m.label,
                            style: m.selected
                                ? t.labelMedium?.copyWith(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  )
                                : t.labelMedium?.copyWith(
                                    color: c.textSecondary,
                                  ),
                            maxLines: 1,
                            overflow: TextOverflow.fade,
                            softWrap: false,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: Space.md),
        ExcludeSemantics(
          child: Wrap(
            spacing: Space.lg,
            runSpacing: Space.xs,
            children: [
              legend(c.success, 'Money in'),
              legend(spentColor, 'Spent'),
            ],
          ),
        ),
      ],
    );
  }
}
