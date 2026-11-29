import 'package:material_ui/material_ui.dart';

import '../card_palette.dart';

/// An institution's mark: its monogram ("BPI", "G") in [CardInk] on its
/// colour, in a rounded square (redesign N2). Brand-inspired, never an
/// official logo. Decorative: the institution's name is always written
/// next to it, so it is hidden from screen readers.
///
/// [outlined] draws it on a fill of [color] itself (a card in the
/// institution's colour, redesign N3): a ring and monogram in the ink,
/// no fill of its own.
class BrandMonogram extends StatelessWidget {
  const BrandMonogram({
    required this.monogram,
    required this.color,
    this.size = 32,
    this.outlined = false,
    super.key,
  });

  final String monogram;
  final Color color;
  final double size;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final ink = CardInk.on(color);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: outlined ? null : color,
          borderRadius: BorderRadius.circular(size * 0.3),
          border: outlined ? Border.all(color: ink, width: 1.5) : null,
        ),
        padding: EdgeInsets.all(size * 0.12),
        // Fits any monogram length and text size inside the square.
        child: FittedBox(
          child: Text(
            monogram,
            maxLines: 1,
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              color: ink,
              fontWeight: FontWeight.w800,
              fontSize: size * 0.42,
              height: 1,
              letterSpacing: 0,
            ),
          ),
        ),
      ),
    );
  }
}
