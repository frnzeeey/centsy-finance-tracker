import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'money_text.dart';
import 'trailing_row.dart';
import 'whole_words_text.dart';

// Budget health bands use the engine's [BudgetStatus] and its rule
// ([BudgetCalculator.statusOf]: near from 80 %, over above the limit).
// Colour is never the only signal: the percentage is always shown.

/// Spent / limit as an integer percentage, floor-rounded, from exact
/// integers (no doubles). Null when [limit] is not positive.
int? budgetPercent(Money spent, Money limit) {
  if (spent.currency != limit.currency) {
    throw CurrencyMismatchException(spent.currency, limit.currency);
  }
  if (!limit.isPositive) return null;
  final p =
      BigInt.from(spent.minorUnits) *
      BigInt.from(100) ~/
      BigInt.from(limit.minorUnits);
  return p.toInt();
}

/// Band for a usage percentage alone (credit-card usage on wallet cards,
/// where 100 % used means maxed out). Budgets with amounts use
/// [BudgetCalculator.statusOf].
BudgetStatus budgetStatus(int? percent) {
  if (percent == null || percent >= 100) {
    return percent == null ? BudgetStatus.onTrack : BudgetStatus.over;
  }
  return percent >= 80 ? BudgetStatus.nearLimit : BudgetStatus.onTrack;
}

/// The colour of a budget band.
Color budgetStatusColor(CentsyColors c, BudgetStatus s) => switch (s) {
  BudgetStatus.onTrack => c.primary,
  BudgetStatus.nearLimit => c.warning,
  BudgetStatus.over => c.error,
};

class BudgetProgressBar extends StatelessWidget {
  const BudgetProgressBar({
    required this.label,
    required this.spent,
    required this.limit,
    super.key,
  });

  final String label;
  final Money spent;
  final Money limit;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final theme = Theme.of(context);
    final percent = budgetPercent(spent, limit);
    final status = limit.isPositive
        ? BudgetCalculator.statusOf(spent, limit)
        : BudgetStatus.onTrack;
    final color = budgetStatusColor(c, status);
    final remaining = limit - spent;
    final fraction = percent == null ? 0.0 : (percent.clamp(0, 100) / 100);
    // The whole bar is one spoken label (above), so the amounts are plain
    // text spans here, formatted exactly like [MoneyText].
    MoneyText money(Money m) => MoneyText(m, size: MoneySize.small);
    final amount = context.centsyText.moneySmall.copyWith(
      color: c.textSecondary,
    );

    return Semantics(
      label: percent == null
          ? '$label: no limit set'
          : '$label: $percent percent of budget used'
                '${status == BudgetStatus.over ? ', over budget' : ''}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The share goes under the name when it does not fit beside it
          // ("Transport / ation" at 200 % text on a phone, M7.5).
          TrailingRow(
            leading: WholeWordsText(label, style: theme.textTheme.bodyMedium),
            trailing: Text(
              percent == null ? '—' : '$percent%',
              style: theme.textTheme.labelLarge?.copyWith(
                color: status == BudgetStatus.onTrack ? c.textSecondary : color,
              ),
            ),
          ),
          const SizedBox(height: Space.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(Radii.sm),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              color: color,
              backgroundColor: c.surfaceMuted,
            ),
          ),
          const SizedBox(height: Space.xs),
          // One row when it fits; stacked at large text sizes or narrow
          // widths instead of overflowing.
          OverflowBar(
            alignment: MainAxisAlignment.spaceBetween,
            spacing: Space.xs,
            overflowSpacing: 2,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: money(spent).text, style: amount),
                    TextSpan(text: ' of ', style: theme.textTheme.bodySmall),
                    TextSpan(text: money(limit).text, style: amount),
                  ],
                ),
              ),
              Text.rich(
                remaining.isNegative
                    ? TextSpan(
                        style: amount.copyWith(color: c.error),
                        children: [
                          TextSpan(text: money(-remaining).text),
                          TextSpan(
                            text: ' over',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: c.error,
                            ),
                          ),
                        ],
                      )
                    : TextSpan(
                        children: [
                          TextSpan(text: money(remaining).text, style: amount),
                          TextSpan(
                            text: ' left',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
