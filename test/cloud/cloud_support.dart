import 'dart:convert';
import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/auth/data/backend_config.dart';
import 'package:centsy_finance_tracker/features/auth/data/gotrue_auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/session_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// Shared set-up for the tests against a running local Supabase (tag
/// `cloud`, docs/TESTING_STRATEGY.md section 5).
final class Cloud {
  Cloud._(this.config, this.mail);

  /// From `CENTSY_SUPABASE_URL` and `CENTSY_SUPABASE_ANON_KEY` (and
  /// optionally `CENTSY_MAILPIT_URL`); [config] is null when they are not
  /// set, and [skip] then says why the tests skip.
  factory Cloud.fromEnvironment() {
    final env = Platform.environment;
    return Cloud._(
      BackendConfig.parse(
        url: env['CENTSY_SUPABASE_URL'] ?? '',
        anonKey: env['CENTSY_SUPABASE_ANON_KEY'] ?? '',
        allowLocalHttp: true,
      ),
      Uri.parse(env['CENTSY_MAILPIT_URL'] ?? 'http://127.0.0.1:54324'),
    );
  }

  final BackendConfig? config;
  final Uri mail;

  String? get skip => config == null
      ? 'set CENTSY_SUPABASE_URL and CENTSY_SUPABASE_ANON_KEY'
      : null;

  /// The test binding answers every HTTP request with 400; these tests
  /// need the real network. Call from `setUpAll`.
  static void useRealNetwork() => HttpOverrides.global = null;

  /// A fresh address no earlier run has used.
  static String newEmail(String tag) =>
      '$tag-${DateTime.now().microsecondsSinceEpoch}@example.com';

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

  /// Signs a new user in with an emailed code; disposed after the test.
  Future<GoTrueAuthService> signIn(String email) async {
    final auth = GoTrueAuthService(
      config!,
      MemorySessionStore(),
      clock: const SystemClock(),
    );
    addTearDown(auth.dispose);
    await auth.sendCode(email);
    await auth.verifyCode(email, await codeSentTo(email));
    return auth;
  }

  /// Runs [statement] as the database owner in the local Supabase's
  /// database container (`CENTSY_SUPABASE_DB_CONTAINER`, by default the
  /// one `npx supabase start` names for this project), for what only the
  /// server may do, such as recording a purchase. Never through the API.
  static Future<void> sql(String statement) async {
    final container =
        Platform.environment['CENTSY_SUPABASE_DB_CONTAINER'] ??
        'supabase_db_centsy_finance_tracker';
    final result = await Process.run('docker', [
      'exec',
      container,
      'psql',
      '-U',
      'postgres',
      '-v',
      'ON_ERROR_STOP=1',
      '-c',
      statement,
    ]);
    if (result.exitCode != 0) fail('psql failed: ${result.stderr}');
  }

  /// Calls the database function [name] through the API with [token] (the
  /// anon key when null, as a signed-out app would).
  Future<http.Response> rpc(
    String name,
    Map<String, Object?> body, {
    String? token,
  }) => http.post(
    Uri.parse('${config!.url}/rest/v1/rpc/$name'),
    headers: {
      'apikey': config!.anonKey,
      'Authorization': 'Bearer ${token ?? config!.anonKey}',
      'Content-Type': 'application/json',
    },
    body: jsonEncode(body),
  );
}
