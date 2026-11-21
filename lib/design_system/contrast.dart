import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// WCAG 2.x relative luminance of an opaque colour.
double relativeLuminance(Color c) {
  double channel(double v) =>
      v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b);
}

/// WCAG contrast ratio between two opaque colours (1.0 – 21.0).
double contrastRatio(Color a, Color b) {
  final la = relativeLuminance(a);
  final lb = relativeLuminance(b);
  final hi = math.max(la, lb);
  final lo = math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

/// WCAG 2.2 AA thresholds.
abstract final class WcagAA {
  /// Body text.
  static const text = 4.5;

  /// Large text (≥ 18.66 px bold / 24 px regular) and non-text UI parts
  /// (icons, input borders, chart marks).
  static const largeTextAndUi = 3.0;
}
