@Tags(['cloud'])
library;

import 'dart:convert';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/gotrue_auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/session_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'cloud_support.dart';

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
  final cloud = Cloud.fromEnvironment();
  final config = cloud.config;
  final skip = cloud.skip;

  setUpAll(Cloud.useRealNetwork);

  test('email code sign-in, refresh after restart, sign-out', () async {
    final email = Cloud.newEmail('m51');
    final store = MemorySessionStore();
    final first = GoTrueAuthService(config!, store, clock: const SystemClock());
    addTearDown(first.dispose);

    await first.sendCode(email);
    final code = await cloud.codeSentTo(email);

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
