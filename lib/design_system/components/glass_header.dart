import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../tokens.dart';
import 'glass.dart';

/// Says whether a blur already covers part of the screen below it
/// (redesign v2 §5: at most one `BackdropFilter` on screen at a time).
///
/// The phone shell sets it around its pages because its floating glass
/// navigation bar always blurs; a [GlassHeader] below it is then opaque.
class BlurBudget extends InheritedWidget {
  const BlurBudget({required this.spent, required super.child, super.key});

  /// True when something on screen already blurs.
  final bool spent;

  /// True when a blur below [context] would be a second one on screen.
  static bool spentOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BlurBudget>()?.spent ?? false;

  @override
  bool updateShouldNotify(BlurBudget oldWidget) => spent != oldWidget.spent;
}

/// A long screen's header (redesign v2 D5): a large page title on the
/// canvas that collapses into the toolbar as the page scrolls, and a
/// pinned [bottom] (a search field) that stays in reach.
///
/// It is a sliver, the first one of a `CustomScrollView`. The header is
/// clear while nothing is under it; once content scrolls beneath, it
/// turns to glass: blur, tint and a hairline edge. Glass is for the
/// controls on it, never behind figures: the page's amounts scroll under
/// it, they are not placed on it.
///
/// Without a blur the tint alone lets rows show through as ghost text
/// behind the title, so where it cannot blur (the [BlurBudget] is spent,
/// as on phones under the glass nav bar, or Reduce transparency / high
/// contrast is on) it is the opaque canvas with the hairline instead.
///
/// The large title is decoration for sighted users; screen readers hear
/// the toolbar title once, as the page's name.
class GlassHeader extends StatelessWidget {
  const GlassHeader({
    required this.title,
    this.bottom,
    this.actions,
    this.titleSpacing = Space.lg,
    super.key,
  });

  final String title;

  /// Stays pinned under the toolbar (e.g. a search field). Its preferred
  /// height must allow for the text size.
  final PreferredSizeWidget? bottom;
  final List<Widget>? actions;

  /// Space before both titles; the page's side padding, so they line up
  /// with its content.
  final double titleSpacing;

  /// The large title's line (headlineLarge, 36 px at 100 % text) and the
  /// space under it, at the current text size.
  static double largeTitleExtent(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(36) + Space.md;

  @override
  Widget build(BuildContext context) {
    final bottomHeight = bottom?.preferredSize.height ?? 0;
    return SliverAppBar(
      pinned: true,
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleSpacing: titleSpacing,
      expandedHeight: kToolbarHeight + largeTitleExtent(context) + bottomHeight,
      title: _CollapsedTitle(title),
      actions: actions,
      flexibleSpace: _HeaderSpace(
        title: title,
        titleSpacing: titleSpacing,
        bottomHeight: bottomHeight,
      ),
      bottom: bottom,
    );
  }
}

/// How far the header has collapsed: 0 fully open, 1 down to the toolbar.
/// Also whether content is scrolling beneath it.
({double t, bool under}) _progress(BuildContext context) {
  final s = context
      .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
  if (s == null) return (t: 1, under: false);
  final range = s.maxExtent - s.minExtent;
  final t = range <= 0
      ? 1.0
      : ((s.maxExtent - s.currentExtent) / range).clamp(0.0, 1.0);
  return (t: t, under: s.isScrolledUnder ?? false);
}

/// The toolbar's title: appears as the large title is scrolled away.
/// Always in the semantics tree, so the page is named exactly once.
class _CollapsedTitle extends StatelessWidget {
  const _CollapsedTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    final (:t, :under) = _progress(context);
    final c = context.centsy;
    return Opacity(
      opacity: ((t - 0.6) / 0.4).clamp(0.0, 1.0),
      alwaysIncludeSemantics: true,
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: under && _blurs(context) ? c.onGlass : c.textPrimary,
        ),
      ),
    );
  }
}

class _HeaderSpace extends StatelessWidget {
  const _HeaderSpace({
    required this.title,
    required this.titleSpacing,
    required this.bottomHeight,
  });

  final String title;
  final double titleSpacing;
  final double bottomHeight;

  @override
  Widget build(BuildContext context) {
    final (:t, :under) = _progress(context);
    final top = MediaQuery.paddingOf(context).top + kToolbarHeight;
    final style = Theme.of(context).textTheme.headlineLarge;
    return Stack(
      fit: StackFit.expand,
      children: [
        _HeaderBackdrop(visible: under),
        // Between the toolbar and the pinned bottom; shrinks to nothing
        // (and is clipped) as the header collapses.
        Positioned(
          top: top,
          bottom: bottomHeight,
          left: titleSpacing,
          right: titleSpacing,
          child: ClipRect(
            child: ExcludeSemantics(
              child: Opacity(
                opacity: (1 - t * 1.6).clamp(0.0, 1.0),
                child: OverflowBox(
                  alignment: AlignmentDirectional.bottomStart,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: Space.md),
                    child: Text(
                      title,
                      style: style,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// True when the header may blur, so its fill is glass rather than canvas.
bool _blurs(BuildContext context) =>
    !GlassScope.reduceTransparencyOf(context) && !BlurBudget.spentOf(context);

/// Behind the collapsed header, once content is beneath: blur, glass tint
/// and a hairline; or, where it may not blur, the opaque canvas and the
/// hairline. Clear while nothing is beneath.
class _HeaderBackdrop extends StatelessWidget {
  const _HeaderBackdrop({required this.visible});
  final bool visible;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    final c = context.centsy;
    final glass = _blurs(context);
    final fill = DecoratedBox(
      decoration: BoxDecoration(
        color: glass ? c.glassFill : c.background,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
    );
    if (!glass) return fill;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: Glass.blurSigma,
          sigmaY: Glass.blurSigma,
        ),
        child: fill,
      ),
    );
  }
}
