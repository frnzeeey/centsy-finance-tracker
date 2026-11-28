import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../auth/data/backend_config.dart';

/// Why the plan could not be checked.
enum EntitlementProblem {
  /// No connection to the server (or it did not answer in time).
  offline,

  /// Not signed in, or the sign-in is no longer valid.
  signedOut,

  /// The server answered a token this build does not trust (another key,
  /// another account, or damaged).
  untrusted,

  /// The server failed or answered something unexpected.
  server,
}

final class EntitlementFailure implements Exception {
  const EntitlementFailure(this.problem, [this.detail]);
  final EntitlementProblem problem;

  /// For logs and tests only; never shown.
  final String? detail;

  @override
  String toString() =>
      'EntitlementFailure(${problem.name}${detail == null ? '' : ': $detail'})';
}

/// The verification server (ADR-056).
abstract interface class EntitlementApi {
  /// A signed token for the signed-in account. Throws
  /// [EntitlementFailure].
  Future<String> fetchToken();
}

/// [EntitlementApi] through the `entitlement` Edge Function, with the
/// user's own access token and the public anon key; never the service key.
final class SupabaseEntitlementApi implements EntitlementApi {
  SupabaseEntitlementApi(
    this._config,
    this._token, {
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client();

  final BackendConfig _config;
  final Future<String> Function() _token;
  final http.Client _client;
  final Duration timeout;

  @override
  Future<String> fetchToken() async {
    final String token;
    try {
      token = await _token();
    } on EntitlementFailure {
      rethrow;
    } on Object catch (e) {
      throw EntitlementFailure(EntitlementProblem.signedOut, '$e');
    }
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('${_config.url}/functions/v1/entitlement'),
            headers: {
              'apikey': _config.anonKey,
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: '{}',
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const EntitlementFailure(EntitlementProblem.offline, 'timed out');
    } on SocketException catch (e) {
      throw EntitlementFailure(EntitlementProblem.offline, e.message);
    } on http.ClientException catch (e) {
      throw EntitlementFailure(EntitlementProblem.offline, e.message);
    }
    if (response.statusCode == 401) {
      throw const EntitlementFailure(EntitlementProblem.signedOut, 'HTTP 401');
    }
    if (response.statusCode != 200) {
      throw EntitlementFailure(
        EntitlementProblem.server,
        'HTTP ${response.statusCode}',
      );
    }
    try {
      final body = jsonDecode(response.body) as Map<String, Object?>;
      return body['token']! as String;
    } on Object {
      throw const EntitlementFailure(EntitlementProblem.server, 'no token');
    }
  }

  void close() => _client.close();
}
