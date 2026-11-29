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
final class FakeGooglePlay {
  FakeGooglePlay._(this._server);

  static const port = 54390;
  static const package = 'app.centsy';
  static const _access = 'fake-google-access';

  static Future<FakeGooglePlay> start() async {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    final play = FakeGooglePlay._(server);
    server.listen(play._handle);
    return play;
  }

  final HttpServer _server;

  /// subscriptionsv2 answers by purchase token.
  final subscriptions = <String, Map<String, Object?>>{};

  /// products.get answers by purchase token.
  final products = <String, Map<String, Object?>>{};

  /// Acknowledged tokens, in order.
  final acknowledged = <String>[];

  /// Sign-ins the functions made.
  int signIns = 0;

  Future<void> close() => _server.close(force: true);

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

/// The local notification secret, read from supabase/functions/.env
/// (never printed).
String rtdnSecret() => File('supabase/functions/.env')
    .readAsLinesSync()
    .firstWhere((l) => l.startsWith('CENTSY_PLAY_RTDN_SECRET='))
    .substring('CENTSY_PLAY_RTDN_SECRET='.length);
