import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'cards.dart';

/// One continuous list on the canvas (redesign v2, "canvas, not boxes"):
/// an optional [SectionHeader], then a single object surface holding the
/// rows, separated by hairlines. Replaces a [SectionCard] around a list
/// (recent transactions, accounts, budgets, what comes up).
///
/// Dividers start at [dividerIndent] from the surface's edge, so rows
/// with a leading icon are separated under their text, not their icon.
class ListGroup extends StatelessWidget {
  const ListGroup({
    required this.children,
    this.title,
    this.trailing,
    this.dividerIndent = Space.lg,
    this.padding = const EdgeInsets.symmetric(
      horizontal: Space.sm,
      vertical: Space.xs,
    ),
    super.key,
  });

  final List<Widget> children;
  final String? title;
  final Widget? trailing;
  final double dividerIndent;
  final EdgeInsetsGeometry padding;

  /// The indent that lines dividers up with the text of rows that start
  /// with a 40 px icon inside [Space.sm] of their own padding.
  static const iconRowIndent = Space.sm + Space.sm + 40 + Space.md;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    // Measured from the surface's edge; the surface's own padding is
    // already part of it.
    final inset = padding.resolve(Directionality.of(context));
    final indent = (dividerIndent - inset.left).clamp(0.0, double.infinity);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null || trailing != null)
          SectionHeader(title: title, trailing: trailing),
        ObjectSurface(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, row) in children.indexed) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: indent,
                    endIndent: Space.sm,
                    color: c.border,
                  ),
                // Each row its own node: a lone row would otherwise take in
                // the header ("Thu, Nov 19, spent that day …, Meralco …" as
                // one button; found with TalkBack, M7.5).
                Semantics(container: true, child: row),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
