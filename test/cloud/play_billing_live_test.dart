@Tags(['cloud'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:centsy_finance_tracker/features/entitlements/application/plan_service.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/billing_api.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_api.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_store.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_token.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'cloud_support.dart';
import 'fake_google_play.dart';

/// Play Billing against the real local Supabase (M6.3, ADR-057): the
/// `billing-play` function verifying purchases with (a fake) Google Play
/// and recording them, the plan token showing them, and
/// `billing-play-rtdn` following Play's notifications: renewal, grace,
/// hold, expiry and refunds.
///
/// Needs the local Play settings and signing key
/// (`dart run tool/entitlement_dev_key.dart`, then restart Supabase) and
/// the public key in `CENTSY_ENTITLEMENT_KEYS`. Runs a fake Google Play on
/// port 54390 of this machine; run the cloud tests with --concurrency=1.
void main() {
  final cloud = Cloud.fromEnvironment();
  final keys = EntitlementKeys.parse(
    Platform.environment['CENTSY_ENTITLEMENT_KEYS'] ?? '',
  );
  final skip =
      cloud.skip ??
      (keys.isEmpty
          ? 'set CENTSY_ENTITLEMENT_KEYS (tool/entitlement_dev_key.dart)'
          : null);
  late FakeGooglePlay play;

  setUpAll(() async {
    Cloud.useRealNetwork();
    if (skip == null) play = await FakeGooglePlay.start();
  });
  tearDownAll(() async {
    if (skip == null) await play.close();
  });

  final now = DateTime.now().toUtc();
  var serial = 0;
  String newToken(String tag) =>
      'play-$tag-${now.microsecondsSinceEpoch}-${serial++}';

  Future<({String id, BillingApi billing, EntitlementApi plan})> user(
    String tag,
  ) async {
    final auth = await cloud.signIn(Cloud.newEmail(tag));
    final billing = SupabaseBillingApi(cloud.config!, auth.accessToken);
    final plan = SupabaseEntitlementApi(cloud.config!, auth.accessToken);
    addTearDown(billing.close);
    addTearDown(plan.close);
    return (id: auth.account!.userId, billing: billing, plan: plan);
  }

  Future<Tier> tierOf(
    ({String id, BillingApi billing, EntitlementApi plan}) u,
  ) async {
    final grant = await verifyEntitlementToken(
      await u.plan.fetchToken(),
      keys,
      userId: u.id,
    );
    return grant.tierAt(DateTime.now().toUtc());
  }

  Matcher fails(BillingProblem p) =>
      throwsA(isA<BillingFailure>().having((f) => f.problem, 'problem', p));

  /// Posts [note] as Pub/Sub signed push does, with [token] (by default a
  /// valid one from the fake Google) as the bearer; [token] '' sends none.
  Future<http.Response> notify(Map<String, Object?> note, {String? token}) {
    final bearer = token ?? play.pushToken();
    return http.post(
      Uri.parse('${cloud.config!.url}/functions/v1/billing-play-rtdn'),
      headers: {
        'Content-Type': 'application/json',
        if (bearer.isNotEmpty) 'Authorization': 'Bearer $bearer',
      },
      body: jsonEncode({
        'message': {
          'data': base64.encode(
            utf8.encode(
              jsonEncode({'packageName': FakeGooglePlay.package, ...note}),
            ),
          ),
          'messageId': '1',
        },
        'subscription': 'projects/test/subscriptions/rtdn',
      }),
    );
  }

  Map<String, Object?> subNote(String token, int type) => {
    'subscriptionNotification': {
      'version': '1.0',
      'notificationType': type,
      'purchaseToken': token,
      'subscriptionId': 'centsy_pro_monthly',
    },
  };

  group('buying', () {
    test('a subscription made for this account: recorded, acknowledged, '
        'Pro in the plan token', () async {
      final u = await user('play-sub');
      final token = newToken('sub');
      play.subscription(
        token,
        expiry: now.add(const Duration(days: 30)),
        accountRef: accountRef(u.id),
      );
      expect(await tierOf(u), Tier.free);
      expect(
        await u.billing.verifyPlay('centsy_pro_monthly', token),
        PurchaseVerdict.recorded,
      );
      expect(play.acknowledged, contains(token));
      expect(await tierOf(u), Tier.pro);
      // Again (restore): the same purchase, still this account's, and not
      // acknowledged twice.
      expect(
        await u.billing.verifyPlay('centsy_pro_monthly', token),
        PurchaseVerdict.recorded,
      );
      expect(play.acknowledged.where((t) => t == token), hasLength(1));
      // Only the token's hash is kept.
      final hash = sha256.convert(utf8.encode(token)).toString();
      await Cloud.sql(
        r'do $$ begin if not exists (select 1 from centsy_billing.entitlements '
        "where store_ref = '$hash' and user_id = '${u.id}' and source = 'play' "
        "and tier = 'pro' and store_state = 'active') "
        'or exists (select 1 from centsy_billing.entitlements '
        "where store_ref = '$token') "
        "then raise exception 'not recorded as expected'; end if; end \$\$",
      );
    }, skip: skip);

    test('lifetime', () async {
      final u = await user('play-life');
      final token = newToken('life');
      play.product(token, accountRef: accountRef(u.id));
      expect(
        await u.billing.verifyPlay('centsy_lifetime', token),
        PurchaseVerdict.recorded,
      );
      expect(play.acknowledged, contains(token));
      expect(await tierOf(u), Tier.lifetime);
    }, skip: skip);

    test('bought on Android, Pro on a device with no store through the '
        'account (M6.4, ADR-060)', () async {
      // The phone: signs in and buys.
      final email = Cloud.newEmail('play-windows');
      final phone = await cloud.signIn(email);
      final phoneBilling = SupabaseBillingApi(cloud.config!, phone.accessToken);
      addTearDown(phoneBilling.close);
      final token = newToken('windows');
      play.subscription(
        token,
        expiry: now.add(const Duration(days: 30)),
        accountRef: accountRef(phone.account!.userId),
      );
      // The Windows app: the same account, its own session, no store.
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      final windows = await cloud.signIn(email);
      expect(windows.account!.userId, phone.account!.userId);
      final windowsApi = SupabaseEntitlementApi(
        cloud.config!,
        windows.accessToken,
      );
      addTearDown(windowsApi.close);
      final store = MemoryEntitlementStore();
      final plan = PlanService(
        store: store,
        keys: keys,
        currentUserId: () => windows.account?.userId,
        api: windowsApi,
      );
      expect((await plan.check()).tierAt(DateTime.now().toUtc()), Tier.free);
      expect(
        await phoneBilling.verifyPlay('centsy_pro_monthly', token),
        PurchaseVerdict.recorded,
      );
      final grant = await plan.check();
      expect(grant.tierAt(DateTime.now().toUtc()), Tier.pro);
      // Kept, and trusted offline from then on.
      final kept = await plan.cached();
      expect(kept?.tierAt(DateTime.now().toUtc()), Tier.pro);
    }, skip: skip);

    test('a purchase made in the app for another account is refused', () async {
      final u = await user('play-ref');
      final token = newToken('ref');
      play.subscription(
        token,
        expiry: now.add(const Duration(days: 30)),
        accountRef: accountRef('someone-else'),
      );
      await expectLater(
        u.billing.verifyPlay('centsy_pro_monthly', token),
        fails(BillingProblem.otherAccount),
      );
      expect(play.acknowledged, isNot(contains(token)));
      expect(await tierOf(u), Tier.free);
    }, skip: skip);

    test('a purchase another account recorded first is refused (no '
        'sharing one purchase)', () async {
      final a = await user('play-own-a');
      final b = await user('play-own-b');
      final token = newToken('own');
      // Redeemed outside the app (a promo code): no account reference.
      play.product(token);
      expect(
        await a.billing.verifyPlay('centsy_lifetime', token),
        PurchaseVerdict.recorded,
      );
      await expectLater(
        b.billing.verifyPlay('centsy_lifetime', token),
        fails(BillingProblem.otherAccount),
      );
      expect(await tierOf(a), Tier.lifetime);
      expect(await tierOf(b), Tier.free);
    }, skip: skip);

    test('pending payment: nothing recorded until paid', () async {
      final u = await user('play-pending');
      final token = newToken('pending');
      play.subscription(
        token,
        state: 'PENDING',
        expiry: now.add(const Duration(days: 30)),
        accountRef: accountRef(u.id),
      );
      expect(
        await u.billing.verifyPlay('centsy_pro_monthly', token),
        PurchaseVerdict.pending,
      );
      expect(play.acknowledged, isNot(contains(token)));
      expect(await tierOf(u), Tier.free);
      play.subscription(
        token,
        expiry: now.add(const Duration(days: 30)),
        accountRef: accountRef(u.id),
      );
      expect(
        await u.billing.verifyPlay('centsy_pro_monthly', token),
        PurchaseVerdict.recorded,
      );
      expect(await tierOf(u), Tier.pro);
    }, skip: skip);

    test('unknown products and purchases Play does not know', () async {
      final u = await user('play-bad');
      await expectLater(
        u.billing.verifyPlay('centsy_free_money', newToken('x')),
        fails(BillingProblem.invalid),
      );
      await expectLater(
        u.billing.verifyPlay('centsy_pro_monthly', newToken('unknown')),
        fails(BillingProblem.invalid),
      );
      expect(await tierOf(u), Tier.free);
    }, skip: skip);

    test('signed out: refused', () async {
      final response = await http.post(
        Uri.parse('${cloud.config!.url}/functions/v1/billing-play'),
        headers: {
          'apikey': cloud.config!.anonKey,
          'Authorization': 'Bearer ${cloud.config!.anonKey}',
        },
        body: jsonEncode({
          'productId': 'centsy_lifetime',
          'purchaseToken': newToken('anon'),
        }),
      );
      expect(response.statusCode, 401);
    }, skip: skip);
  });

  group('notifications', () {
    // Signed push (M7.6, F3): anything but a valid Google token for this
    // function and push account is refused before Play is asked.
    for (final (name, token) in <(String, String Function())>[
      ('no token', () => ''),
      ('not a token', () => 'not-a-jwt'),
      (
        'signed by a key Google does not publish',
        () => play.pushToken(forged: true),
      ),
      ('an unknown key id', () => play.pushToken(kid: 'other')),
      ('another audience', () => play.pushToken(audience: 'someone-else')),
      ('another account', () => play.pushToken(email: 'x@evil.example')),
      ('an unverified email', () => play.pushToken(emailVerified: false)),
      ('another issuer', () => play.pushToken(issuer: 'https://evil.example')),
      ('expired', () => play.pushToken(expires: const Duration(minutes: -5))),
    ]) {
      test('$name: refused, nothing read', () async {
        final before = play.signIns;
        final response = await notify(
          subNote(newToken('x'), 2),
          token: token(),
        );
        expect(response.statusCode, 401);
        expect(play.signIns, before);
      }, skip: skip);
    }

    test('canceled stays Pro until the period ends; expired is Free', () async {
      final u = await user('rtdn-expire');
      final token = newToken('expire');
      final ref = accountRef(u.id);
      play.subscription(
        token,
        expiry: now.add(const Duration(days: 30)),
        accountRef: ref,
      );
      await u.billing.verifyPlay('centsy_pro_monthly', token);
      play.subscription(
        token,
        state: 'CANCELED',
        expiry: now.add(const Duration(days: 30)),
        accountRef: ref,
        acknowledgedAlready: true,
      );
      expect((await notify(subNote(token, 3))).statusCode, 200); // CANCELED
      expect(await tierOf(u), Tier.pro);
      play.subscription(
        token,
        state: 'EXPIRED',
        expiry: now.subtract(const Duration(minutes: 1)),
        accountRef: ref,
        acknowledgedAlready: true,
      );
      expect((await notify(subNote(token, 13))).statusCode, 200); // EXPIRED
      expect(await tierOf(u), Tier.free);
    }, skip: skip);

    test('billing grace keeps Pro; on hold ends it; recovered brings it '
        'back', () async {
      final u = await user('rtdn-grace');
      final token = newToken('grace');
      final ref = accountRef(u.id);
      play.subscription(
        token,
        expiry: now.add(const Duration(days: 1)),
        accountRef: ref,
      );
      await u.billing.verifyPlay('centsy_pro_monthly', token);
      play.subscription(
        token,
        state: 'IN_GRACE_PERIOD',
        expiry: now.subtract(const Duration(hours: 1)),
        accountRef: ref,
        acknowledgedAlready: true,
      );
      expect((await notify(subNote(token, 6))).statusCode, 200);
      expect(await tierOf(u), Tier.pro);
      play.subscription(
        token,
        state: 'ON_HOLD',
        expiry: now.subtract(const Duration(hours: 1)),
        accountRef: ref,
        acknowledgedAlready: true,
      );
      expect((await notify(subNote(token, 5))).statusCode, 200);
      expect(await tierOf(u), Tier.free);
      play.subscription(
        token,
        expiry: now.add(const Duration(days: 30)),
        accountRef: ref,
        acknowledgedAlready: true,
      );
      expect((await notify(subNote(token, 1))).statusCode, 200); // RECOVERED
      expect(await tierOf(u), Tier.pro);
    }, skip: skip);

    test('a refund (voided purchase) ends lifetime for good', () async {
      final u = await user('rtdn-void');
      final token = newToken('void');
      play.product(token, accountRef: accountRef(u.id));
      await u.billing.verifyPlay('centsy_lifetime', token);
      expect(await tierOf(u), Tier.lifetime);
      final response = await notify({
        'voidedPurchaseNotification': {
          'purchaseToken': token,
          'orderId': 'GPA.1',
          'productType': 2,
          'refundType': 1,
        },
      });
      expect(response.statusCode, 200);
      expect(await tierOf(u), Tier.free);
      // Restoring it again does not bring it back.
      expect(
        await u.billing.verifyPlay('centsy_lifetime', token),
        PurchaseVerdict.recorded,
      );
      expect(await tierOf(u), Tier.free);
    }, skip: skip);

    test('a revoked subscription ends at once', () async {
      final u = await user('rtdn-revoke');
      final token = newToken('revoke');
      play.subscription(
        token,
        expiry: now.add(const Duration(days: 30)),
        accountRef: accountRef(u.id),
      );
      await u.billing.verifyPlay('centsy_pro_monthly', token);
      expect((await notify(subNote(token, 12))).statusCode, 200);
      expect(await tierOf(u), Tier.free);
    }, skip: skip);

    test('a switch to yearly or monthly: the new purchase is recorded for '
        'the account of the one it replaces and acknowledged, with the app '
        'closed (M6.5)', () async {
      final u = await user('rtdn-switch');
      final ref = accountRef(u.id);
      final monthly = newToken('switch-old');
      play.subscription(
        monthly,
        expiry: now.add(const Duration(days: 10)),
        accountRef: ref,
      );
      await u.billing.verifyPlay('centsy_pro_monthly', monthly);
      // Play replaces it: the old one ends, the new one is linked to it.
      play.subscription(
        monthly,
        state: 'EXPIRED',
        expiry: now.subtract(const Duration(minutes: 1)),
        accountRef: ref,
        acknowledgedAlready: true,
      );
      final yearly = newToken('switch-new');
      play.subscription(
        yearly,
        product: 'centsy_pro_yearly',
        expiry: now.add(const Duration(days: 375)),
        accountRef: ref,
        linked: monthly,
      );
      expect((await notify(subNote(monthly, 13))).statusCode, 200); // EXPIRED
      final response = await notify({
        'subscriptionNotification': {
          'version': '1.0',
          'notificationType': 4, // PURCHASED
          'purchaseToken': yearly,
          'subscriptionId': 'centsy_pro_yearly',
        },
      });
      expect(response.statusCode, 200);
      expect(jsonDecode(response.body), containsPair('replaced', true));
      expect(play.acknowledged, contains(yearly));
      expect(await tierOf(u), Tier.pro);
      // Its own notifications now follow it like any recorded purchase.
      play.subscription(
        yearly,
        product: 'centsy_pro_yearly',
        state: 'EXPIRED',
        expiry: now.subtract(const Duration(minutes: 1)),
        accountRef: ref,
        acknowledgedAlready: true,
        linked: monthly,
      );
      expect((await notify(subNote(yearly, 13))).statusCode, 200);
      expect(await tierOf(u), Tier.free);
    }, skip: skip);

    test('a replacement made for another account is left alone', () async {
      final u = await user('rtdn-switch-a');
      final other = await user('rtdn-switch-b');
      final old = newToken('switch-a');
      play.subscription(
        old,
        expiry: now.add(const Duration(days: 10)),
        accountRef: accountRef(u.id),
      );
      await u.billing.verifyPlay('centsy_pro_monthly', old);
      final theirs = newToken('switch-b');
      play.subscription(
        theirs,
        product: 'centsy_pro_yearly',
        expiry: now.add(const Duration(days: 375)),
        accountRef: accountRef(other.id),
        linked: old,
      );
      final response = await notify(subNote(theirs, 4));
      expect(
        jsonDecode(response.body),
        containsPair('ignored', 'other_account'),
      );
      expect(play.acknowledged, isNot(contains(theirs)));
      expect(await tierOf(other), Tier.free);
    }, skip: skip);

    test('purchases no account recorded, tests and other apps are left '
        'alone', () async {
      // A subscription is read from Play once, in case it replaces a
      // recorded one (M6.5); Play doesn't know this one.
      final nobody = await notify(subNote(newToken('nobody'), 4));
      expect(nobody.statusCode, 200);
      expect(jsonDecode(nobody.body), contains('ignored'));
      final before = play.signIns;
      expect(
        (await notify({
          'testNotification': {'version': '1.0'},
        })).statusCode,
        200,
      );
      final other = await http.post(
        Uri.parse('${cloud.config!.url}/functions/v1/billing-play-rtdn'),
        headers: {'Authorization': 'Bearer ${play.pushToken()}'},
        body: jsonEncode({
          'message': {
            'data': base64.encode(
              utf8.encode(jsonEncode({'packageName': 'com.example'})),
            ),
          },
        }),
      );
      expect(other.statusCode, 200);
      expect(play.signIns, before);
    }, skip: skip);
  });
}
