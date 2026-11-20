import 'dart:math';

import '../time/clock.dart';

/// Generates record identifiers.
abstract interface class IdGenerator {
  String newId();
}

/// RFC 9562 UUID version 7: 48-bit Unix epoch milliseconds, then random
/// bits. Globally unique without coordination (offline-safe for sync) and
/// roughly time-ordered, which keeps B-tree inserts local (ADR-008).
///
/// Layout: `unix_ts_ms(48) | ver=7(4) | rand_a(12) | var=10(2) | rand_b(62)`.
final class UuidV7Generator implements IdGenerator {
  UuidV7Generator({this.clock = const SystemClock(), Random? random})
    : _random = random ?? Random.secure();

  final Clock clock;
  final Random _random;

  @override
  String newId() {
    final ms = clock.nowMillis();
    if (ms < 0 || ms >= (1 << 48)) {
      throw StateError('Clock out of UUIDv7 range: $ms');
    }
    final bytes = List<int>.filled(16, 0);
    for (var i = 0; i < 6; i++) {
      bytes[i] = (ms >> (8 * (5 - i))) & 0xff;
    }
    for (var i = 6; i < 16; i++) {
      bytes[i] = _random.nextInt(256);
    }
    bytes[6] = 0x70 | (bytes[6] & 0x0f); // version 7
    bytes[8] = 0x80 | (bytes[8] & 0x3f); // variant 10

    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  /// Extracts the embedded timestamp (ms) from a v7 UUID.
  static int timestampOf(String uuid) =>
      int.parse(uuid.replaceAll('-', '').substring(0, 12), radix: 16);
}
