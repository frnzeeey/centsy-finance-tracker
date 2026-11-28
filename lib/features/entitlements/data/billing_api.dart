import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../../auth/data/backend_config.dart';

/// Why a purchase could not be confirmed with the server.
enum BillingProblem {
  /// No connection to the server (or it did not answer in time).
  offline,

  /// Not signed in, or the sign-in is no longer valid.
  signedOut,

  /// The purchase belongs to another Centsy account.
  otherAccount,

  /// Play does not know the purchase, or it is not something Centsy sells.
  invalid,

  /// The server failed or answered something unexpected.
  server,
}

final class BillingFailure implements Exception {
  const BillingFailure(this.problem, [this.detail]);
  final BillingProblem problem;

  /// For logs and tests only; never shown.
  final String? detail;

  @override
  String toString() =>
      'BillingFailure(${problem.name}${detail == null ? '' : ': $detail'})';
}

/// What the server made of a purchase.
enum PurchaseVerdict {
  /// Recorded for the account; a new plan token shows it.
  recorded,

  /// Not paid yet (for example cash at a store): asked again later.
  pending,

  /// A pending purchase that was never paid: nothing to record.
  canceled,
}

/// The account's reference in store purchases (Play's obfuscated account
/// id): the SHA-256 of the user id, so the store never learns it and the
/// server can tell which account a purchase was made for (ADR-057).
String accountRef(String userId) =>
    sha256.convert(utf8.encode(userId)).toString();

/// The purchase verification server (ADR-057).
abstract interface class BillingApi {
  /// Asks the server to verify and record a Google Play purchase for the
  /// signed-in account. Throws [BillingFailure].
  Future<PurchaseVerdict> verifyPlay(String productId, String purchaseToken);
}

/// [BillingApi] through the `billing-play` Edge Function, with the user's
/// own access token and the public anon key.
final class SupabaseBillingApi implements BillingApi {
  SupabaseBillingApi(
    this._config,
    this._token, {
    http.Client? client,
    this.timeout = const Duration(seconds: 30),
  }) : _client = client ?? http.Client();

  final BackendConfig _config;
  final Future<String> Function() _token;
  final http.Client _client;
  final Duration timeout;

  @override
  Future<PurchaseVerdict> verifyPlay(
    String productId,
    String purchaseToken,
  ) async {
    final String token;
    try {
      token = await _token();
    } on BillingFailure {
      rethrow;
    } on Object catch (e) {
      throw BillingFailure(BillingProblem.signedOut, '$e');
    }
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('${_config.url}/functions/v1/billing-play'),
            headers: {
              'apikey': _config.anonKey,
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'productId': productId,
              'purchaseToken': purchaseToken,
            }),
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const BillingFailure(BillingProblem.offline, 'timed out');
    } on SocketException catch (e) {
      throw BillingFailure(BillingProblem.offline, e.message);
    } on http.ClientException catch (e) {
      throw BillingFailure(BillingProblem.offline, e.message);
    }
    Map<String, Object?> body;
    try {
      body = jsonDecode(response.body) as Map<String, Object?>;
    } on Object {
      body = const {};
    }
    switch (response.statusCode) {
      case 200 || 202:
        return switch (body['status']) {
          'recorded' => PurchaseVerdict.recorded,
          'pending' => PurchaseVerdict.pending,
          'canceled' => PurchaseVerdict.canceled,
          _ => throw const BillingFailure(BillingProblem.server, 'answer'),
        };
      case 401:
        throw const BillingFailure(BillingProblem.signedOut, 'HTTP 401');
      case 409:
        throw const BillingFailure(BillingProblem.otherAccount, 'HTTP 409');
      case 400:
        throw BillingFailure(BillingProblem.invalid, '${body['error']}');
      default:
        throw BillingFailure(
          BillingProblem.server,
          'HTTP ${response.statusCode}',
        );
    }
  }

  void close() => _client.close();
}
