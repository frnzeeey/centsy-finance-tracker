import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'money_text.dart';

/// Budget health band (docs/DESIGN_SYSTEM.md §2: colour shifts at 80% and
/// 100%). Colour is never the only signal: the percentage is always shown.
enum BudgetStatus { onTrack, nearLimit, over }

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
    final status = budgetStatus(percent);
    final color = budgetStatusColor(c, status);
    final remaining = limit - spent;
    final fraction = percent == null ? 0.0 : (percent.clamp(0, 100) / 100);

    return Semantics(
      label: percent == null
          ? '$label: no limit set'
          : '$label: $percent percent of budget used'
                '${status == BudgetStatus.over ? ', over budget' : ''}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              Text(
                percent == null ? '—' : '$percent%',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: status == BudgetStatus.onTrack
                      ? c.textSecondary
                      : color,
                ),
              ),
            ],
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
          Row(
            children: [
              MoneyText(spent, size: MoneySize.small, role: MoneyRole.muted),
              Text(' of ', style: theme.textTheme.bodySmall),
              MoneyText(limit, size: MoneySize.small, role: MoneyRole.muted),
              const Spacer(),
              if (remaining.isNegative) ...[
                MoneyText(
                  -remaining,
                  size: MoneySize.small,
                  role: MoneyRole.problem,
                ),
                Text(
                  ' over',
                  style: theme.textTheme.bodySmall?.copyWith(color: c.error),
                ),
              ] else ...[
                MoneyText(
                  remaining,
                  size: MoneySize.small,
                  role: MoneyRole.muted,
                ),
                Text(' left', style: theme.textTheme.bodySmall),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
