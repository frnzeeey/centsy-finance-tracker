@Tags(['cloud'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/backend_config.dart';
import 'package:centsy_finance_tracker/features/auth/data/gotrue_auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/session_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Email sign-in against a real local Supabase (M5.1). Run with:
///
/// ```text
/// npx supabase start
/// $env:CENTSY_SUPABASE_URL = 'http://127.0.0.1:54321'
/// $env:CENTSY_SUPABASE_ANON_KEY = '<anon key from supabase status>'
/// flutter test --tags cloud
/// ```
///
/// The code is read from the local mail catcher (Mailpit, port 54324).
void main() {
  final env = Platform.environment;
  final config = BackendConfig.parse(
    url: env['CENTSY_SUPABASE_URL'] ?? '',
    anonKey: env['CENTSY_SUPABASE_ANON_KEY'] ?? '',
    allowLocalHttp: true,
  );
  final mail = Uri.parse(env['CENTSY_MAILPIT_URL'] ?? 'http://127.0.0.1:54324');
  final skip = config == null
      ? 'set CENTSY_SUPABASE_URL and CENTSY_SUPABASE_ANON_KEY'
      : null;

  // The test binding answers every HTTP request with 400; this test needs
  // the real network.
  setUpAll(() => HttpOverrides.global = null);

  /// The code in the newest email to [email], waiting for it to arrive.
  Future<String> codeSentTo(String email) async {
    for (var i = 0; i < 50; i++) {
      final list = await http.get(
        mail.replace(
          path: '/api/v1/search',
          queryParameters: {'query': 'to:$email'},
        ),
      );
      final messages =
          (jsonDecode(list.body) as Map<String, Object?>)['messages']
              as List<Object?>? ??
          const [];
      if (messages.isNotEmpty) {
        final id = (messages.first! as Map<String, Object?>)['ID'];
        final message = await http.get(
          mail.replace(path: '/api/v1/message/$id'),
        );
        final text =
            (jsonDecode(message.body) as Map<String, Object?>)['HTML']
                as String;
        return RegExp(r'>\s*(\d{6,10})\s*<').firstMatch(text)!.group(1)!;
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    fail('no email to $email');
  }

  test('email code sign-in, refresh after restart, sign-out', () async {
    final email = 'm51-${DateTime.now().microsecondsSinceEpoch}@example.com';
    final store = MemorySessionStore();
    final first = GoTrueAuthService(config!, store, clock: const SystemClock());
    addTearDown(first.dispose);

    await first.sendCode(email);
    final code = await codeSentTo(email);

    await expectLater(
      first.verifyCode(email, code == '000000' ? '111111' : '000000'),
      throwsA(
        isA<AuthFailure>().having(
          (f) => f.problem,
          'problem',
          AuthProblem.wrongCode,
        ),
      ),
    );
    final account = await first.verifyCode(email, code);
    expect(account.email, email);
    expect(store.session?.userId, account.userId);
    expect(await first.accessToken(), isNotEmpty);

    // A new start: the kept refresh token signs back in.
    final kept = store.session!.refreshToken;
    final second = GoTrueAuthService(config, store, clock: const SystemClock());
    addTearDown(second.dispose);
    await second.restore();
    expect(second.account, account);
    final token = await second.accessToken();
    expect(token, isNotEmpty);
    expect(store.session!.refreshToken, isNot(kept));

    // The token is accepted by the server as this user.
    final user = await http.get(
      Uri.parse('${config.authUrl}/user'),
      headers: {'apikey': config.anonKey, 'Authorization': 'Bearer $token'},
    );
    expect(user.statusCode, 200);
    expect(
      (jsonDecode(user.body) as Map<String, Object?>)['id'],
      account.userId,
    );

    // Signing out revokes it: the refresh token no longer works.
    final revoked = store.session!.refreshToken;
    await second.signOut();
    expect(store.session, isNull);
    final third = GoTrueAuthService(
      config,
      MemorySessionStore((
        userId: account.userId,
        email: email,
        refreshToken: revoked,
      )),
      clock: const SystemClock(),
    );
    addTearDown(third.dispose);
    await third.restore();
    await expectLater(
      third.accessToken(),
      throwsA(
        isA<AuthFailure>().having(
          (f) => f.problem,
          'problem',
          AuthProblem.sessionEnded,
        ),
      ),
    );
    expect(third.account, isNull);
  }, skip: skip);
}
