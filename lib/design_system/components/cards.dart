import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'money_text.dart';

/// A titled section (redesign v2, "canvas, not boxes"): the [title] and
/// [trailing] action sit on the page as a [SectionHeader]; the content
/// rests on one object surface below it.
class SectionCard extends StatelessWidget {
  const SectionCard({
    required this.child,
    this.title,
    this.trailing,
    this.padding = const EdgeInsets.all(Space.lg),
    super.key,
  });

  final Widget child;
  final String? title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      if (title != null || trailing != null)
        SectionHeader(title: title, trailing: trailing),
      ObjectSurface(padding: padding, child: child),
    ],
  );
}

/// A section's heading on the canvas, with an optional action ("See all")
/// or figure (a group's total), and an optional one-line [caption] under
/// the title saying what the section holds.
class SectionHeader extends StatelessWidget {
  const SectionHeader({this.title, this.trailing, this.caption, super.key});

  final String? title;
  final Widget? trailing;
  final String? caption;

  Widget _row(BuildContext context, {required double bottom}) => Padding(
    padding: EdgeInsetsDirectional.only(start: Space.xs, bottom: bottom),
    child: ConstrainedBox(
      // Same height with or without an action, so sections line up.
      constraints: const BoxConstraints(minHeight: 32),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            if (title != null)
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title!,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              )
            else
              const Spacer(),
            // Its own width at the end of the row, but never more than half
            // of it, so a narrow window cannot overflow.
            if (trailing != null)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth / 2),
                child: trailing,
              ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (caption == null) return _row(context, bottom: Space.sm);
    final c = context.centsy;
    // The caption under the whole row, so a total stays on the title's
    // line; the header's bottom space moves below the caption.
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: Space.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          _row(context, bottom: 0),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: Space.xs),
            child: Text(
              caption!,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: c.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

/// An object resting on the canvas (list groups, wallets, goals, the
/// hero): [objectDecoration] with ink ripples clipped to its shape.
class ObjectSurface extends StatelessWidget {
  const ObjectSurface({
    required this.child,
    this.padding = const EdgeInsets.all(Space.lg),
    this.color,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    return DecoratedBox(
      decoration: objectDecoration(c, color: color),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: Radii.lgAll,
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// A labelled headline figure (dashboard "Available to spend", "Net worth").
class StatTile extends StatelessWidget {
  const StatTile({
    required this.label,
    required this.value,
    this.role = MoneyRole.balance,
    this.caption,
    this.icon,
    this.large = false,
    super.key,
  });

  final String label;
  final Money value;
  final MoneyRole role;
  final String? caption;
  final IconData? icon;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.centsy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: c.textSecondary),
              const SizedBox(width: Space.xs),
            ],
            Flexible(
              child: Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: c.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.xs),
        MoneyText(
          value,
          role: role,
          size: large ? MoneySize.display : MoneySize.title,
        ),
        if (caption != null) ...[
          const SizedBox(height: Space.xs),
          Text(caption!, style: theme.textTheme.bodySmall),
        ],
      ],
    );
  }
}

/// Marks Pro features. Never blocks viewing existing data (FREEMIUM §3).
class ProBadge extends StatelessWidget {
  const ProBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    return Semantics(
      label: 'Pro feature',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Space.sm, vertical: 2),
        decoration: BoxDecoration(
          color: c.accent,
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
        child: Text(
          'PRO',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: c.onAccent,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
          ),
        ),
      ),
    );
  }
}

/// One labelled figure in a [StatGroup].
@immutable
class StatItem {
  const StatItem(this.label, this.value, {this.role = MoneyRole.balance});
  final String label;
  final Money value;
  final MoneyRole role;
}

/// Several figures side by side when there is room (≥ [minItemWidth] each;
/// 170 fits Manrope labels like "Owed on cards & loans" on one line),
/// otherwise as label/amount rows, so amounts are never cut off on narrow
/// phones (found in the M1.4 review at 390 px).
class StatGroup extends StatelessWidget {
  const StatGroup({required this.items, this.minItemWidth = 170, super.key});

  final List<StatItem> items;
  final double minItemWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // Larger text needs wider columns: scale the threshold with it.
      final min = minItemWidth * textGrowth(context);
      if (box.maxWidth / items.length >= min) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final i in items)
              // One spoken unit per figure ("Net worth, 43,260.00 …"): side by
              // side, Android would otherwise read both labels, then both
              // amounts (found in the R7 accessibility dump).
              Expanded(
                child: MergeSemantics(
                  child: StatTile(label: i.label, value: i.value, role: i.role),
                ),
              ),
          ],
        );
      }
      final theme = Theme.of(context);
      return Column(
        children: [
          for (final (n, i) in items.indexed)
            Padding(
              padding: EdgeInsets.only(top: n == 0 ? 0 : Space.sm),
              child: MergeSemantics(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        i.label,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: context.centsy.textSecondary,
                        ),
                      ),
                    ),
                    MoneyText(i.value, role: i.role, size: MoneySize.title),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}
