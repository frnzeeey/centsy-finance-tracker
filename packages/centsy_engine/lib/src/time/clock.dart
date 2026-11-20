/// Source of the current time. Injected everywhere so tests control time.
abstract interface class Clock {
  /// Current UTC time in epoch milliseconds.
  int nowMillis();
}

final class SystemClock implements Clock {
  const SystemClock();
  @override
  int nowMillis() => DateTime.now().toUtc().millisecondsSinceEpoch;
}

/// Manually controlled clock for tests.
final class FixedClock implements Clock {
  FixedClock(this.millis);
  int millis;

  void advance(Duration d) => millis += d.inMilliseconds;

  @override
  int nowMillis() => millis;
}
