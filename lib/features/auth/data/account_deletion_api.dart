import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'backend_config.dart';

/// Why deleting the account did not complete.
enum AccountDeletionProblem {
  /// No connection to the server (or it did not answer in time).
  offline,

  /// Not signed in, or the sign-in is no longer valid.
  signedOut,

  /// The account still has cloud backups (one may have been made while
  /// deleting): delete them and ask again.
  backupsRemain,

  /// The server failed or answered something unexpected.
  server,
}

final class AccountDeletionFailure implements Exception {
  const AccountDeletionFailure(this.problem, [this.detail]);
  final AccountDeletionProblem problem;

  /// For logs and tests only; never shown and never holds personal data.
  final String? detail;

  @override
  String toString() =>
      'AccountDeletionFailure(${problem.name}'
      '${detail == null ? '' : ': $detail'})';
}

/// The server's side of deleting the account (M5.7, ADR-052).
abstract interface class AccountDeletionApi {
  /// Deletes the signed-in account and its sync data. Refuses with
  /// [AccountDeletionProblem.backupsRemain] while it has cloud backups.
  /// Returns false when the account was already gone (an earlier call
  /// whose answer was lost). Throws [AccountDeletionFailure].
  Future<bool> deleteAccount();
}

/// [AccountDeletionApi] through `public.delete_account()` with the user's
/// own token (supabase/migrations). Never sends the service key: the
/// function only ever deletes the caller.
final class SupabaseAccountDeletionApi implements AccountDeletionApi {
  SupabaseAccountDeletionApi(
    this._config,
    this._token, {
    http.Client? client,
    this.timeout = const Duration(seconds: 30),
  }) : _client = client ?? http.Client();

  final BackendConfig _config;

  /// The access token; throws an [AccountDeletionFailure] when it cannot.
  final Future<String> Function() _token;
  final http.Client _client;
  final Duration timeout;

  @override
  Future<bool> deleteAccount() async {
    final String token;
    try {
      token = await _token();
    } on AccountDeletionFailure {
      rethrow;
    } on Object catch (e) {
      throw AccountDeletionFailure(AccountDeletionProblem.signedOut, '$e');
    }
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('${_config.url}/rest/v1/rpc/delete_account'),
            headers: {
              'apikey': _config.anonKey,
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: '{}',
          )
          .timeout(timeout);
    } on TimeoutException {
      throw const AccountDeletionFailure(
        AccountDeletionProblem.offline,
        'timed out',
      );
    } on SocketException catch (e) {
      throw AccountDeletionFailure(AccountDeletionProblem.offline, e.message);
    } on http.ClientException catch (e) {
      throw AccountDeletionFailure(AccountDeletionProblem.offline, e.message);
    }
    if (response.statusCode == 200) {
      try {
        final body = jsonDecode(response.body) as Map<String, Object?>;
        return body['deleted']! as bool;
      } on Object {
        throw const AccountDeletionFailure(
          AccountDeletionProblem.server,
          'unexpected answer',
        );
      }
    }
    final code = _errorCode(response.body);
    final detail = 'HTTP ${response.statusCode} $code'.trim();
    if (code == '55000') {
      throw AccountDeletionFailure(
        AccountDeletionProblem.backupsRemain,
        detail,
      );
    }
    if (response.statusCode == 401 ||
        response.statusCode == 403 ||
        code == '28000') {
      throw AccountDeletionFailure(AccountDeletionProblem.signedOut, detail);
    }
    throw AccountDeletionFailure(AccountDeletionProblem.server, detail);
  }

  /// The database error code in a PostgREST error body (no personal data).
  static String _errorCode(String body) {
    try {
      return '${(jsonDecode(body) as Map<String, Object?>)['code'] ?? ''}';
    } on Object {
      return '';
    }
  }

  void close() => _client.close();
}
