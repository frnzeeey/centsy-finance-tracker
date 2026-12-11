import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'money_text.dart';
import 'trailing_row.dart';

/// Spending split as one stacked bar plus a legend with amounts and
/// percentages, so the numbers are readable without the colours
/// (DESIGN_SYSTEM §8: charts have a text alternative).
class CategoryBreakdownBar extends StatelessWidget {
  const CategoryBreakdownBar({required this.slices, super.key})
    : assert(slices.length <= 8, 'chart palette has 8 colours');

  /// (label, positive amount), largest first.
  final List<(String, Money)> slices;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final theme = Theme.of(context);
    final positive = [
      for (final s in slices)
        if (s.$2.isPositive) s,
    ];
    if (positive.isEmpty) return const SizedBox.shrink();
    final total = Money.sum(
      positive.map((s) => s.$2),
      positive.first.$2.currency,
    );
    // Integer percentages that always sum to 100 (largest remainder).
    final percents = Money(100, Currencies.jpy)
        .allocate([for (final s in positive) s.$2.minorUnits])
        .map((m) => m.minorUnits)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: Radii.smAll,
            child: SizedBox(
              height: 12,
              child: Row(
                children: [
                  for (final (i, s) in positive.indexed)
                    Expanded(
                      // Flex from exact minor units, scaled to fit an int.
                      flex: (s.$2.minorUnits * 1000 ~/ total.minorUnits).clamp(
                        1,
                        1000,
                      ),
                      child: Container(
                        margin: EdgeInsets.only(
                          right: i == positive.length - 1 ? 0 : 2,
                        ),
                        color: c.chart[i],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: Space.md),
        for (final (i, s) in positive.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            // Each legend row is read as one: "Food, 36%, 6,850.00 …".
            child: MergeSemantics(
              // The share and amount go under the name when they do not
              // fit beside it ("Transport / ation" at 200 % text, M7.5).
              child: TrailingRow(
                leading: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: c.chart[i],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: Space.sm),
                    Flexible(
                      child: Text(s.$1, style: theme.textTheme.bodyMedium),
                    ),
                  ],
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${percents[i]}%', style: theme.textTheme.bodySmall),
                    const SizedBox(width: Space.md),
                    MoneyText(s.$2, size: MoneySize.small),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
