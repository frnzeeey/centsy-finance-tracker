import 'package:centsy_engine/centsy_engine.dart';
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'money_text.dart';

/// A bordered surface with an optional header row (title + trailing action).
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
  Widget build(BuildContext context) => Card(
    // Card merges all descendants into one screen-reader node by default;
    // sections hold lists and controls that must stay separate (found in
    // M1.4: a whole budget/history section was read as one label).
    semanticContainer: false,
    child: Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null || trailing != null) ...[
            Row(
              children: [
                if (title != null)
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title!,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                ?trailing,
              ],
            ),
            const SizedBox(height: Space.md),
          ],
          child,
        ],
      ),
    ),
  );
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

/// Teaches the first action when a list is empty (DESIGN_SYSTEM §7).
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.centsy;
    return Padding(
      padding: const EdgeInsets.all(Space.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: c.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 32, color: c.onPrimaryContainer),
          ),
          const SizedBox(height: Space.lg),
          Text(
            title,
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: Space.sm),
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(color: c.textSecondary),
            textAlign: TextAlign.center,
          ),
          if (action != null) ...[const SizedBox(height: Space.lg), action!],
        ],
      ),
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
/// 170 fits Montserrat labels like "Owed on cards & loans" on one line),
/// otherwise as label/amount rows, so amounts are never cut off on narrow
/// phones (found in the M1.4 review at 390 px).
class StatGroup extends StatelessWidget {
  const StatGroup({required this.items, this.minItemWidth = 170, super.key});

  final List<StatItem> items;
  final double minItemWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      if (box.maxWidth / items.length >= minItemWidth) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final i in items)
              Expanded(
                child: StatTile(label: i.label, value: i.value, role: i.role),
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
        ],
      );
    },
  );
}
