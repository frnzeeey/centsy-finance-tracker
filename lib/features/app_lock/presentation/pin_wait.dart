import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/app_lock.dart';

/// What to say after a PIN was checked.
String pinCheckMessage(PinCheck check) => switch (check) {
  PinAccepted() => '',
  PinRejected(:final triesLeft) =>
    triesLeft > 2
        ? 'Wrong PIN. Try again.'
        : 'Wrong PIN. $triesLeft ${triesLeft == 1 ? 'try' : 'tries'} left '
              'before a short wait.',
  PinWait(:final remaining) => waitMessage(remaining),
};

/// "Too many wrong PINs. Try again in 30 seconds."
String waitMessage(Duration remaining) {
  final seconds = (remaining.inMilliseconds / 1000).ceil();
  final when = seconds < 60
      ? '$seconds ${seconds == 1 ? 'second' : 'seconds'}'
      : '${(seconds / 60).ceil()} minutes';
  return 'Too many wrong PINs. Try again in $when.';
}

/// Counts down a wait after too many wrong PINs, once a second, on a
/// screen asking for the PIN. [waiting] is true meanwhile.
mixin PinWaitCountdown<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  Timer? _timer;
  Duration _remaining = Duration.zero;

  bool get waiting => _remaining > Duration.zero;

  /// The wait message while waiting.
  String? get waitText => waiting ? waitMessage(_remaining) : null;

  /// Starts counting if a wait is on (call after a check, and on start).
  void syncWait() {
    _remaining = ref.read(appLockProvider.notifier).remainingWait();
    _timer?.cancel();
    if (!waiting) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _remaining = ref.read(appLockProvider.notifier).remainingWait();
      });
      if (!waiting) {
        _timer?.cancel();
        onWaitOver();
      }
    });
  }

  /// Called when a wait ends.
  void onWaitOver() {}

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
