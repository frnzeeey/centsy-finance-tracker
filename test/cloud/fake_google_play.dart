import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// A stand-in for Google's OAuth token endpoint and the Play Developer
/// API's purchase calls (M6.3, ADR-057), for the live tests: the local
/// billing functions reach it at host.docker.internal on [port], as
/// `dart run tool/entitlement_dev_key.dart` set them up.
///
/// It checks the functions sign in like Google wants (a JWT bearer
/// assertion signed with RS256, the androidpublisher scope) and answer
/// purchases from [subscriptions] and [products] by token.
///
/// It also stands in for Google's OIDC key list (M7.6, ADR-067): it
/// publishes a throwaway RSA key at /oauth2/v3/certs and signs Pub/Sub push
/// tokens with it ([pushToken]), or with a key it does not publish, to
/// stand for a forger. The keys are made with openssl (Git Bash has it).
final class FakeGooglePlay {
  FakeGooglePlay._(this._server, this._keys);

  static const port = 54390;
  static const package = 'com.frnz.centsy';
  static const _access = 'fake-google-access';

  /// The push identity tool/entitlement_dev_key.dart gives the local
  /// functions.
  static const pushAccount = 'rtdn-push@centsy-local.iam.gserviceaccount.com';
  static const pushAudience = 'centsy-local-rtdn';

  static Future<FakeGooglePlay> start() async {
    final keys = await Directory.systemTemp.createTemp('centsy-fake-google');
    for (final name in ['google', 'forger']) {
      _openssl([
        'genpkey',
        '-algorithm',
        'RSA',
        '-pkeyopt',
        'rsa_keygen_bits:2048',
        '-out',
        '${keys.path}/$name.pem',
      ]);
    }
    final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    final play = FakeGooglePlay._(server, keys);
    server.listen(play._handle);
    return play;
  }

  final HttpServer _server;
  final Directory _keys;

  /// A new key id each start, as Google never reuses one: the function's
  /// cached key list from an earlier run must not match.
  final _kid = 'fake-google-${DateTime.now().microsecondsSinceEpoch}';

  /// subscriptionsv2 answers by purchase token.
  final subscriptions = <String, Map<String, Object?>>{};

  /// products.get answers by purchase token.
  final products = <String, Map<String, Object?>>{};

  /// Acknowledged tokens, in order.
  final acknowledged = <String>[];

  /// Sign-ins the functions made.
  int signIns = 0;

  Future<void> close() async {
    await _server.close(force: true);
    await _keys.delete(recursive: true);
  }

  /// A Pub/Sub push token as Google signs it: RS256 with the published key,
  /// for [audience] on behalf of [email], valid until [expires]. [forged]
  /// signs with a key Google does not publish; [kid] names another key.
  String pushToken({
    String audience = pushAudience,
    String email = pushAccount,
    bool emailVerified = true,
    String issuer = 'https://accounts.google.com',
    Duration expires = const Duration(hours: 1),
    bool forged = false,
    String? kid,
  }) {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    String part(Object value) =>
        base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    final header = part({'alg': 'RS256', 'kid': kid ?? _kid, 'typ': 'JWT'});
    final claims = part({
      'iss': issuer,
      'aud': audience,
      'email': email,
      'email_verified': emailVerified,
      'sub': '1234567890',
      'iat': now,
      'exp': now + expires.inSeconds,
    });
    final signed = '$header.$claims';
    final input = File('${_keys.path}/input')..writeAsStringSync(signed);
    _openssl([
      'dgst',
      '-sha256',
      '-sign',
      '${_keys.path}/${forged ? 'forger' : 'google'}.pem',
      '-out',
      '${_keys.path}/signature',
      input.path,
    ]);
    final signature = File('${_keys.path}/signature').readAsBytesSync();
    return '$signed.${base64Url.encode(signature).replaceAll('=', '')}';
  }

  /// The published key as a JWK.
  Map<String, Object?> _jwk() {
    final modulus = _openssl([
      'rsa',
      '-in',
      '${_keys.path}/google.pem',
      '-noout',
      '-modulus',
    ]).trim().split('=').last;
    final bytes = [
      for (var i = 0; i < modulus.length; i += 2)
        int.parse(modulus.substring(i, i + 2), radix: 16),
    ];
    return {
      'kty': 'RSA',
      'alg': 'RS256',
      'use': 'sig',
      'kid': _kid,
      'n': base64Url.encode(bytes).replaceAll('=', ''),
      'e': 'AQAB',
    };
  }

  static String _openssl(List<String> args) {
    final result = Process.runSync('openssl', args);
    if (result.exitCode != 0) {
      throw StateError('openssl ${args.first} failed: ${result.stderr}');
    }
    return result.stdout as String;
  }

  /// A subscription in [state] (`ACTIVE`, `CANCELED`, `IN_GRACE_PERIOD`,
  /// `ON_HOLD`, `EXPIRED`, `PENDING`, …) ending at [expiry]. [linked] is the
  /// purchase it replaces (a switch between monthly and yearly).
  void subscription(
    String token, {
    String product = 'centsy_pro_monthly',
    String state = 'ACTIVE',
    required DateTime expiry,
    String? accountRef,
    bool acknowledgedAlready = false,
    String? linked,
  }) => subscriptions[token] = {
    'kind': 'androidpublisher#subscriptionPurchaseV2',
    'subscriptionState': 'SUBSCRIPTION_STATE_$state',
    'acknowledgementState': acknowledgedAlready
        ? 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED'
        : 'ACKNOWLEDGEMENT_STATE_PENDING',
    'lineItems': [
      {'productId': product, 'expiryTime': expiry.toUtc().toIso8601String()},
    ],
    if (accountRef != null)
      'externalAccountIdentifiers': {'obfuscatedExternalAccountId': accountRef},
    'linkedPurchaseToken': ?linked,
  };

  /// A one-time product: purchaseState 0 bought, 1 canceled, 2 pending.
  void product(String token, {int purchaseState = 0, String? accountRef}) =>
      products[token] = {
        'kind': 'androidpublisher#productPurchase',
        'purchaseState': purchaseState,
        'acknowledgementState': 0,
        'obfuscatedExternalAccountId': ?accountRef,
      };

  Future<void> _handle(HttpRequest request) async {
    final path = request.uri.path;
    try {
      if (path == '/token' && request.method == 'POST') {
        final form = Uri.splitQueryString(
          await utf8.decoder.bind(request).join(),
        );
        final parts = (form['assertion'] ?? '').split('.');
        final header = parts.length == 3 ? _json(parts[0]) : null;
        final claims = parts.length == 3 ? _json(parts[1]) : null;
        if (form['grant_type'] !=
                'urn:ietf:params:oauth:grant-type:jwt-bearer' ||
            header?['alg'] != 'RS256' ||
            claims?['scope'] !=
                'https://www.googleapis.com/auth/androidpublisher' ||
            parts[2].length < 300) {
          return _send(request, 400, {'error': 'invalid_grant'});
        }
        signIns++;
        return _send(request, 200, {
          'access_token': _access,
          'expires_in': 3600,
        });
      }
      if (path == '/oauth2/v3/certs' && request.method == 'GET') {
        return _send(request, 200, {
          'keys': [_jwk()],
        });
      }
      if (request.headers.value('authorization') != 'Bearer $_access') {
        return _send(request, 401, {'error': 'unauthenticated'});
      }
      const base = '/androidpublisher/v3/applications/$package/purchases/';
      if (!path.startsWith(base)) return _send(request, 404, {});
      final rest = request.uri.pathSegments.skip(5).toList();
      // subscriptionsv2/tokens/{t} | products/{p}/tokens/{t}[:acknowledge]
      // | subscriptions/{s}/tokens/{t}:acknowledge
      final last = rest.last;
      final ack = last.endsWith(':acknowledge');
      final token = ack ? last.substring(0, last.length - 12) : last;
      if (ack && request.method == 'POST') {
        final known = rest.first == 'products'
            ? products[token]
            : subscriptions[token];
        if (known == null) return _send(request, 404, {});
        acknowledged.add(token);
        known['acknowledgementState'] = rest.first == 'products'
            ? 1
            : 'ACKNOWLEDGEMENT_STATE_ACKNOWLEDGED';
        return _send(request, 200, null);
      }
      final found = switch (rest.first) {
        'subscriptionsv2' => subscriptions[token],
        'products' => products[token],
        _ => null,
      };
      if (found == null) return _send(request, 404, {'error': 'not found'});
      return _send(request, 200, found);
    } on Object catch (e) {
      return _send(request, 500, {'error': '$e'});
    }
  }

  static Map<String, Object?>? _json(String part) {
    try {
      return jsonDecode(
            utf8.decode(base64Url.decode(base64Url.normalize(part))),
          )
          as Map<String, Object?>;
    } on Object {
      return null;
    }
  }

  static Future<void> _send(HttpRequest r, int status, Object? body) async {
    r.response.statusCode = status;
    r.response.headers.contentType = ContentType.json;
    if (body != null) r.response.write(jsonEncode(body));
    await r.response.close();
  }
}
