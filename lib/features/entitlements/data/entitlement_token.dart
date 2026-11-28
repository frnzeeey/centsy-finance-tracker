import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:flutter/foundation.dart';

import '../entitlement_service.dart' show Tier;

/// The public keys the app trusts entitlement tokens from, by key id
/// (ADR-056). Built in, never downloaded: whoever could change them could
/// make their own Pro.
///
/// They come from the build like the backend (BackendConfig):
///
/// ```text
/// --dart-define=CENTSY_ENTITLEMENT_KEYS=<kid>:<base64url key>[,<kid>:<key>]
/// ```
///
/// More than one lets a new key be built in before the server signs with
/// it. Without any, no token is trusted and the plan is Free.
@immutable
final class EntitlementKeys {
  const EntitlementKeys(this.keys);

  /// Key id → the 32-byte Ed25519 public key.
  final Map<String, List<int>> keys;

  static const none = EntitlementKeys({});

  bool get isEmpty => keys.isEmpty;

  static EntitlementKeys fromEnvironment() =>
      parse(const String.fromEnvironment('CENTSY_ENTITLEMENT_KEYS'));

  /// `kid:key` pairs separated by commas; entries that are not a key id
  /// and a 32-byte base64url key are left out.
  static EntitlementKeys parse(String text) {
    final keys = <String, List<int>>{};
    for (final entry in text.split(',')) {
      final at = entry.indexOf(':');
      if (at <= 0) continue;
      final kid = entry.substring(0, at).trim();
      final bytes = _decode(entry.substring(at + 1).trim());
      if (kid.isNotEmpty && bytes != null && bytes.length == 32) {
        keys[kid] = bytes;
      }
    }
    return EntitlementKeys(Map.unmodifiable(keys));
  }
}

/// Why a token was not trusted.
enum TokenProblem {
  /// Not two base64url parts, or not the expected JSON.
  malformed,

  /// Signed with a key this build does not have.
  unknownKey,

  /// The signature does not match.
  badSignature,

  /// Made for another account than the signed-in one.
  otherUser,
}

final class TokenRejected implements Exception {
  const TokenRejected(this.problem);
  final TokenProblem problem;

  @override
  String toString() => 'TokenRejected(${problem.name})';
}

/// One plan in a token, trusted offline until [until] (forever when null).
typedef TierGrant = ({Tier tier, DateTime? until});

/// What a verified token says (ADR-056): the account it is for, when it
/// was made, when to ask again, and the plans it grants.
@immutable
final class EntitlementGrant {
  const EntitlementGrant({
    required this.token,
    required this.userId,
    required this.issuedAt,
    required this.refreshAfter,
    required this.tiers,
  });

  /// The token as signed, for the cache.
  final String token;
  final String userId;
  final DateTime issuedAt;
  final DateTime refreshAfter;

  /// Empty for Free.
  final List<TierGrant> tiers;

  /// The best plan still trusted at [now]: Pro over lifetime over Free.
  /// A subscription past its offline grace no longer counts, and lifetime
  /// takes over when the account has both.
  Tier tierAt(DateTime now) {
    var best = Tier.free;
    for (final g in tiers) {
      final valid = g.until == null || now.isBefore(g.until!);
      if (valid && g.tier.index > best.index) best = g.tier;
    }
    return best;
  }

  /// When [tier] stops being trusted offline (null: never, or not held).
  DateTime? until(Tier tier) =>
      tiers.where((g) => g.tier == tier).map((g) => g.until).firstOrNull;

  /// Whether it is time to ask the server again.
  bool refreshDue(DateTime now) => !now.isBefore(refreshAfter);

  /// Whether it grants anything at all (a paid plan, even an ended one).
  bool get paid => tiers.isNotEmpty;
}

/// Checks [token]'s signature against [keys] and that it is for [userId],
/// and reads it. Throws [TokenRejected] otherwise. Tiers it does not know
/// (from a newer server) are left out.
Future<EntitlementGrant> verifyEntitlementToken(
  String token,
  EntitlementKeys keys, {
  required String userId,
}) async {
  final parts = token.split('.');
  if (parts.length != 2) throw const TokenRejected(TokenProblem.malformed);
  final payloadBytes = _decode(parts[0]);
  final signature = _decode(parts[1]);
  if (payloadBytes == null || signature == null || signature.length != 64) {
    throw const TokenRejected(TokenProblem.malformed);
  }
  final Map<String, Object?> payload;
  try {
    payload = jsonDecode(utf8.decode(payloadBytes)) as Map<String, Object?>;
  } on Object {
    throw const TokenRejected(TokenProblem.malformed);
  }
  final key = keys.keys[payload['kid']];
  if (key == null) throw const TokenRejected(TokenProblem.unknownKey);
  final good = await DartEd25519().verify(
    ascii.encode(parts[0]),
    signature: Signature(
      signature,
      publicKey: SimplePublicKey(key, type: KeyPairType.ed25519),
    ),
  );
  if (!good) throw const TokenRejected(TokenProblem.badSignature);

  // Signed by the server: its shape is still checked, never assumed.
  try {
    if (payload['typ'] != 'centsy.entitlement' || payload['v'] != 1) {
      throw const TokenRejected(TokenProblem.malformed);
    }
    if (payload['sub'] != userId) {
      throw const TokenRejected(TokenProblem.otherUser);
    }
    DateTime time(Object? seconds) => DateTime.fromMillisecondsSinceEpoch(
      (seconds! as int) * 1000,
      isUtc: true,
    );
    final tiers = <TierGrant>[];
    for (final t in payload['tiers']! as List<Object?>) {
      final map = t! as Map<String, Object?>;
      final tier = switch (map['tier']) {
        'pro' => Tier.pro,
        'lifetime' => Tier.lifetime,
        _ => null,
      };
      if (tier == null) continue;
      final until = map['until'];
      tiers.add((tier: tier, until: until == null ? null : time(until)));
    }
    return EntitlementGrant(
      token: token,
      userId: userId,
      issuedAt: time(payload['iat']),
      refreshAfter: time(payload['refresh_after']),
      tiers: List.unmodifiable(tiers),
    );
  } on TokenRejected {
    rethrow;
  } on Object {
    throw const TokenRejected(TokenProblem.malformed);
  }
}

/// base64url with or without padding, or null.
List<int>? _decode(String text) {
  try {
    return base64Url.decode(base64Url.normalize(text));
  } on FormatException {
    return null;
  }
}
