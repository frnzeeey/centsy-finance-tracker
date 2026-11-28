import 'dart:async';
import 'dart:io';

import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/backend_config.dart';
import 'package:centsy_finance_tracker/features/entitlements/application/plan_providers.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../support/fake_auth_service.dart';

/// The HTTP side of checking the plan (live:
/// test/cloud/entitlement_live_test.dart).
void main() {
  final config = BackendConfig.parse(
    url: 'http://127.0.0.1:54321',
    anonKey: 'anon-key',
    allowLocalHttp: true,
  )!;

  SupabaseEntitlementApi api(
    Future<http.Response> Function(http.Request) handler, {
    Future<String> Function()? token,
    Duration timeout = const Duration(seconds: 20),
  }) => SupabaseEntitlementApi(
    config,
    token ?? () async => 'user-token',
    client: MockClient(handler),
    timeout: timeout,
  );

  Matcher fails(EntitlementProblem p) =>
      throwsA(isA<EntitlementFailure>().having((f) => f.problem, 'problem', p));

  test('asks the function with the user token and the anon key', () async {
    late http.Request sent;
    final token = await api((r) async {
      sent = r;
      return http.Response('{"token":"abc.def"}', 200);
    }).fetchToken();
    expect(token, 'abc.def');
    expect(sent.method, 'POST');
    expect(
      sent.url.toString(),
      'http://127.0.0.1:54321/functions/v1/entitlement',
    );
    expect(sent.headers['Authorization'], 'Bearer user-token');
    expect(sent.headers['apikey'], 'anon-key');
  });

  test('failures are reported by kind', () async {
    await expectLater(
      api(
        (_) async => http.Response('{"error":"signed_out"}', 401),
      ).fetchToken(),
      fails(EntitlementProblem.signedOut),
    );
    await expectLater(
      api(
        (_) async => http.Response('{"error":"not_configured"}', 503),
      ).fetchToken(),
      fails(EntitlementProblem.server),
    );
    await expectLater(
      api((_) async => http.Response('{"error":"server"}', 502)).fetchToken(),
      fails(EntitlementProblem.server),
    );
    await expectLater(
      api((_) async => http.Response('not json', 200)).fetchToken(),
      fails(EntitlementProblem.server),
    );
    await expectLater(
      api((_) async => http.Response('{"token":1}', 200)).fetchToken(),
      fails(EntitlementProblem.server),
    );
    await expectLater(
      api((_) async => throw const SocketException('down')).fetchToken(),
      fails(EntitlementProblem.offline),
    );
    await expectLater(
      api((_) async => throw http.ClientException('reset')).fetchToken(),
      fails(EntitlementProblem.offline),
    );
    await expectLater(
      api(
        (_) async => http.Response('{}', 200),
        token: () async => throw StateError('signed out'),
      ).fetchToken(),
      fails(EntitlementProblem.signedOut),
    );
  });

  test('a server that does not answer in time is offline', () async {
    final never = Completer<http.Response>();
    await expectLater(
      api(
        (_) => never.future,
        timeout: const Duration(milliseconds: 10),
      ).fetchToken(),
      fails(EntitlementProblem.offline),
    );
  });

  test('a sign-in refresh that cannot reach the server is offline', () async {
    Future<EntitlementProblem> problemOf(AuthProblem p) async {
      try {
        await entitlementToken(_FailingAuth(p));
        fail('no failure');
      } on EntitlementFailure catch (e) {
        return e.problem;
      }
    }

    expect(await problemOf(AuthProblem.offline), EntitlementProblem.offline);
    expect(
      await problemOf(AuthProblem.sessionEnded),
      EntitlementProblem.signedOut,
    );
    expect(await problemOf(AuthProblem.server), EntitlementProblem.server);
    expect(await entitlementToken(FakeAuthService()), 'access-token');
  });
}

final class _FailingAuth implements AuthService {
  _FailingAuth(this.problem);
  final AuthProblem problem;

  @override
  Future<String> accessToken() async => throw AuthFailure(problem);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
