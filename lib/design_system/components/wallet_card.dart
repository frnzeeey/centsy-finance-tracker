import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../card_palette.dart';
import '../tokens.dart';
import 'brand_monogram.dart';
import 'budget_progress_bar.dart';
import 'cards.dart';
import 'money_text.dart';

/// An account as a physical card (redesign N3, ADR-059): an
/// [ObjectSurface] filled with the account's card colour (chosen, the
/// institution's, or the type's), the same in both themes, with every
/// mark in [CardInk] so it reads 4.5:1 or more on any fill. The
/// institution's monogram (else the type's icon), name, balance and type;
/// credit cards show how much of the limit is used.
///
/// Screen readers hear one merged label, e.g. "GCash, 4,820.50 Philippine
/// Peso, E-wallet", and a tap action when [onTap] is set.
class WalletCard extends StatelessWidget {
  const WalletCard({
    required this.icon,
    required this.name,
    required this.balance,
    required this.caption,
    required this.color,
    this.monogram,
    this.creditUsedPercent,
    this.onTap,
    super.key,
  });

  /// The type's icon, drawn when there is no [monogram].
  final IconData icon;

  /// The institution's monogram ("BPI"), or null.
  final String? monogram;
  final String name;

  /// Display balance (amount owed for liabilities).
  final Money balance;

  /// Type, or "Owed · Credit card" for liabilities.
  final String caption;

  /// The card fill.
  final Color color;

  /// Share of a credit limit in use (0–100+), drawn as a thin bar.
  final int? creditUsedPercent;
  final VoidCallback? onTap;

  /// Size of the monogram or icon mark.
  static const markSize = 28.0;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ink = CardInk.on(color);
    final used = creditUsedPercent;
    final status = budgetStatus(used);
    final mark = monogram;
    return ObjectSurface(
      color: color,
      padding: EdgeInsets.zero,
      child: MergeSemantics(
        child: InkWell(
          onTap: onTap,
          // Feedback in the card's own ink: the theme's overlays are made
          // for the canvas, not for a coloured fill.
          overlayColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.pressed)
                ? ink.withValues(alpha: 0.16)
                : s.contains(WidgetState.focused) ||
                      s.contains(WidgetState.hovered)
                ? ink.withValues(alpha: 0.10)
                : null,
          ),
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
                    if (mark != null)
                      BrandMonogram(
                        monogram: mark,
                        color: color,
                        size: markSize,
                        outlined: true,
                      )
                    else
                      SizedBox.square(
                        dimension: markSize,
                        child: Icon(icon, size: IconSizes.md, color: ink),
                      ),
                    const SizedBox(width: Space.sm),
                    Expanded(
                      child: Text(
                        name,
                        style: t.labelLarge?.copyWith(color: ink),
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
                    MoneyText(
                      balance,
                      size: MoneySize.title,
                      style: TextStyle(color: ink),
                    ),
                    Text(
                      caption,
                      style: t.bodySmall?.copyWith(color: ink),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (used != null) ...[
                      const SizedBox(height: Space.sm),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: Radii.smAll,
                              child: LinearProgressIndicator(
                                value: used.clamp(0, 100) / 100,
                                minHeight: 4,
                                color: ink,
                                backgroundColor: ink.withValues(alpha: 0.28),
                              ),
                            ),
                          ),
                          // Status colours can't be trusted on any fill:
                          // near or over the limit is a mark in the ink.
                          if (status != BudgetStatus.onTrack) ...[
                            const SizedBox(width: Space.xs),
                            Icon(
                              status == BudgetStatus.over
                                  ? Symbols.error_rounded
                                  : Symbols.warning_rounded,
                              size: IconSizes.sm,
                              color: ink,
                            ),
                          ],
                        ],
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
