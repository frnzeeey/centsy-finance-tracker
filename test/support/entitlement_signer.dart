import 'dart:async';
import 'dart:convert';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_api.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_token.dart';
import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

String _b64(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

int _seconds(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;

/// Makes entitlement tokens the way the `entitlement` Edge Function does
/// (supabase/functions/entitlement), with a test key.
final class TestSigner {
  TestSigner._(this.kid, this._pair, this.publicKey);

  /// A signer whose key comes from [seed] (the same seed, the same key).
  static Future<TestSigner> create({String kid = 'test', int seed = 7}) async {
    final pair = await DartEd25519().newKeyPairFromSeed(
      List<int>.filled(32, seed),
    );
    final public = await pair.extractPublicKey();
    return TestSigner._(kid, pair, public.bytes);
  }

  final String kid;
  final SimpleKeyPair _pair;
  final List<int> publicKey;

  /// The keys a build trusting this signer has.
  EntitlementKeys get keys => EntitlementKeys({kid: publicKey});

  /// `kid:key`, as the build setting takes it.
  String get keySetting => '$kid:${_b64(publicKey)}';

  /// [payload] signed as is.
  Future<String> sign(Map<String, Object?> payload) async {
    final body = _b64(utf8.encode(jsonEncode(payload)));
    final signature = await DartEd25519().sign(
      ascii.encode(body),
      keyPair: _pair,
    );
    return '$body.${_b64(signature.bytes)}';
  }

  /// The payload the server makes for [sub] at [iat].
  Map<String, Object?> claims({
    required String sub,
    required DateTime iat,
    List<(String, DateTime?)> tiers = const [],
    Duration refreshIn = const Duration(days: 1),
  }) => {
    'v': 1,
    'sub': sub,
    'iat': _seconds(iat),
    'refresh_after': _seconds(iat.add(refreshIn)),
    'tiers': [
      for (final (tier, until) in tiers)
        {'tier': tier, 'until': until == null ? null : _seconds(until)},
    ],
    'kid': kid,
    'typ': 'centsy.entitlement',
  };

  Future<String> token({
    required String sub,
    required DateTime iat,
    List<(String, DateTime?)> tiers = const [],
    Duration refreshIn = const Duration(days: 1),
  }) => sign(claims(sub: sub, iat: iat, tiers: tiers, refreshIn: refreshIn));
}

/// The verification server without a network: answers tokens from
/// [signer] for [userId] with the [tiers] set now, at [clock]'s time.
/// [problem] makes the next calls fail; [gate] holds them until it
/// completes; [answer] replaces the token when set.
final class FakeEntitlementApi implements EntitlementApi {
  FakeEntitlementApi(
    this.signer, {
    required this.clock,
    this.userId = 'user-1',
  });

  final TestSigner signer;
  final Clock clock;
  String userId;
  List<(String, DateTime?)> tiers = const [];
  EntitlementProblem? problem;
  Completer<void>? gate;
  String? answer;
  var calls = 0;

  @override
  Future<String> fetchToken() async {
    calls++;
    await gate?.future;
    if (problem case final p?) throw EntitlementFailure(p);
    return answer ??
        await signer.token(
          sub: userId,
          iat: DateTime.fromMillisecondsSinceEpoch(
            clock.nowMillis(),
            isUtc: true,
          ),
          tiers: tiers,
        );
  }
}
