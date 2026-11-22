import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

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

/// RFC 9562 UUID version 5: SHA-1 of a namespace UUID and a name. The same
/// inputs always give the same id, on any device (ADR-008). Used for
/// recurring occurrences: `uuidV5(templateId, '2026-12-01')`.
String uuidV5(String namespace, String name) {
  final hex = namespace.replaceAll('-', '');
  if (namespace.length != 36 || !RegExp(r'^[0-9a-fA-F]{32}$').hasMatch(hex)) {
    throw ArgumentError.value(namespace, 'namespace', 'Not a UUID');
  }
  final bytes = sha1
      .convert([
        for (var i = 0; i < 32; i += 2)
          int.parse(hex.substring(i, i + 2), radix: 16),
        ...utf8.encode(name),
      ])
      .bytes
      .sublist(0, 16);
  bytes[6] = 0x50 | (bytes[6] & 0x0f); // version 5
  bytes[8] = 0x80 | (bytes[8] & 0x3f); // variant 10
  final out = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${out.substring(0, 8)}-${out.substring(8, 12)}-'
      '${out.substring(12, 16)}-${out.substring(16, 20)}-${out.substring(20)}';
}
