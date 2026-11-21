import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'money_text.dart';

/// How a list row's amount reads.
enum TileAmountKind { expense, income, transfer, refund }

/// One transaction row: category icon, title, "category · account"
/// subtitle, amount with the right sign/colour, optional running balance.
///
/// Transfers are shown neutral (no sign, muted): they are never spending
/// or income (FINANCIAL_ENGINE §3).
class TransactionTile extends StatelessWidget {
  const TransactionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.kind,
    this.trailingCaption,
    this.selected = false,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  /// Positive display amount.
  final Money amount;
  final TileAmountKind kind;

  /// E.g. the running balance in an account register.
  final Widget? trailingCaption;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final theme = Theme.of(context);
    final role = switch (kind) {
      TileAmountKind.expense => MoneyRole.expense,
      TileAmountKind.income || TileAmountKind.refund => MoneyRole.income,
      TileAmountKind.transfer => MoneyRole.muted,
    };
    return Material(
      color: selected ? c.primaryContainer : Colors.transparent,
      borderRadius: Radii.smAll,
      child: InkWell(
        borderRadius: Radii.smAll,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: TouchTarget.min + 8),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Space.sm,
              vertical: Space.sm,
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: kind == TileAmountKind.transfer
                        ? c.surfaceMuted
                        : c.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 20, color: c.onPrimaryContainer),
                ),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.bodyLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Space.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    MoneyText(amount, role: role),
                    ?trailingCaption,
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
