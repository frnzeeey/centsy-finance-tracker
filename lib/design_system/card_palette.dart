import 'package:material_ui/material_ui.dart';

import 'contrast.dart';

/// Colours an account card can be filled with (redesign N2), and the ink
/// drawn on any card fill.
///
/// A card is a solid object in its own colour, like a physical card, in
/// both themes: the fill does not change with dark mode, so the ink is
/// chosen from the fill alone ([CardInk.on]).

/// Light and dark ink for text and icons on a card fill.
abstract final class CardInk {
  static const light = Color(0xFFFFFFFF);
  static const dark = Color(0xFF121614);

  /// The ink that contrasts more with [fill]. Every [CardPalette] swatch
  /// and every institution colour reaches 4.5:1 with it (tested).
  static Color on(Color fill) {
    final opaque = fill.withValues(alpha: 1);
    return contrastRatio(light, opaque) >= contrastRatio(dark, opaque)
        ? light
        : dark;
  }
}

/// One colour a person can give an account card.
@immutable
class CardSwatch {
  const CardSwatch(this.name, this.color);

  /// Read by screen readers and shown in the tooltip ("Teal").
  final String name;
  final Color color;
}

/// The card colours offered in the account form, in hue order. Mid-to-deep
/// tones so a card reads as an object on the light and the dark canvas.
abstract final class CardPalette {
  static const swatches = [
    CardSwatch('Ink', Color(0xFF1F2A30)),
    CardSwatch('Navy', Color(0xFF1C3D7A)),
    CardSwatch('Blue', Color(0xFF2563C9)),
    CardSwatch('Teal', Color(0xFF0E7C7B)),
    CardSwatch('Green', Color(0xFF1F7A4D)),
    CardSwatch('Olive', Color(0xFF5E6B1F)),
    CardSwatch('Amber', Color(0xFFE0A526)),
    CardSwatch('Orange', Color(0xFFD9622B)),
    CardSwatch('Red', Color(0xFFB3261E)),
    CardSwatch('Berry', Color(0xFF9C2A62)),
    CardSwatch('Purple', Color(0xFF5B3C9E)),
    CardSwatch('Stone', Color(0xFF8A8478)),
  ];

  /// The swatch called [name] (a fixed choice in code, e.g. a type's
  /// card colour).
  static Color named(String name) =>
      swatches.firstWhere((s) => s.name == name).color;

  /// The swatch stored as [argb], or null (no colour, or one this
  /// version doesn't offer, e.g. synced from a newer one).
  static CardSwatch? byArgb(int? argb) {
    if (argb == null) return null;
    for (final s in swatches) {
      if (s.color.toARGB32() == argb) return s;
    }
    return null;
  }
}
