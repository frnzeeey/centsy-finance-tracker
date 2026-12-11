import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../brand/centsy_mark.dart';
import '../tokens.dart';
import 'category_icon.dart';
import 'glass.dart';

/// Teaches the first action when a list is empty (DESIGN_SYSTEM §7).
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.brand = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  /// Shows the brand mark (the two-tone C, 48 px) instead of [icon]: for
  /// a first-run "nothing yet" state, a welcome rather than a feature
  /// (redesign v2 §4, audit E17). Decorative; the title says it all.
  final bool brand;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    return _StatusMessage(
      icon: icon,
      glyph: brand
          ? ExcludeSemantics(
              child: CentsyMark(size: 48, inks: markInksFor(context)),
            )
          : null,
      iconColor: c.onPrimaryContainer,
      iconBackground: c.primaryContainer,
      title: title,
      message: message,
      action: action,
    );
  }
}

/// Something failed to load or save. Says what happened in plain words,
/// that the user's data is safe when it is, and offers a retry.
class ErrorState extends StatelessWidget {
  const ErrorState({
    required this.title,
    required this.message,
    this.onRetry,
    this.icon = Symbols.error_rounded,
    super.key,
  });

  final String title;
  final String message;

  /// Shows a "Try again" button when set.
  final VoidCallback? onRetry;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    return _StatusMessage(
      icon: icon,
      iconColor: c.error,
      iconBackground: tintContainer(c, c.error),
      title: title,
      message: message,
      // Announced when it appears (screen readers).
      liveRegion: true,
      action: onRetry == null
          ? null
          : OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Symbols.refresh_rounded),
              label: const Text('Try again'),
            ),
    );
  }
}

class _StatusMessage extends StatelessWidget {
  const _StatusMessage({
    required this.icon,
    this.glyph,
    required this.iconColor,
    required this.iconBackground,
    required this.title,
    required this.message,
    this.action,
    this.liveRegion = false,
  });

  /// Drawn in the disc instead of [icon] (the brand mark).
  final Widget? glyph;
  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String title;
  final String message;
  final Widget? action;
  final bool liveRegion;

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
              color: iconBackground,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: glyph ?? Icon(icon, size: IconSizes.xl, color: iconColor),
          ),
          const SizedBox(height: Space.lg),
          Semantics(
            liveRegion: liveRegion,
            child: Text(
              title,
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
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

/// Placeholder shapes shown while data loads. Wrap a layout of
/// [SkeletonBox]es (or use [SkeletonRows]); the whole group pulses gently,
/// or stays still when the platform asks for reduced motion. Screen readers
/// hear one "Loading" instead of the shapes.
class Skeleton extends StatefulWidget {
  const Skeleton({
    required this.child,
    this.animate = true,
    this.semanticLabel = 'Loading',
    super.key,
  });

  final Widget child;

  /// False for static previews (gallery, goldens).
  final bool animate;
  final String semanticLabel;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Motion.pulse,
    value: 1,
  );
  late final _opacity = Tween<double>(
    begin: 0.45,
    end: 1,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  void _sync() {
    final run = widget.animate && !MediaQuery.disableAnimationsOf(context);
    if (run && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!run) {
      _controller
        ..stop()
        ..value = 1;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Skeleton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel,
    excludeSemantics: true,
    child: FadeTransition(opacity: _opacity, child: widget.child),
  );
}

/// One placeholder shape. [widthFactor] sizes it relative to the available
/// width when [width] is not given.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({
    required this.height,
    this.width,
    this.widthFactor = 1,
    this.borderRadius,
    super.key,
  });

  final double height;
  final double? width;
  final double widthFactor;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.centsy.surfaceMuted,
        borderRadius: borderRadius ?? Radii.smAll,
      ),
    );
    if (width != null) return box;
    return FractionallySizedBox(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: widthFactor,
      child: box,
    );
  }
}

/// Placeholder rows shaped like transaction/account rows.
class SkeletonRows extends StatelessWidget {
  const SkeletonRows({this.count = 4, this.animate = true, super.key});

  final int count;
  final bool animate;

  @override
  Widget build(BuildContext context) => Skeleton(
    animate: animate,
    child: Column(
      children: [
        for (var i = 0; i < count; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Space.sm),
            child: Row(
              children: [
                SkeletonBox(width: 40, height: 40, borderRadius: Radii.mdAll),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(height: 14, widthFactor: i.isEven ? .6 : .45),
                      const SizedBox(height: 6),
                      const SkeletonBox(height: 10, widthFactor: .35),
                    ],
                  ),
                ),
                const SizedBox(width: Space.md),
                const SkeletonBox(width: 72, height: 14),
              ],
            ),
          ),
      ],
    ),
  );
}

/// What a toast is about; sets its icon and icon colour.
enum ToastTone { info, success, problem }

/// The glass card a toast shows (also used directly in the gallery).
class ToastCard extends StatelessWidget {
  const ToastCard({
    required this.message,
    this.tone = ToastTone.info,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String message;
  final ToastTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final (icon, color) = switch (tone) {
      ToastTone.info => (Symbols.info_rounded, c.onGlassSecondary),
      ToastTone.success => (Symbols.check_circle_rounded, c.success),
      ToastTone.problem => (Symbols.error_rounded, c.error),
    };
    return GlassSurface(
      padding: EdgeInsetsDirectional.fromSTEB(
        Space.lg,
        Space.md,
        actionLabel == null ? Space.lg : Space.sm,
        Space.md,
      ),
      child: Row(
        children: [
          Icon(icon, size: IconSizes.md, color: color),
          const SizedBox(width: Space.md),
          Expanded(
            child: Text(
              message,
              style: t.bodyMedium?.copyWith(color: c.onGlass),
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: c.onGlass,
                textStyle: t.labelLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

/// Shows a short glass toast above the navigation (replacing any current
/// one). Announced to screen readers; disappears after a few seconds.
void showToast(
  BuildContext context,
  String message, {
  ToastTone tone = ToastTone.info,
  String? actionLabel,
  VoidCallback? onAction,
}) => showToastWith(
  ScaffoldMessenger.of(context),
  message,
  tone: tone,
  actionLabel: actionLabel,
  onAction: onAction,
);

/// [showToast] on a messenger captured earlier, for feedback after the
/// widget that asked has gone (e.g. a sheet closed before deleting).
void showToastWith(
  ScaffoldMessengerState messenger,
  String message, {
  ToastTone tone = ToastTone.info,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        padding: EdgeInsets.zero,
        behavior: SnackBarBehavior.floating,
        // The action is drawn in the card, not a SnackBarAction, so Flutter
        // would time it out: with a screen reader on, the toast stays until
        // it is used, dismissed or replaced, as an action needs (M7.5: with
        // TalkBack, Undo went before it could be reached).
        persist:
            actionLabel != null &&
            MediaQuery.accessibleNavigationOf(messenger.context),
        // The glass card draws its own shape and shadow.
        shape: RoundedRectangleBorder(borderRadius: Radii.xlAll),
        clipBehavior: Clip.none,
        content: ToastCard(
          message: message,
          tone: tone,
          actionLabel: actionLabel,
          onAction: onAction == null
              ? null
              : () {
                  messenger.hideCurrentSnackBar();
                  onAction();
                },
        ),
      ),
    );
}
