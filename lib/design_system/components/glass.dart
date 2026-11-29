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
    this.padding,
    this.shadow = true,
    this.sheen = false,
    super.key,
  });

  final Widget child;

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

    Widget content = DecoratedBox(
      decoration: BoxDecoration(
        color: reduced ? c.surface : c.glassFill,
        borderRadius: radius,
        border: Border.all(
          color: reduced ? c.border : c.glassBorder,
          width: Glass.borderWidth,
        ),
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
    content = ClipRRect(borderRadius: radius, child: content);
    if (!shadow) return content;
    return CustomPaint(
      painter: _OutsetShadowPainter(radius, Shadows.floating(c)),
      child: content,
    );
  }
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
    super.key,
  });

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
        child: GlassSurface(
          sheen: sheen,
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
      showDragHandle: true,
      builder: builder,
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    isScrollControlled: isScrollControlled,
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
