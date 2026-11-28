import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:centsy_finance_tracker/features/auth/data/backend_config.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/billing_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// The HTTP side of confirming purchases (M6.3; live:
/// test/cloud/play_billing_live_test.dart).
void main() {
  final config = BackendConfig.parse(
    url: 'http://127.0.0.1:54321',
    anonKey: 'anon-key',
    allowLocalHttp: true,
  )!;

  SupabaseBillingApi api(
    Future<http.Response> Function(http.Request) handler, {
    Future<String> Function()? token,
    Duration timeout = const Duration(seconds: 30),
  }) => SupabaseBillingApi(
    config,
    token ?? () async => 'user-token',
    client: MockClient(handler),
    timeout: timeout,
  );

  Matcher fails(BillingProblem p) =>
      throwsA(isA<BillingFailure>().having((f) => f.problem, 'problem', p));

  Future<PurchaseVerdict> answer(int status, String body) => api(
    (_) async => http.Response(body, status),
  ).verifyPlay('centsy_pro_monthly', 'tok');

  test('sends the purchase with the user token and the anon key', () async {
    late http.Request sent;
    final verdict = await api((r) async {
      sent = r;
      return http.Response(
        '{"status":"recorded","tier":"pro","active":true}',
        200,
      );
    }).verifyPlay('centsy_pro_yearly', 'purchase-token');
    expect(verdict, PurchaseVerdict.recorded);
    expect(sent.method, 'POST');
    expect(
      sent.url.toString(),
      'http://127.0.0.1:54321/functions/v1/billing-play',
    );
    expect(sent.headers['Authorization'], 'Bearer user-token');
    expect(sent.headers['apikey'], 'anon-key');
    expect(jsonDecode(sent.body), {
      'productId': 'centsy_pro_yearly',
      'purchaseToken': 'purchase-token',
    });
  });

  test('pending and canceled', () async {
    expect(await answer(202, '{"status":"pending"}'), PurchaseVerdict.pending);
    expect(
      await answer(200, '{"status":"canceled"}'),
      PurchaseVerdict.canceled,
    );
  });

  test('failures are reported by kind', () async {
    await expectLater(
      answer(401, '{"error":"signed_out"}'),
      fails(BillingProblem.signedOut),
    );
    await expectLater(
      answer(409, '{"error":"other_account"}'),
      fails(BillingProblem.otherAccount),
    );
    await expectLater(
      answer(400, '{"error":"unknown_product"}'),
      fails(BillingProblem.invalid),
    );
    await expectLater(
      answer(503, '{"error":"not_configured"}'),
      fails(BillingProblem.server),
    );
    await expectLater(answer(200, 'not json'), fails(BillingProblem.server));
    await expectLater(
      answer(200, '{"status":"maybe"}'),
      fails(BillingProblem.server),
    );
    await expectLater(
      api(
        (_) async => throw const SocketException('down'),
      ).verifyPlay('p', 't'),
      fails(BillingProblem.offline),
    );
    await expectLater(
      api(
        (_) async => throw http.ClientException('reset'),
      ).verifyPlay('p', 't'),
      fails(BillingProblem.offline),
    );
    await expectLater(
      api(
        (_) async => http.Response('{}', 200),
        token: () async => throw StateError('signed out'),
      ).verifyPlay('p', 't'),
      fails(BillingProblem.signedOut),
    );
    await expectLater(
      api(
        (_) async => http.Response('{}', 200),
        token: () async => throw const BillingFailure(BillingProblem.offline),
      ).verifyPlay('p', 't'),
      fails(BillingProblem.offline),
    );
  });

  test('a server that does not answer in time is offline', () async {
    final never = Completer<http.Response>();
    await expectLater(
      api(
        (_) => never.future,
        timeout: const Duration(milliseconds: 10),
      ).verifyPlay('p', 't'),
      fails(BillingProblem.offline),
    );
  });

  test('failures read for logs', () {
    expect(
      const BillingFailure(BillingProblem.server, 'HTTP 502').toString(),
      'BillingFailure(server: HTTP 502)',
    );
  });
}
