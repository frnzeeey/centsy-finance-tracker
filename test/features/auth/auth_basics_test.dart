import 'package:centsy_finance_tracker/features/auth/application/auth_providers.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/backend_config.dart';
import 'package:centsy_finance_tracker/features/auth/data/gotrue_auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/session_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BackendConfig.parse', () {
    BackendConfig? parse(String url, {String key = 'k', bool local = false}) =>
        BackendConfig.parse(url: url, anonKey: key, allowLocalHttp: local);

    test('accepts https and drops a trailing slash', () {
      final c = parse(' https://abc.supabase.co/ ')!;
      expect(c.url.toString(), 'https://abc.supabase.co');
      expect(c.authUrl, 'https://abc.supabase.co/auth/v1');
      expect(c.anonKey, 'k');
    });

    test('needs a key and an address', () {
      expect(parse('https://abc.supabase.co', key: '  '), isNull);
      expect(parse(''), isNull);
      expect(parse('abc.supabase.co'), isNull);
      expect(parse('https://'), isNull);
    });

    test('refuses plain http except locally when allowed', () {
      expect(parse('http://abc.supabase.co'), isNull);
      expect(parse('http://abc.supabase.co', local: true), isNull);
      expect(parse('http://127.0.0.1:54321'), isNull);
      for (final host in ['127.0.0.1', 'localhost', '10.0.2.2']) {
        expect(
          parse('http://$host:54321', local: true)?.authUrl,
          'http://$host:54321/auth/v1',
        );
      }
      expect(parse('ftp://abc.supabase.co'), isNull);
    });

    test('refuses credentials, queries and fragments', () {
      expect(parse('https://u:p@abc.supabase.co'), isNull);
      expect(parse('https://abc.supabase.co?x=1'), isNull);
      expect(parse('https://abc.supabase.co#x'), isNull);
    });

    test('compares by value and never prints the key', () {
      expect(parse('https://a.co/'), parse('https://a.co'));
      expect(parse('https://a.co').hashCode, parse('https://a.co/').hashCode);
      expect(parse('https://a.co', key: 'x'), isNot(parse('https://a.co')));
      expect(
        parse('https://a.co', key: 'secret').toString(),
        isNot(contains('secret')),
      );
    });

    test('a test build has no backend', () {
      expect(BackendConfig.fromEnvironment(), isNull);
    });
  });

  group('normalizeEmail', () {
    test('trims and lowercases addresses', () {
      expect(normalizeEmail('  Ana.Cruz@Example.COM '), 'ana.cruz@example.com');
      expect(normalizeEmail('a+b@mail.example.ph'), 'a+b@mail.example.ph');
    });

    test('refuses non-addresses', () {
      for (final bad in [
        '',
        'ana',
        'ana@',
        '@example.com',
        'ana@example',
        'ana@@example.com',
        'ana @example.com',
        'ana@example..com',
        'ana@example.com.',
        '${'a' * 250}@b.co',
      ]) {
        expect(normalizeEmail(bad), isNull, reason: bad);
      }
    });
  });

  group('normalizeCode', () {
    test('keeps 6 to 10 digits, dropping spaces and dashes', () {
      expect(normalizeCode('123456'), '123456');
      expect(normalizeCode(' 123 456 '), '123456');
      expect(normalizeCode('123-456-78'), '12345678');
      expect(normalizeCode('1234567890'), '1234567890');
    });

    test('refuses anything else', () {
      for (final bad in ['', '12345', '12345678901', '12345a', '１２３４５６']) {
        expect(normalizeCode(bad), isNull, reason: bad);
      }
    });
  });

  group('models', () {
    test('SignedInAccount compares by value and hides the email', () {
      const a = SignedInAccount(userId: 'u', email: 'a@b.co');
      expect(a, const SignedInAccount(userId: 'u', email: 'a@b.co'));
      expect(
        a.hashCode,
        const SignedInAccount(userId: 'u', email: 'a@b.co').hashCode,
      );
      expect(a, isNot(const SignedInAccount(userId: 'u', email: 'c@b.co')));
      expect(a.toString(), isNot(contains('a@b.co')));
      expect(
        const AuthFailure(AuthProblem.offline).toString(),
        'AuthFailure(offline)',
      );
    });
  });

  group('SecureSessionStore', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    test('writes, reads and clears a session', () async {
      const store = SecureSessionStore();
      expect(await store.read(), isNull);
      await store.write((userId: 'u', email: 'a@b.co', refreshToken: 't'));
      expect(await store.read(), (
        userId: 'u',
        email: 'a@b.co',
        refreshToken: 't',
      ));
      await store.clear();
      expect(await store.read(), isNull);
      const storage = FlutterSecureStorage();
      for (final key in SessionKeys.all) {
        expect(await storage.read(key: key), isNull);
      }
    });

    test('a session without its token reads as signed out', () async {
      FlutterSecureStorage.setMockInitialValues({
        SessionKeys.userId: 'u',
        SessionKeys.email: 'a@b.co',
      });
      expect(await const SecureSessionStore().read(), isNull);
      FlutterSecureStorage.setMockInitialValues({
        SessionKeys.userId: 'u',
        SessionKeys.email: 'a@b.co',
        SessionKeys.refreshToken: '',
      });
      expect(await const SecureSessionStore().read(), isNull);
    });
  });

  group('providers', () {
    test('without a backend there is no auth service and no account', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(backendConfigProvider), isNull);
      expect(container.read(authServiceProvider), isNull);
      // Riverpod pauses a provider nobody listens to.
      final sub = container.listen(signedInAccountProvider, (_, _) {});
      addTearDown(sub.close);
      expect(await container.read(signedInAccountProvider.future), isNull);
    });

    test('with a backend, the account comes from the kept sign-in', () async {
      final store = MemorySessionStore((
        userId: 'u',
        email: 'a@b.co',
        refreshToken: 't',
      ));
      final container = ProviderContainer(
        overrides: [
          backendConfigProvider.overrideWithValue(
            BackendConfig.parse(url: 'https://a.co', anonKey: 'k'),
          ),
          sessionStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(container.dispose);
      expect(container.read(authServiceProvider), isA<GoTrueAuthService>());
      final sub = container.listen(signedInAccountProvider, (_, _) {});
      addTearDown(sub.close);
      expect(
        await container.read(signedInAccountProvider.future),
        const SignedInAccount(userId: 'u', email: 'a@b.co'),
      );
      await container.read(authServiceProvider)!.signOut();
      await pumpEventQueue();
      expect(container.read(signedInAccountProvider).value, isNull);
      expect(store.session, isNull);
    });
  });
}
