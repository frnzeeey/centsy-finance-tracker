import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../tokens.dart';

/// Liquid Glass (docs/DESIGN_SYSTEM.md §13, REDESIGN_AUDIT §7).
///
/// Glass is for *floating* chrome only: the phone navigation bar, sheets
/// that hold navigation or choices, dialogs, toolbars and toasts. Balances,
/// lists and other financial content always sit on opaque surfaces.
///
/// Readability does not depend on what scrolls underneath: the tint
/// ([CentsyColors.glassFill]) is 86 % opaque and the glass text colours are
/// contrast-tested over solid black and solid white (contrast_test.dart).

/// Turns glass into plain opaque surfaces below it ("Reduce transparency").
///
/// Glass is also reduced automatically when the platform asks for high
/// contrast. The in-app switch (Settings → Reduce transparency, M3.9a)
/// sets this widget at the app's root (CentsyApp).
class GlassScope extends InheritedWidget {
  const GlassScope({
    required this.reduceTransparency,
    required super.child,
    super.key,
  });

  final bool reduceTransparency;

  /// True when glass below [context] must render opaque.
  static bool reduceTransparencyOf(BuildContext context) =>
      (context
              .dependOnInheritedWidgetOfExactType<GlassScope>()
              ?.reduceTransparency ??
          false) ||
      MediaQuery.highContrastOf(context);

  @override
  bool updateShouldNotify(GlassScope oldWidget) =>
      reduceTransparency != oldWidget.reduceTransparency;
}

/// A frosted, tinted surface: background blur, glass tint, hairline edge
/// highlight and one soft floating shadow. Opaque under [GlassScope]'s
/// reduce-transparency mode or platform high contrast.
///
/// Children should use [CentsyColors.onGlass] / [CentsyColors.onGlassSecondary]
/// for text and icons; [GlassSurface] sets them as the default text and
/// icon colours.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    required this.child,
    this.borderRadius,
    this.shape,
    this.padding,
    this.shadow = true,
    this.sheen = false,
    super.key,
  });

  final Widget child;

  /// A custom outline (the dock's [NotchedPillBorder]) instead of the
  /// rounded rectangle: the clip, blur, tint, edge and shadow all follow
  /// it. Its side is replaced by the glass edge.
  final OutlinedBorder? shape;

  /// A faint white reflection along the top edge ([Glass.sheenLight] /
  /// [Glass.sheenDark]), under the content. Floating bars only; none when
  /// transparency is reduced.
  final bool sheen;

  /// Defaults to [Radii.xlAll] (floating bars and toolbars).
  final BorderRadius? borderRadius;
  final EdgeInsetsGeometry? padding;

  /// False for surfaces that already sit on a scrim (sheets).
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final reduced = GlassScope.reduceTransparencyOf(context);
    final radius = borderRadius ?? Radii.xlAll;
    final edge = BorderSide(
      color: reduced ? c.border : c.glassBorder,
      width: Glass.borderWidth,
    );
    final fill = reduced ? c.surface : c.glassFill;
    final outline = shape?.copyWith(side: edge);

    Widget content = DecoratedBox(
      decoration: outline != null
          ? ShapeDecoration(color: fill, shape: outline)
          : BoxDecoration(
              color: fill,
              borderRadius: radius,
              border: Border.fromBorderSide(edge),
            ),
      // Ink (row highlights, ripples) inside the glass paints here rather
      // than on an ancestor Material hidden beneath the tint.
      child: _Sheen(
        on: sheen && !reduced,
        child: Material(
          type: MaterialType.transparency,
          child: IconTheme.merge(
            data: IconThemeData(color: c.onGlass),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: c.onGlass),
              child: ListTileTheme.merge(
                iconColor: c.onGlassSecondary,
                textColor: c.onGlass,
                child: padding == null
                    ? child
                    : Padding(padding: padding!, child: child),
              ),
            ),
          ),
        ),
      ),
    );
    if (!reduced) {
      content = BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: Glass.blurSigma,
          sigmaY: Glass.blurSigma,
        ),
        child: content,
      );
    }
    if (outline != null) {
      content = ClipPath(
        clipper: ShapeBorderClipper(shape: outline),
        child: content,
      );
      if (!shadow) return content;
      return CustomPaint(
        painter: _OutsetPathShadowPainter(outline, Shadows.floating(c)),
        child: content,
      );
    }
    content = ClipRRect(borderRadius: radius, child: content);
    if (!shadow) return content;
    return CustomPaint(
      painter: _OutsetShadowPainter(radius, Shadows.floating(c)),
      child: content,
    );
  }
}

/// A pill with a round notch in its top edge, centred, for a raised
/// button to sit in (the phone dock, redesign F1). The notch is
/// [notchRadius] around a centre [notchCenterY] below the top edge, with
/// the smooth shoulders of Material's [CircularNotchedRectangle]; the
/// corners are [borderRadius].
///
/// Its [side] is painted inside the outline, like a [Border] on a box.
class NotchedPillBorder extends OutlinedBorder {
  const NotchedPillBorder({
    required this.borderRadius,
    required this.notchRadius,
    this.notchCenterY = 0,
    super.side,
  });

  final BorderRadius borderRadius;
  final double notchRadius;
  final double notchCenterY;

  /// The outline without its notch: what the glass's shadow is cast from,
  /// so the notch shows only the page (no shadow pooling inside it).
  RoundedRectangleBorder get hull =>
      RoundedRectangleBorder(borderRadius: borderRadius);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    final guest = Rect.fromCircle(
      center: Offset(rect.center.dx, rect.top + notchCenterY),
      radius: notchRadius,
    );
    final notched = const CircularNotchedRectangle().getOuterPath(rect, guest);
    return Path.combine(
      PathOperation.intersect,
      notched,
      Path()..addRRect(borderRadius.toRRect(rect)),
    );
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      getOuterPath(rect, textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none || side.width == 0) return;
    final path = getOuterPath(rect);
    // Twice the width, clipped to the shape: only the inner half shows.
    canvas
      ..save()
      ..clipPath(path)
      ..drawPath(path, side.toPaint()..strokeWidth = side.width * 2)
      ..restore();
  }

  @override
  NotchedPillBorder copyWith({BorderSide? side}) => NotchedPillBorder(
    borderRadius: borderRadius,
    notchRadius: notchRadius,
    notchCenterY: notchCenterY,
    side: side ?? this.side,
  );

  @override
  ShapeBorder scale(double t) => NotchedPillBorder(
    borderRadius: borderRadius * t,
    notchRadius: notchRadius * t,
    notchCenterY: notchCenterY * t,
    side: side.scale(t),
  );

  @override
  bool operator ==(Object other) =>
      other is NotchedPillBorder &&
      other.borderRadius == borderRadius &&
      other.notchRadius == notchRadius &&
      other.notchCenterY == notchCenterY &&
      other.side == side;

  @override
  int get hashCode =>
      Object.hash(borderRadius, notchRadius, notchCenterY, side);
}

/// [_OutsetShadowPainter] for any outline: shadows only outside [shape].
/// A notched outline casts its shadow from its [NotchedPillBorder.hull]:
/// a shadow cast into the notch pooled there as a dark bowl under the
/// raised button (F4).
class _OutsetPathShadowPainter extends CustomPainter {
  _OutsetPathShadowPainter(this.shape, this.shadows);

  final ShapeBorder shape;
  final List<BoxShadow> shadows;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outline = shape;
    final path = (outline is NotchedPillBorder ? outline.hull : outline)
        .getOuterPath(rect);
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect.inflate(200))
      ..addPath(path, Offset.zero);
    canvas
      ..save()
      ..clipPath(outside);
    for (final s in shadows) {
      canvas.drawPath(path.shift(s.offset), s.toPaint());
    }
    canvas.restore();
  }

  // Paints only; taps belong to the glass, and in a notch to the page.
  @override
  bool hitTest(Offset position) => false;

  @override
  bool shouldRepaint(_OutsetPathShadowPainter old) =>
      old.shape != shape || !listEquals(old.shadows, shadows);
}

/// The top-edge reflection of [GlassSurface.sheen]: white fading out by
/// mid-height, painted under [child].
class _Sheen extends StatelessWidget {
  const _Sheen({required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!on) return child;
    final dark = context.centsy.brightness == Brightness.dark;
    final white = Colors.white.withValues(
      alpha: dark ? Glass.sheenDark : Glass.sheenLight,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [white, white.withValues(alpha: 0)],
          stops: const [0, 0.5],
        ),
      ),
      child: child,
    );
  }
}

/// Paints shadows only *outside* a rounded rectangle. A normal box shadow
/// also fills the area under the shape, which would show through the
/// translucent glass and make it look grey.
class _OutsetShadowPainter extends CustomPainter {
  _OutsetShadowPainter(this.radius, this.shadows);

  final BorderRadius radius;
  final List<BoxShadow> shadows;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = radius.toRRect(Offset.zero & size);
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(shape.outerRect.inflate(200))
      ..addRRect(shape);
    canvas
      ..save()
      ..clipPath(outside);
    for (final s in shadows) {
      canvas.drawRRect(
        shape.shift(s.offset).inflate(s.spreadRadius),
        s.toPaint(),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OutsetShadowPainter old) =>
      old.radius != radius || !listEquals(old.shadows, shadows);
}

/// Floats a [NavigationBar] above the content as a glass pill, inset from
/// the screen edges and lifted above the system gesture area.
///
/// Use as `Scaffold.bottomNavigationBar` with `extendBody: true`; the
/// Scaffold then reports the bar's height as bottom padding to the body,
/// which scrolling pages add to their own padding (`PageBody`).
class FloatingGlassBar extends StatelessWidget {
  const FloatingGlassBar({
    required this.child,
    this.inset = true,
    this.sheen = false,
    this.shape,
    this.raised,
    this.rise = 0,
    super.key,
  });

  /// The glass's outline instead of the rounded rectangle (the dock's
  /// [NotchedPillBorder]).
  final OutlinedBorder? shape;

  /// A widget centred on the bar's top edge, above the glass and outside
  /// its clip (the dock's raised Add button). It rises [rise] above the
  /// glass, and the bar is that much taller, so pages pad for it; taps
  /// beside it, above the glass, reach the page.
  final Widget? raised;
  final double rise;

  /// Normally a [NavigationBar]; its background is made transparent and
  /// its text/icon colours switched to the glass colours.
  final Widget child;

  /// False draws the bar without the screen-edge margins (previews).
  final bool inset;

  /// The glass's top-edge reflection ([GlassSurface.sheen]).
  final bool sheen;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final insets = MediaQuery.paddingOf(context);
    final base = NavigationBarTheme.of(context);
    final labelStyle = Theme.of(context).textTheme.labelMedium;
    return Padding(
      padding: !inset
          ? EdgeInsets.zero
          : EdgeInsets.fromLTRB(
              math.max(insets.left, Space.md),
              0,
              math.max(insets.right, Space.md),
              math.max(insets.bottom, Space.md),
            ),
      child: MediaQuery.removePadding(
        context: context,
        removeLeft: true,
        removeRight: true,
        removeBottom: true,
        child: _withRaised(
          GlassSurface(
            sheen: sheen,
            shape: shape,
            child: NavigationBarTheme(
              data: base.copyWith(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                height: Heights.navBar,
                labelTextStyle: WidgetStateProperty.resolveWith((s) {
                  final selected = s.contains(WidgetState.selected);
                  return labelStyle?.copyWith(
                    color: selected ? c.onGlass : c.onGlassSecondary,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  );
                }),
                iconTheme: WidgetStateProperty.resolveWith(
                  (s) => IconThemeData(
                    color: s.contains(WidgetState.selected)
                        ? c.onPrimaryContainer
                        : c.onGlassSecondary,
                  ),
                ),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  Widget _withRaised(Widget glass) {
    final above = raised;
    if (above == null) return glass;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: EdgeInsets.only(top: rise),
          child: glass,
        ),
        // Only the raised widget is hit above the glass; the rest of that
        // band is empty, so taps there reach the page.
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Center(heightFactor: 1, child: above),
        ),
      ],
    );
  }
}

/// A floating glass pill holding a few actions (e.g. the Add screen's
/// save bar). Prefer filled buttons and icon buttons on it.
class GlassToolbar extends StatelessWidget {
  const GlassToolbar({required this.children, this.expand = false, super.key});

  final List<Widget> children;

  /// True fills the available width (e.g. a bottom action bar).
  final bool expand;

  @override
  Widget build(BuildContext context) => GlassSurface(
    padding: const EdgeInsets.all(Space.sm),
    child: Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      spacing: Space.sm,
      children: children,
    ),
  );
}

/// What screen readers call the dimmed area around a sheet, which closes
/// it (Flutter's default is "Scrim"; found with TalkBack, M7.5).
const sheetBarrierLabel = 'Close';

/// Shows a modal bottom sheet in the Centsy style.
///
/// [glass] sheets (navigation, choices) are frosted; content sheets that
/// show amounts must stay opaque (`glass: false`, the default).
///
/// [useRootNavigator] shows it above the app shell (navigation and its
/// floating actions), for sheets whose own buttons sit near the bottom.
Future<T?> showCentsySheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool glass = false,
  bool isScrollControlled = false,
  bool useRootNavigator = false,
}) {
  if (!glass) {
    return showModalBottomSheet<T>(
      context: context,
      useRootNavigator: useRootNavigator,
      isScrollControlled: isScrollControlled,
      barrierLabel: sheetBarrierLabel,
      showDragHandle: true,
      builder: builder,
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    isScrollControlled: isScrollControlled,
    barrierLabel: sheetBarrierLabel,
    // The sheet's own Material is invisible; the glass draws everything,
    // including the drag handle, so the blur covers the whole sheet.
    backgroundColor: Colors.transparent,
    elevation: 0,
    showDragHandle: false,
    builder: (sheetContext) => GlassSurface(
      shadow: false,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.lg)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _DragHandle(),
          Flexible(child: builder(sheetContext)),
        ],
      ),
    ),
  );
}

class _DragHandle extends StatelessWidget {
  const _DragHandle();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Space.md),
    child: Center(
      child: Container(
        width: 32,
        height: 4,
        decoration: BoxDecoration(
          color: context.centsy.onGlassSecondary,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    ),
  );
}

/// A glass confirmation dialog: title, message and actions (rightmost is
/// the primary action). Show it with [showGlassDialog].
class GlassDialog extends StatelessWidget {
  const GlassDialog({
    required this.title,
    required this.actions,
    this.message,
    this.content,
    super.key,
  });

  final String title;
  final String? message;

  /// Extra content below [message].
  final Widget? content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return Dialog(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: title,
          child: GlassSurface(
            borderRadius: Radii.lgAll,
            padding: const EdgeInsets.fromLTRB(
              Space.xl,
              Space.xl,
              Space.xl,
              Space.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: t.titleLarge?.copyWith(color: c.onGlass),
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: Space.sm),
                  Text(
                    message!,
                    style: t.bodyMedium?.copyWith(color: c.onGlassSecondary),
                  ),
                ],
                if (content != null) ...[
                  const SizedBox(height: Space.lg),
                  content!,
                ],
                const SizedBox(height: Space.xl),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  children: actions,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows a [GlassDialog] (or any dialog) over a soft scrim.
Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) => showDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  barrierColor: context.centsy.glassShadow.withValues(alpha: 0.32),
  builder: builder,
);
