import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Motion components (docs/DESIGN_SYSTEM.md §17). Every animation here is
/// at most 300 ms and becomes instant when the platform asks for reduced
/// motion (`MediaQuery.disableAnimations`).

/// Page transitions on every platform: the new page fades in while rising
/// a few pixels; going back is faster. Replaces Material's 450 ms default.
class CentsyPageTransitionsBuilder extends PageTransitionsBuilder {
  const CentsyPageTransitionsBuilder();

  @override
  Duration get transitionDuration => Motion.page;

  @override
  Duration get reverseTransitionDuration => Motion.exit;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Motion.curve,
      reverseCurve: Motion.exitCurve,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.02),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

/// Fades and lifts [child] in once when it first appears. [order] staggers
/// siblings by 40 ms (at most two steps), so the last one still finishes
/// within 300 ms.
class Entrance extends StatefulWidget {
  const Entrance({required this.child, this.order = 0, super.key});

  final Widget child;
  final int order;

  static const stagger = Duration(milliseconds: 40);
  static const maxSteps = 2;

  /// Total time for an element at [order], delay included.
  static Duration durationFor(int order) =>
      Motion.enter + stagger * order.clamp(0, maxSteps);

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Entrance.durationFor(widget.order),
  );
  late final Animation<double> _curved = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      (Entrance.durationFor(widget.order) - Motion.enter).inMicroseconds /
          Entrance.durationFor(widget.order).inMicroseconds,
      1,
      curve: Motion.curve,
    ),
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _curved,
    child: SlideTransition(
      position: Tween(
        begin: const Offset(0, 0.03),
        end: Offset.zero,
      ).animate(_curved),
      child: widget.child,
    ),
  );
}
