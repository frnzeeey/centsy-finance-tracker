import 'dart:convert';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/backend_config.dart';
import 'package:centsy_finance_tracker/features/auth/data/gotrue_auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/session_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gotrue/gotrue.dart' as gotrue;
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _userId = '0194a0b2-1c2d-7e3f-8a9b-0c1d2e3f4a5b';
const _email = 'ana@example.com';
final _now = DateTime.utc(2026, 11, 27, 9);

/// An unsigned JWT that expires [expiresIn] after [_now] (the client only
/// reads its `exp`).
String _jwt(Duration expiresIn) {
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  final exp = _now.add(expiresIn).millisecondsSinceEpoch ~/ 1000;
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}'
      '.${part({'sub': _userId, 'exp': exp})}.c2ln';
}

Map<String, Object?> _session({
  required String refreshToken,
  Duration expiresIn = const Duration(hours: 1),
  String? email = _email,
}) => {
  'access_token': _jwt(expiresIn),
  'token_type': 'bearer',
  'expires_in': expiresIn.inSeconds,
  'refresh_token': refreshToken,
  'user': {
    'id': _userId,
    'aud': 'authenticated',
    'email': ?email,
    'created_at': '2026-11-27T09:00:00Z',
    'app_metadata': <String, Object?>{},
    'user_metadata': <String, Object?>{},
  },
};

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

http.Response _error(int status, String code) =>
    _json({'code': status, 'error_code': code, 'msg': code}, status);

/// A stand-in for Supabase Auth: answers with whatever [handle] returns
/// and records every request.
class _FakeAuthServer {
  final requests = <http.Request>[];
  http.Response Function(http.Request request) handle = (_) => _json({});

  late final client = MockClient((request) async {
    requests.add(request);
    return handle(request);
  });

  List<String> get paths => [for (final r in requests) r.url.path];
  Map<String, Object?> body(int i) =>
      jsonDecode(requests[i].body) as Map<String, Object?>;
}

void main() {
  final config = BackendConfig.parse(
    url: 'https://abc.supabase.co',
    anonKey: 'anon-key',
  )!;
  late _FakeAuthServer server;
  late MemorySessionStore store;
  late FixedClock clock;
  late GoTrueAuthService auth;

  GoTrueAuthService build() =>
      GoTrueAuthService(config, store, clock: clock, httpClient: server.client);

  setUp(() {
    server = _FakeAuthServer();
    store = MemorySessionStore();
    clock = FixedClock(_now.millisecondsSinceEpoch);
    auth = build();
  });

  tearDown(() => auth.dispose());

  /// Signs in with refresh token "r1".
  Future<void> signIn() async {
    server.handle = (_) => _json(_session(refreshToken: 'r1'));
    await auth.verifyCode(_email, '123456');
    server.requests.clear();
  }

  group('sendCode', () {
    test('posts the cleaned address with the anon key', () async {
      await auth.sendCode('  Ana@Example.com ');
      expect(server.paths, ['/auth/v1/otp']);
      expect(server.requests.single.headers['apikey'], 'anon-key');
      expect(server.body(0)['email'], _email);
      expect(server.body(0)['create_user'], isTrue);
      // A typed code needs no PKCE challenge.
      expect(server.body(0)['code_challenge'], isNull);
    });

    test('refuses a non-address without going online', () async {
      await expectLater(
        auth.sendCode('ana@'),
        throwsA(_failure(AuthProblem.invalidEmail)),
      );
      expect(server.requests, isEmpty);
    });

    test('maps server answers to problems', () async {
      Future<void> expectProblem(http.Response r, AuthProblem p) async {
        server.handle = (_) => r;
        await expectLater(auth.sendCode(_email), throwsA(_failure(p)));
      }

      await expectProblem(
        _error(429, 'over_email_send_rate_limit'),
        AuthProblem.tooManyAttempts,
      );
      await expectProblem(
        _error(400, 'email_address_invalid'),
        AuthProblem.invalidEmail,
      );
      await expectProblem(_error(422, 'otp_disabled'), AuthProblem.server);
      await expectProblem(_json({'msg': 'down'}, 503), AuthProblem.server);
    });

    test('reports no connection as offline', () async {
      final offline = GoTrueAuthService(
        config,
        store,
        clock: clock,
        httpClient: MockClient((_) => throw http.ClientException('no route')),
      );
      addTearDown(offline.dispose);
      await expectLater(
        offline.sendCode(_email),
        throwsA(_failure(AuthProblem.offline)),
      );
    });
  });

  group('verifyCode', () {
    test('signs in and keeps only the refresh token', () async {
      final changes = <SignedInAccount?>[];
      final sub = auth.watch().listen(changes.add);
      addTearDown(sub.cancel);
      server.handle = (_) => _json(_session(refreshToken: 'r1'));

      final account = await auth.verifyCode(' Ana@example.com', '123 456');

      expect(account, const SignedInAccount(userId: _userId, email: _email));
      expect(auth.account, account);
      expect(server.paths, ['/auth/v1/verify']);
      expect(server.body(0), containsPair('token', '123456'));
      expect(server.body(0), containsPair('type', 'email'));
      expect(server.body(0), containsPair('email', _email));
      expect(store.session, (
        userId: _userId,
        email: _email,
        refreshToken: 'r1',
      ));
      await pumpEventQueue();
      expect(changes, [null, account]);
    });

    test('refuses a code that is not 6 to 10 digits offline', () async {
      for (final code in ['12345', '12345678901', 'abcdef', '']) {
        await expectLater(
          auth.verifyCode(_email, code),
          throwsA(_failure(AuthProblem.wrongCode)),
        );
      }
      await expectLater(
        auth.verifyCode('nope', '123456'),
        throwsA(_failure(AuthProblem.invalidEmail)),
      );
      expect(server.requests, isEmpty);
    });

    test('a wrong or expired code is wrongCode', () async {
      server.handle = (_) => _error(403, 'otp_expired');
      await expectLater(
        auth.verifyCode(_email, '123456'),
        throwsA(_failure(AuthProblem.wrongCode)),
      );
      server.handle = (_) => _json({'msg': 'Invalid token'}, 401);
      await expectLater(
        auth.verifyCode(_email, '123456'),
        throwsA(_failure(AuthProblem.wrongCode)),
      );
      expect(auth.account, isNull);
      expect(store.session, isNull);
    });

    test('an answer without a session or token is a server problem', () async {
      server.handle = (_) => _json({'user': null});
      await expectLater(
        auth.verifyCode(_email, '123456'),
        throwsA(_failure(AuthProblem.server)),
      );
      server.handle = (_) => _json({..._session(refreshToken: '')});
      await expectLater(
        auth.verifyCode(_email, '123456'),
        throwsA(_failure(AuthProblem.server)),
      );
      expect(store.session, isNull);
    });

    test('uses the typed address when the user has none', () async {
      server.handle = (_) => _json(_session(refreshToken: 'r1', email: null));
      final account = await auth.verifyCode(_email, '123456');
      expect(account.email, _email);
    });
  });

  group('restore', () {
    test('loads the kept sign-in without going online', () async {
      store.session = (userId: _userId, email: _email, refreshToken: 'r0');
      await auth.restore();
      expect(
        auth.account,
        const SignedInAccount(userId: _userId, email: _email),
      );
      expect(server.requests, isEmpty);
    });

    test('nothing kept is signed out', () async {
      await auth.restore();
      expect(auth.account, isNull);
    });
  });

  group('accessToken', () {
    test('reuses a fresh token without going online', () async {
      await signIn();
      final token = await auth.accessToken();
      expect(token, _jwt(const Duration(hours: 1)));
      expect(server.requests, isEmpty);
    });

    test('after a restart, refreshes and keeps the new token', () async {
      store.session = (userId: _userId, email: _email, refreshToken: 'r0');
      await auth.restore();
      server.handle = (_) => _json(_session(refreshToken: 'r1'));

      final token = await auth.accessToken();

      expect(token, _jwt(const Duration(hours: 1)));
      expect(server.paths, ['/auth/v1/token']);
      expect(server.requests.single.url.queryParameters, {
        'grant_type': 'refresh_token',
      });
      expect(server.body(0), {'refresh_token': 'r0'});
      expect(store.session?.refreshToken, 'r1');
    });

    test(
      'refreshes a token about to expire, once for parallel calls',
      () async {
        server.handle = (_) => _json(
          _session(refreshToken: 'r1', expiresIn: const Duration(seconds: 30)),
        );
        await auth.verifyCode(_email, '123456');
        server.requests.clear();
        server.handle = (_) => _json(_session(refreshToken: 'r2'));

        final tokens = await Future.wait([
          auth.accessToken(),
          auth.accessToken(),
        ]);

        expect(tokens.toSet(), {_jwt(const Duration(hours: 1))});
        expect(server.paths, ['/auth/v1/token']);
        expect(server.body(0), {'refresh_token': 'r1'});
        expect(store.session?.refreshToken, 'r2');
      },
    );

    test('a refused refresh token signs out', () async {
      store.session = (userId: _userId, email: _email, refreshToken: 'r0');
      await auth.restore();
      server.handle = (_) => _error(400, 'refresh_token_not_found');

      await expectLater(
        auth.accessToken(),
        throwsA(_failure(AuthProblem.sessionEnded)),
      );
      expect(auth.account, isNull);
      expect(store.session, isNull);
    });

    test('rate limiting keeps the sign-in', () async {
      store.session = (userId: _userId, email: _email, refreshToken: 'r0');
      await auth.restore();
      server.handle = (_) => _error(429, 'over_request_rate_limit');
      await expectLater(
        auth.accessToken(),
        throwsA(_failure(AuthProblem.tooManyAttempts)),
      );
      expect(store.session, isNotNull);
    });

    test(
      'a server failure keeps the sign-in',
      () async {
        store.session = (userId: _userId, email: _email, refreshToken: 'r0');
        await auth.restore();
        // The client retries for a few seconds before giving up.
        server.handle = (_) => _json({'msg': 'down'}, 503);
        await expectLater(
          auth.accessToken(),
          throwsA(_failure(AuthProblem.server)),
        );
        expect(auth.account, isNotNull);
        expect(store.session?.refreshToken, 'r0');
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    test('signed out has no token', () async {
      await expectLater(
        auth.accessToken(),
        throwsA(_failure(AuthProblem.sessionEnded)),
      );
      expect(server.requests, isEmpty);
    });
  });

  group('signOut', () {
    test('forgets at once and revokes on the server', () async {
      await signIn();
      server.handle = (_) => http.Response('', 204);

      await auth.signOut();

      expect(auth.account, isNull);
      expect(store.session, isNull);
      expect(server.paths, ['/auth/v1/logout']);
      expect(
        server.requests.single.headers['Authorization'],
        'Bearer ${_jwt(const Duration(hours: 1))}',
      );
    });

    test('still signs out when the server cannot be reached', () async {
      await signIn();
      server.handle = (_) => throw http.ClientException('offline');
      await auth.signOut();
      expect(auth.account, isNull);
      expect(store.session, isNull);
    });

    test('after a restart, signs out without going online', () async {
      store.session = (userId: _userId, email: _email, refreshToken: 'r0');
      await auth.restore();
      await auth.signOut();
      expect(auth.account, isNull);
      expect(store.session, isNull);
      expect(server.requests, isEmpty);
    });
  });

  group('problemFor', () {
    test('maps client errors', () {
      expect(
        problemFor(const AuthFailure(AuthProblem.offline)),
        AuthProblem.offline,
      );
      expect(problemFor(const FormatException('x')), AuthProblem.server);
      expect(
        problemFor(gotrue.AuthRetryableFetchException(message: 'x')),
        AuthProblem.offline,
      );
      expect(
        problemFor(
          gotrue.AuthRetryableFetchException(message: 'x', statusCode: '502'),
        ),
        AuthProblem.server,
      );
      expect(
        problemFor(const gotrue.AuthApiException('x', code: 'user_banned')),
        AuthProblem.sessionEnded,
      );
      expect(
        problemFor(const gotrue.AuthApiException('x', statusCode: '429')),
        AuthProblem.tooManyAttempts,
      );
      // A bare 401 is a wrong code only when checking one.
      expect(
        problemFor(const gotrue.AuthApiException('x', statusCode: '401')),
        AuthProblem.server,
      );
      expect(
        problemFor(
          const gotrue.AuthApiException('x', statusCode: '401'),
          verifying: true,
        ),
        AuthProblem.wrongCode,
      );
    });
  });
}

Matcher _failure(AuthProblem problem) =>
    isA<AuthFailure>().having((f) => f.problem, 'problem', problem);
