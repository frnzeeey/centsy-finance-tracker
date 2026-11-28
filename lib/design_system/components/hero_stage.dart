import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'cards.dart';
import 'money_text.dart';

/// A screen's one dominant figure (redesign v2, "the number is the
/// hero"): its [label], the amount at hero size with split-weight
/// decimals, a [caption] saying what it counts, and an optional [footer]
/// below a hairline for the figures that support it.
///
/// One plain object surface: no glass, no gradient, nothing competing
/// with the amount. Screen readers hear the label, then the amount.
class HeroStage extends StatelessWidget {
  const HeroStage({
    required this.label,
    required this.amount,
    this.caption,
    this.footer,
    this.role = MoneyRole.balance,
    this.animate = true,
    super.key,
  });

  final String label;
  final Money amount;
  final String? caption;
  final Widget? footer;
  final MoneyRole role;

  /// Crossfades when the amount changes while visible.
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return ObjectSurface(
      padding: const EdgeInsets.fromLTRB(
        Space.xl,
        Space.xl,
        Space.xl,
        Space.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            label,
            style: t.labelLarge?.copyWith(
              color: c.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: Space.xs),
          MoneyText(amount, size: MoneySize.hero, role: role, animate: animate),
          if (caption != null)
            Text(
              caption!,
              style: t.bodySmall?.copyWith(color: c.textSecondary),
            ),
          if (footer != null) ...[
            const SizedBox(height: Space.lg),
            Divider(height: 1, thickness: 1, color: c.border),
            const SizedBox(height: Space.md),
            footer!,
          ] else
            const SizedBox(height: Space.sm),
        ],
      ),
    );
  }
}
