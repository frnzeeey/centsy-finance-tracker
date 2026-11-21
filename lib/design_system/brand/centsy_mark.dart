import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../tokens.dart';

/// Which ink a mark element uses. Mapped to colours per context (app icon,
/// monochrome themed icon, in-app logo).
enum MarkInk { primary, secondary, accent }

/// A round-capped stroked arc on the 108×108 icon grid (Android adaptive
/// icon units; the safe zone is a centred circle of diameter 66).
///
/// Angles in degrees, clockwise from +x (y points down), like SVG.
@immutable
class MarkArc {
  const MarkArc(
    this.cx,
    this.cy,
    this.radius,
    this.startDeg,
    this.sweepDeg,
    this.width,
    this.ink, {
    this.roundCaps = true,
  });
  final double cx;
  final double cy;
  final double radius;
  final double startDeg;
  final double sweepDeg;
  final double width;
  final MarkInk ink;

  /// Round caps at both ends; false = butt ends (round ends are then added
  /// as dots where wanted, since a vector path has one cap style).
  final bool roundCaps;
}

@immutable
class MarkDot {
  const MarkDot(this.cx, this.cy, this.radius, this.ink);
  final double cx;
  final double cy;
  final double radius;
  final MarkInk ink;
}

/// "Balanced C" concepts (docs/BRAND_IDENTITY.md §6, direction B): a C
/// made of two arcs that balance each other, a nod to double-entry
/// (every peso has two sides).
enum CentsyMarkVariant {
  /// Two mirrored arcs with a gap at the left: the two sides of a ledger.
  splitC,

  /// One continuous C in two tones, with a "cent" in the middle.
  twoToneCent,

  /// The split C with a "cent" in the middle.
  splitCent,
}

/// Geometry of a mark variant. Single source of truth for the in-app logo,
/// SVG exports, Android vector drawables and rasterised icons.
@immutable
class CentsyMarkGeometry {
  const CentsyMarkGeometry._(this.arcs, this.dots);

  factory CentsyMarkGeometry.of(CentsyMarkVariant v) {
    const c = 54.0;
    const r = 21.0;
    const w = 9.5;
    const opening = 40.0; // half-angle of the C's mouth (right side)
    switch (v) {
      case CentsyMarkVariant.splitC || CentsyMarkVariant.splitCent:
        // Left gap wide enough that round caps never touch.
        const halfGap = 17.0;
        const sweep = 180 - halfGap - opening;
        return CentsyMarkGeometry._(
          [
            const MarkArc(c, c, r, 180 + halfGap, sweep, w, MarkInk.primary),
            const MarkArc(c, c, r, opening, sweep, w, MarkInk.secondary),
          ],
          [
            if (v == CentsyMarkVariant.splitCent)
              const MarkDot(c + 3, c, 5.5, MarkInk.accent),
          ],
        );
      case CentsyMarkVariant.twoToneCent:
        // Butt ends meet cleanly at the left (9 o'clock); the mouth ends
        // get round caps drawn as dots in each arc's ink.
        double px(double deg) => c + r * math.cos(deg * math.pi / 180);
        double py(double deg) => c + r * math.sin(deg * math.pi / 180);
        return CentsyMarkGeometry._(
          const [
            MarkArc(
              c,
              c,
              r,
              opening,
              180 - opening,
              w,
              MarkInk.secondary,
              roundCaps: false,
            ),
            MarkArc(
              c,
              c,
              r,
              180,
              180 - opening,
              w,
              MarkInk.primary,
              roundCaps: false,
            ),
          ],
          [
            MarkDot(px(opening), py(opening), w / 2, MarkInk.secondary),
            MarkDot(px(-opening), py(-opening), w / 2, MarkInk.primary),
            const MarkDot(c + 3, c, 5.5, MarkInk.accent),
          ],
        );
    }
  }

  /// Side of the square design grid.
  static const grid = 108.0;

  final List<MarkArc> arcs;
  final List<MarkDot> dots;

  /// SVG path data for [a] (one arc segment, sweep < 360).
  static String arcPathData(MarkArc a) {
    double rad(double d) => d * math.pi / 180;
    String n(double v) =>
        v.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
    final x1 = a.cx + a.radius * math.cos(rad(a.startDeg));
    final y1 = a.cy + a.radius * math.sin(rad(a.startDeg));
    final end = a.startDeg + a.sweepDeg;
    final x2 = a.cx + a.radius * math.cos(rad(end));
    final y2 = a.cy + a.radius * math.sin(rad(end));
    final large = a.sweepDeg.abs() > 180 ? 1 : 0;
    final sweepFlag = a.sweepDeg >= 0 ? 1 : 0;
    return 'M${n(x1)},${n(y1)} A${n(a.radius)},${n(a.radius)} 0 $large,$sweepFlag ${n(x2)},${n(y2)}';
  }

  /// Standalone SVG of the mark on the 108 grid (optionally on a square
  /// background).
  String toSvg(Map<MarkInk, String> inks, {String? background}) {
    final b = StringBuffer()
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108" width="108" height="108">',
      );
    if (background != null) {
      b.writeln('  <rect width="108" height="108" fill="$background"/>');
    }
    for (final a in arcs) {
      b.writeln(
        '  <path d="${arcPathData(a)}" fill="none" stroke="${inks[a.ink]}" '
        'stroke-width="${a.width}" stroke-linecap="${a.roundCaps ? 'round' : 'butt'}"/>',
      );
    }
    for (final d in dots) {
      b.writeln(
        '  <circle cx="${d.cx}" cy="${d.cy}" r="${d.radius}" fill="${inks[d.ink]}"/>',
      );
    }
    b.write('</svg>');
    return b.toString();
  }

  void paint(Canvas canvas, Size size, Map<MarkInk, Color> inks) {
    final s = size.shortestSide / grid;
    canvas.save();
    canvas.translate((size.width - grid * s) / 2, (size.height - grid * s) / 2);
    canvas.scale(s);
    for (final a in arcs) {
      final rect = Rect.fromCircle(
        center: Offset(a.cx, a.cy),
        radius: a.radius,
      );
      canvas.drawArc(
        rect,
        a.startDeg * math.pi / 180,
        a.sweepDeg * math.pi / 180,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = a.width
          ..strokeCap = a.roundCaps ? StrokeCap.round : StrokeCap.butt
          ..isAntiAlias = true
          ..color = inks[a.ink]!,
      );
    }
    for (final d in dots) {
      canvas.drawCircle(
        Offset(d.cx, d.cy),
        d.radius,
        Paint()..color = inks[d.ink]!,
      );
    }
    canvas.restore();
  }
}

/// The Centsy mark as a widget. The mark occupies the central part of a
/// [size]×[size] box, with adaptive-icon padding included.
class CentsyMark extends StatelessWidget {
  const CentsyMark({
    required this.size,
    required this.inks,
    this.variant = CentsyMarkVariant.twoToneCent,
    super.key,
  });

  final double size;
  final CentsyMarkVariant variant;
  final Map<MarkInk, Color> inks;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Centsy',
    image: true,
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _MarkPainter(CentsyMarkGeometry.of(variant), inks),
      ),
    ),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.geometry, this.inks);
  final CentsyMarkGeometry geometry;
  final Map<MarkInk, Color> inks;

  @override
  void paint(Canvas canvas, Size size) => geometry.paint(canvas, size, inks);

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.geometry != geometry || old.inks != inks;
}

/// Mark colours for the current theme (the chosen app mark is concept B,
/// "two-tone C + cent", docs/BRAND_IDENTITY.md §6).
Map<MarkInk, Color> markInksFor(BuildContext context) {
  final c = context.centsy;
  final dark = c.brightness == Brightness.dark;
  return {
    MarkInk.primary: dark ? c.textPrimary : c.primary,
    MarkInk.secondary: const Color(0xFFA8B5A1), // Sage 300 in both themes
    MarkInk.accent: dark ? c.accent : const Color(0xFFD7A59A), // dusty rose
  };
}

/// Mark + "centsy" wordmark (onboarding, About). [height] is the wordmark
/// cap-to-baseline scale; the mark is sized to match.
class CentsyLogo extends StatelessWidget {
  const CentsyLogo({this.height = 40, super.key});

  final double height;

  @override
  Widget build(BuildContext context) {
    // The mark occupies ~52/108 of its box; size the box so the visible
    // mark matches the wordmark height.
    final markBox = height * 2.1;
    return Semantics(
      label: 'Centsy',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: height * 1.25,
            height: height * 1.25,
            child: OverflowBox(
              maxWidth: markBox,
              maxHeight: markBox,
              child: CentsyMark(size: markBox, inks: markInksFor(context)),
            ),
          ),
          SizedBox(width: height * 0.2),
          Text(
            'centsy',
            style: TextStyle(
              fontFamily: centsyFontFamily,
              fontSize: height,
              height: 1,
              fontWeight: FontWeight.w600,
              letterSpacing: -height * 0.03,
              color: context.centsy.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
