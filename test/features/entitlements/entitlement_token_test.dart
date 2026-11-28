import 'dart:convert';

import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_token.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entitlement_signer.dart';

/// Verifying entitlement tokens (M6.2, ADR-056): only a valid signature
/// from a built-in key, for the signed-in account, counts; the plan is
/// read from it with its offline limits.
void main() {
  late TestSigner signer;
  final iat = DateTime.utc(2026, 12, 1, 9);
  const user = '00000000-0000-4000-8000-0000000000a1';

  setUpAll(() async => signer = await TestSigner.create());

  Matcher rejected(TokenProblem p) =>
      throwsA(isA<TokenRejected>().having((r) => r.problem, 'problem', p));

  Future<EntitlementGrant> verify(String token, {String userId = user}) =>
      verifyEntitlementToken(token, signer.keys, userId: userId);

  group('a valid token', () {
    test('Free: no tiers, made and due as signed', () async {
      final token = await signer.token(sub: user, iat: iat);
      final grant = await verify(token);
      expect(grant.userId, user);
      expect(grant.token, token);
      expect(grant.tiers, isEmpty);
      expect(grant.paid, isFalse);
      expect(grant.issuedAt, iat);
      expect(grant.refreshAfter, iat.add(const Duration(days: 1)));
      expect(grant.tierAt(iat), Tier.free);
    });

    test('Pro holds until its offline limit, then Free', () async {
      final until = iat.add(const Duration(days: 21));
      final grant = await verify(
        await signer.token(sub: user, iat: iat, tiers: [('pro', until)]),
      );
      expect(grant.paid, isTrue);
      expect(grant.until(Tier.pro), until);
      expect(grant.tierAt(iat), Tier.pro);
      expect(
        grant.tierAt(until.subtract(const Duration(seconds: 1))),
        Tier.pro,
      );
      expect(grant.tierAt(until), Tier.free);
    });

    test('lifetime never ends', () async {
      final grant = await verify(
        await signer.token(sub: user, iat: iat, tiers: [('lifetime', null)]),
      );
      expect(grant.tierAt(DateTime.utc(2100)), Tier.lifetime);
      expect(grant.until(Tier.lifetime), isNull);
      expect(grant.until(Tier.pro), isNull);
    });

    test('Pro over lifetime, and lifetime after Pro ends', () async {
      final until = iat.add(const Duration(days: 16));
      final grant = await verify(
        await signer.token(
          sub: user,
          iat: iat,
          tiers: [('lifetime', null), ('pro', until)],
        ),
      );
      expect(grant.tierAt(iat), Tier.pro);
      expect(grant.tierAt(until), Tier.lifetime);
    });

    test('a tier from a newer server is left out', () async {
      final grant = await verify(
        await signer.token(
          sub: user,
          iat: iat,
          tiers: [('family', null), ('pro', iat.add(const Duration(days: 3)))],
        ),
      );
      expect(grant.tiers.map((t) => t.tier), [Tier.pro]);
    });

    test('due again once refresh_after is reached', () async {
      final grant = await verify(await signer.token(sub: user, iat: iat));
      expect(grant.refreshDue(iat), isFalse);
      expect(
        grant.refreshDue(iat.add(const Duration(hours: 23, minutes: 59))),
        isFalse,
      );
      expect(grant.refreshDue(iat.add(const Duration(days: 1))), isTrue);
    });
  });

  group('refused', () {
    test("another account's token", () async {
      final token = await signer.token(
        sub: user,
        iat: iat,
        tiers: [('lifetime', null)],
      );
      await expectLater(
        verify(token, userId: '00000000-0000-4000-8000-0000000000b2'),
        rejected(TokenProblem.otherUser),
      );
    });

    test('a key this build does not have', () async {
      final other = await TestSigner.create(kid: 'other', seed: 9);
      final token = await other.token(sub: user, iat: iat);
      await expectLater(verify(token), rejected(TokenProblem.unknownKey));
    });

    test('a known key id with another key behind it', () async {
      final forger = await TestSigner.create(seed: 9); // same kid 'test'
      final token = await forger.token(
        sub: user,
        iat: iat,
        tiers: [('lifetime', null)],
      );
      await expectLater(verify(token), rejected(TokenProblem.badSignature));
    });

    test('an edited payload (Free made Pro)', () async {
      final token = await signer.token(sub: user, iat: iat);
      final signature = token.split('.')[1];
      final edited = signer.claims(
        sub: user,
        iat: iat,
        tiers: [('lifetime', null)],
      );
      final body = base64Url
          .encode(utf8.encode(jsonEncode(edited)))
          .replaceAll('=', '');
      await expectLater(
        verify('$body.$signature'),
        rejected(TokenProblem.badSignature),
      );
    });

    test('an edited signature', () async {
      final token = await signer.token(sub: user, iat: iat);
      final last = token[token.length - 2] == 'A' ? 'B' : 'A';
      final edited =
          '${token.substring(0, token.length - 2)}$last${token[token.length - 1]}';
      await expectLater(verify(edited), rejected(TokenProblem.badSignature));
    });

    test('not a token', () async {
      for (final text in [
        '',
        'abc',
        'a.b.c',
        '!!!.???',
        '${base64Url.encode(utf8.encode('not json'))}.${'A' * 86}',
      ]) {
        await expectLater(verify(text), rejected(TokenProblem.malformed));
      }
    });

    test('signed, but not an entitlement of version 1', () async {
      final good = signer.claims(sub: user, iat: iat);
      for (final payload in [
        {...good, 'typ': 'something.else'},
        {...good, 'v': 2},
        {...good, 'iat': 'yesterday'},
        {...good}..remove('tiers'),
        {
          ...good,
          'tiers': [
            {'tier': 'pro', 'until': 'soon'},
          ],
        },
      ]) {
        await expectLater(
          verify(await signer.sign(payload)),
          rejected(TokenProblem.malformed),
        );
      }
    });

    test('no keys built in: nothing is trusted', () async {
      final token = await signer.token(sub: user, iat: iat);
      await expectLater(
        verifyEntitlementToken(token, EntitlementKeys.none, userId: user),
        rejected(TokenProblem.unknownKey),
      );
    });
  });

  group('build keys', () {
    test('kid:key pairs, padded or not; bad entries left out', () {
      final key = signer.keySetting.split(':')[1];
      final keys = EntitlementKeys.parse(
        ' a:$key , b:$key= ,:$key, c:short, d, e:!!!',
      );
      expect(keys.keys.keys, unorderedEquals(['a', 'b']));
      expect(keys.keys['a'], signer.publicKey);
      expect(keys.isEmpty, isFalse);
    });

    test('none set: empty', () {
      expect(EntitlementKeys.parse('').isEmpty, isTrue);
      expect(EntitlementKeys.fromEnvironment().isEmpty, isTrue);
    });

    test('a token verifies with keys read from the setting', () async {
      final keys = EntitlementKeys.parse(signer.keySetting);
      final grant = await verifyEntitlementToken(
        await signer.token(sub: user, iat: iat, tiers: [('lifetime', null)]),
        keys,
        userId: user,
      );
      expect(grant.tierAt(iat), Tier.lifetime);
    });
  });
}
