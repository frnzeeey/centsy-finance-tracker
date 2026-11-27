import 'dart:async';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:gotrue/gotrue.dart' as gotrue;
import 'package:http/http.dart' as http;

import '../application/auth_service.dart';
import 'backend_config.dart';
import 'session_store.dart';

/// [AuthService] on Supabase Auth through the pure-Dart `gotrue` client
/// (ADR-043): no Flutter plugin, no browser, no deep links, and nothing
/// kept anywhere but [SessionStore].
///
/// The client never refreshes on a timer: the access token is refreshed
/// only when [accessToken] is asked for one, so a signed-in app that is
/// not syncing makes no network calls.
class GoTrueAuthService implements AuthService {
  GoTrueAuthService(
    BackendConfig config,
    this._store, {
    required this._clock,
    http.Client? httpClient,
  }) : _client = gotrue.GoTrueClient(
         url: config.authUrl,
         headers: {'apikey': config.anonKey},
         httpClient: httpClient,
         autoRefreshToken: false,
         // A typed code needs no PKCE verifier (that is for email links).
         flowType: gotrue.AuthFlowType.implicit,
       );

  final SessionStore _store;
  final Clock _clock;
  final gotrue.GoTrueClient _client;
  final _changes = StreamController<SignedInAccount?>.broadcast();

  SignedInAccount? _account;
  String? _refreshToken;
  Future<String>? _refreshing;

  /// An access token this close to expiry is refreshed first.
  static const expiryMargin = Duration(minutes: 1);

  @override
  SignedInAccount? get account => _account;

  @override
  Stream<SignedInAccount?> watch() async* {
    yield _account;
    yield* _changes.stream;
  }

  @override
  Future<void> restore() async {
    final kept = await _store.read();
    _refreshToken = kept?.refreshToken;
    _set(
      kept == null
          ? null
          : SignedInAccount(userId: kept.userId, email: kept.email),
    );
  }

  @override
  Future<void> sendCode(String email) async {
    final address = normalizeEmail(email);
    if (address == null) throw const AuthFailure(AuthProblem.invalidEmail);
    try {
      await _client.signInWithOtp(email: address, shouldCreateUser: true);
    } on Object catch (e) {
      throw AuthFailure(problemFor(e));
    }
  }

  @override
  Future<SignedInAccount> verifyCode(String email, String code) async {
    final address = normalizeEmail(email);
    if (address == null) throw const AuthFailure(AuthProblem.invalidEmail);
    final token = normalizeCode(code);
    if (token == null) throw const AuthFailure(AuthProblem.wrongCode);
    final gotrue.AuthResponse response;
    try {
      response = await _client.verifyOTP(
        email: address,
        token: token,
        type: gotrue.OtpType.email,
      );
    } on Object catch (e) {
      throw AuthFailure(problemFor(e, verifying: true));
    }
    final session = response.session;
    if (session == null) throw const AuthFailure(AuthProblem.server);
    return _keep(session, fallbackEmail: address);
  }

  @override
  Future<String> accessToken() {
    final session = _client.currentSession;
    if (session != null && !_expiring(session)) {
      return Future.value(session.accessToken);
    }
    // One refresh at a time: a refresh token works once.
    return _refreshing ??= _refresh().whenComplete(() => _refreshing = null);
  }

  Future<String> _refresh() async {
    final token = _refreshToken;
    if (token == null) throw const AuthFailure(AuthProblem.sessionEnded);
    final gotrue.AuthResponse response;
    try {
      response = await _client.setSession(token);
    } on gotrue.AuthRetryableFetchException catch (e) {
      // Offline or a server failure: still signed in, try again later.
      throw AuthFailure(problemFor(e));
    } on gotrue.AuthException catch (e) {
      final problem = problemFor(e);
      if (problem == AuthProblem.tooManyAttempts) throw AuthFailure(problem);
      // The server refused the refresh token: the sign-in is over.
      await _forget();
      throw const AuthFailure(AuthProblem.sessionEnded);
    } on Object {
      throw const AuthFailure(AuthProblem.server);
    }
    final session = response.session;
    if (session == null) throw const AuthFailure(AuthProblem.server);
    await _keep(session, fallbackEmail: _account?.email);
    return session.accessToken;
  }

  @override
  Future<void> signOut() async {
    final hadSession = _client.currentSession != null;
    await _forget();
    if (!hadSession) return;
    try {
      // Revokes this device's refresh token on the server.
      await _client.signOut();
    } on Object {
      // Already signed out here; the server's token expires by itself.
    }
  }

  @override
  void dispose() {
    _client.dispose();
    unawaited(_changes.close());
  }

  bool _expiring(gotrue.Session session) {
    final expiresAt = session.expiresAt;
    if (expiresAt == null) return true;
    final now = _clock.nowMillis() + expiryMargin.inMilliseconds;
    return expiresAt * 1000 <= now;
  }

  Future<SignedInAccount> _keep(
    gotrue.Session session, {
    required String? fallbackEmail,
  }) async {
    final refreshToken = session.refreshToken;
    final email = session.user.email ?? fallbackEmail;
    if (refreshToken == null || refreshToken.isEmpty || email == null) {
      throw const AuthFailure(AuthProblem.server);
    }
    final account = SignedInAccount(userId: session.user.id, email: email);
    await _store.write((
      userId: account.userId,
      email: account.email,
      refreshToken: refreshToken,
    ));
    _refreshToken = refreshToken;
    _set(account);
    return account;
  }

  Future<void> _forget() async {
    _refreshToken = null;
    await _store.clear();
    _set(null);
  }

  void _set(SignedInAccount? account) {
    if (account == _account) return;
    _account = account;
    if (!_changes.isClosed) _changes.add(account);
  }
}

/// What went wrong in [error] from the `gotrue` client, in the app's
/// terms. [verifying]: the error came from checking a code.
AuthProblem problemFor(Object error, {bool verifying = false}) {
  if (error is AuthFailure) return error.problem;
  if (error is gotrue.AuthRetryableFetchException) {
    // No status: the request never got an answer.
    return error.statusCode == null ? AuthProblem.offline : AuthProblem.server;
  }
  if (error is! gotrue.AuthException) return AuthProblem.server;
  switch (error.code) {
    case 'otp_expired':
      return AuthProblem.wrongCode;
    case 'over_email_send_rate_limit' ||
        'over_request_rate_limit' ||
        'over_sms_send_rate_limit':
      return AuthProblem.tooManyAttempts;
    case 'email_address_invalid':
      return AuthProblem.invalidEmail;
    case 'refresh_token_not_found' ||
        'refresh_token_already_used' ||
        'session_not_found' ||
        'session_expired' ||
        'user_not_found' ||
        'user_banned':
      return AuthProblem.sessionEnded;
  }
  if (error.statusCode == '429') return AuthProblem.tooManyAttempts;
  // Older servers answer a wrong code with a bare 401/403.
  if (verifying && (error.statusCode == '401' || error.statusCode == '403')) {
    return AuthProblem.wrongCode;
  }
  return AuthProblem.server;
}
