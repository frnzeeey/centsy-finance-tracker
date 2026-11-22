import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// The app lock PIN, stored only as a salted PBKDF2-HMAC-SHA256 hash
/// (ADR-036): `pbkdf2-sha256$<iterations>$<salt>$<hash>`, base64.
///
/// A 4 to 8 digit PIN has little entropy, so the hash alone would not
/// stop someone holding it; it is kept in platform secure storage, and
/// wrong guesses on screen are slowed by waits (AppLockNotifier). The hash
/// means the PIN itself is never written anywhere.
abstract final class PinHash {
  static const minLength = 4;
  static const maxLength = 8;

  /// About a tenth of a second on a mid-range phone, off the UI isolate.
  static const defaultIterations = 120000;

  static const _scheme = 'pbkdf2-sha256';
  static const _saltBytes = 16;
  static const _hashBytes = 32;

  static final _digits = RegExp(r'^[0-9]+$');

  /// Whether [pin] is 4 to 8 digits.
  static bool isValid(String pin) =>
      pin.length >= minLength &&
      pin.length <= maxLength &&
      _digits.hasMatch(pin);

  /// A new stored record for [pin], with a fresh random salt.
  static Future<String> create(
    String pin, {
    int iterations = defaultIterations,
    Random? random,
  }) async {
    if (!isValid(pin)) throw ArgumentError('a PIN is 4 to 8 digits');
    final rng = random ?? Random.secure();
    final salt = Uint8List.fromList([
      for (var i = 0; i < _saltBytes; i++) rng.nextInt(256),
    ]);
    final hash = await _derive(pin, salt, iterations);
    return [
      _scheme,
      '$iterations',
      base64.encode(salt),
      base64.encode(hash),
    ].join(r'$');
  }

  /// Whether [pin] matches [record]. False for a damaged record.
  static Future<bool> verify(String pin, String record) async {
    final parts = record.split(r'$');
    if (parts.length != 4 || parts[0] != _scheme) return false;
    final iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations < 1) return false;
    final List<int> salt;
    final List<int> expected;
    try {
      salt = base64.decode(parts[2]);
      expected = base64.decode(parts[3]);
    } on FormatException {
      return false;
    }
    final actual = await _derive(pin, salt, iterations);
    return _equal(actual, expected);
  }

  static Future<List<int>> _derive(
    String pin,
    List<int> salt,
    int iterations,
  ) => iterations < 1000
      ? Future.value(pbkdf2(utf8.encode(pin), salt, iterations, _hashBytes))
      : Isolate.run(
          () => pbkdf2(utf8.encode(pin), salt, iterations, _hashBytes),
        );

  /// Compares without stopping at the first difference.
  static bool _equal(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}

/// PBKDF2 with HMAC-SHA256 (RFC 8018 §5.2), [length] bytes.
List<int> pbkdf2(
  List<int> password,
  List<int> salt,
  int iterations,
  int length,
) {
  final hmac = Hmac(sha256, password);
  final out = <int>[];
  for (var block = 1; out.length < length; block++) {
    var u = hmac.convert([
      ...salt,
      (block >> 24) & 0xff,
      (block >> 16) & 0xff,
      (block >> 8) & 0xff,
      block & 0xff,
    ]).bytes;
    final t = List<int>.of(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < t.length; j++) {
        t[j] ^= u[j];
      }
    }
    out.addAll(t);
  }
  return out.sublist(0, length);
}
