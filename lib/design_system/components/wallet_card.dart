import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'budget_progress_bar.dart';
import 'cards.dart';
import 'category_icon.dart';
import 'money_text.dart';

/// An account as a distinct object (redesign v2 D6): an [ObjectSurface]
/// in the account type's soft tint, resting on the canvas with the object
/// shadow, with name, balance and type. Credit cards can show how much of
/// the limit is used.
///
/// Screen readers hear one merged label, e.g. "GCash, 4,820.50 Philippine
/// Peso, E-wallet", and a tap action when [onTap] is set.
class WalletCard extends StatelessWidget {
  const WalletCard({
    required this.icon,
    required this.name,
    required this.balance,
    required this.caption,
    required this.tint,
    this.creditUsedPercent,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String name;

  /// Display balance (amount owed for liabilities).
  final Money balance;

  /// Type, or "Owed · Credit card" for liabilities.
  final String caption;
  final Color tint;

  /// Share of a credit limit in use (0–100+), drawn as a thin bar.
  final int? creditUsedPercent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final used = creditUsedPercent;
    return ObjectSurface(
      color: tintContainer(c, tint),
      padding: EdgeInsets.zero,
      child: MergeSemantics(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Space.lg),
            // Name at the top, money at the bottom (cards in a fixed-height
            // strip line up; in a grid they take their natural height).
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(icon, size: IconSizes.md, color: tint),
                    const SizedBox(width: Space.sm),
                    Expanded(
                      child: Text(
                        name,
                        style: t.labelLarge?.copyWith(color: c.textPrimary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: Space.lg),
                    MoneyText(balance, size: MoneySize.title),
                    Text(
                      caption,
                      style: t.bodySmall?.copyWith(color: c.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (used != null) ...[
                      const SizedBox(height: Space.sm),
                      ClipRRect(
                        borderRadius: Radii.smAll,
                        child: LinearProgressIndicator(
                          value: used.clamp(0, 100) / 100,
                          minHeight: 4,
                          color: budgetStatusColor(c, budgetStatus(used)),
                          backgroundColor: c.surface,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
