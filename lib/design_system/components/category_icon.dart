import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// Strength of the tint behind tinted icons ([CategoryIcon], status icons).
const tintContainerAlpha = 0.14;

/// The soft container colour for an icon drawn in [tint]: [tint] at 14 %
/// over the card surface. Icons in [tint] keep ≥ 3:1 against it for every
/// chart and status colour in both themes (contrast_test.dart).
Color tintContainer(CentsyColors c, Color tint) =>
    Color.alphaBlend(tint.withValues(alpha: tintContainerAlpha), c.surface);

/// A category's icon in a soft rounded container, tinted with the
/// category's colour (neutral sage when it has none). Makes lists and
/// pickers scannable by shape and colour, never by colour alone: the
/// category name is always shown next to it.
class CategoryIcon extends StatelessWidget {
  const CategoryIcon(this.icon, {this.tint, this.size = 40, super.key});

  final IconData icon;

  /// Category colour; defaults to [CentsyColors.primary].
  final Color? tint;

  /// Container edge length; the glyph is half of it.
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final color = tint ?? c.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tintContainer(c, color),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(icon, size: size / 2, color: color),
    );
  }
}
