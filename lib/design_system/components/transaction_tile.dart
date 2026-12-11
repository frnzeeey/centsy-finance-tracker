import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'category_icon.dart';
import 'money_text.dart';
import 'trailing_row.dart';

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
    this.hasFiles = false,
    this.onTap,
    super.key,
  });

  /// Shows a paperclip after the title: files are attached (M4.6b).
  final bool hasFiles;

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
      borderRadius: Radii.mdAll,
      child: InkWell(
        borderRadius: Radii.mdAll,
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
                // Tint shows the type: neutral spending, green money in,
                // grey transfers (the amount's sign says it too).
                CategoryIcon(
                  icon,
                  tint: switch (kind) {
                    TileAmountKind.expense => c.primary,
                    TileAmountKind.income || TileAmountKind.refund => c.success,
                    TileAmountKind.transfer => c.textSecondary,
                  },
                ),
                const SizedBox(width: Space.md),
                // The amount goes under the title when it does not fit
                // beside it (200 % text on a narrow phone, M7.5).
                Expanded(
                  child: TrailingRow(
                    leading: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Ellipsizes(
                                child: Text(
                                  title,
                                  style: theme.textTheme.bodyLarge,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                            if (hasFiles) ...[
                              const SizedBox(width: Space.xs),
                              Icon(
                                Symbols.attach_file_rounded,
                                size: 16,
                                color: c.textSecondary,
                                semanticLabel: 'Has files',
                              ),
                            ],
                          ],
                        ),
                        Ellipsizes(
                          child: Text(
                            subtitle,
                            style: theme.textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    trailing: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        MoneyText(amount, role: role),
                        ?trailingCaption,
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
