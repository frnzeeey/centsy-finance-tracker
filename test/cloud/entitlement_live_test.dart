@Tags(['cloud'])
library;

import 'dart:io';

import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_api.dart';
import 'package:centsy_finance_tracker/features/entitlements/application/plan_service.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_api.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_store.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_token.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'cloud_support.dart';

/// Entitlements against the real local Supabase (M6.2, ADR-056): the
/// `entitlement` Edge Function signing what the database says, the app
/// verifying it with the build's public key, and the server's gate on
/// sync and backup uploads.
///
/// Needs the local signing key (`dart run tool/entitlement_dev_key.dart`,
/// then restart Supabase) and its public key in `CENTSY_ENTITLEMENT_KEYS`.
/// It turns the server's gate on for a moment, so run the cloud tests one
/// file at a time (`--concurrency=1`).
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

  setUpAll(Cloud.useRealNetwork);

  Future<({String userId, Future<String> Function() token})> user(
    String tag,
  ) async {
    final auth = await cloud.signIn(Cloud.newEmail(tag));
    return (userId: auth.account!.userId, token: auth.accessToken);
  }

  SupabaseEntitlementApi api(Future<String> Function() token) {
    final a = SupabaseEntitlementApi(cloud.config!, token);
    addTearDown(a.close);
    return a;
  }

  Future<void> grant(String userId, String tier, {String? expires}) =>
      Cloud.sql(
        'insert into centsy_billing.entitlements '
        '(user_id, tier, source, product_id, expires_at) values '
        "('$userId', '$tier', 'server', 'test_$tier', "
        "${expires == null ? 'null' : "now() + interval '$expires'"})",
      );

  int secondsNow() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  test('signed out, nothing is signed', () async {
    final response = await http.post(
      Uri.parse('${cloud.config!.url}/functions/v1/entitlement'),
      headers: {
        'apikey': cloud.config!.anonKey,
        'Authorization': 'Bearer ${cloud.config!.anonKey}',
      },
    );
    expect(response.statusCode, 401);
    expect(response.body, isNot(contains('.')));
  }, skip: skip);

  test('Free: a signed token for that account with no tiers', () async {
    final u = await user('ent-free');
    final token = await api(u.token).fetchToken();
    final g = await verifyEntitlementToken(token, keys, userId: u.userId);
    expect(g.tiers, isEmpty);
    expect(g.tierAt(DateTime.now().toUtc()), Tier.free);
    expect(g.refreshAfter.difference(g.issuedAt), const Duration(days: 1));
    expect(
      (g.issuedAt.millisecondsSinceEpoch ~/ 1000 - secondsNow()).abs(),
      lessThan(120),
    );
    // Not usable as another account's.
    final other = await user('ent-other');
    await expectLater(
      verifyEntitlementToken(token, keys, userId: other.userId),
      throwsA(isA<TokenRejected>()),
    );
  }, skip: skip);

  test('Pro and lifetime as the database records them', () async {
    final u = await user('ent-pro');
    await grant(u.userId, 'pro', expires: '30 days');
    var g = await verifyEntitlementToken(
      await api(u.token).fetchToken(),
      keys,
      userId: u.userId,
    );
    expect(g.tierAt(DateTime.now().toUtc()), Tier.pro);
    final until = g.until(Tier.pro)!.millisecondsSinceEpoch ~/ 1000;
    expect((until - (secondsNow() + 21 * 86400)).abs(), lessThan(120));

    await grant(u.userId, 'lifetime');
    g = await verifyEntitlementToken(
      await api(u.token).fetchToken(),
      keys,
      userId: u.userId,
    );
    expect(g.tiers.map((t) => t.tier), [Tier.pro, Tier.lifetime]);
  }, skip: skip);

  test('the plan service checks and keeps it end to end', () async {
    final u = await user('ent-service');
    await grant(u.userId, 'lifetime');
    final store = MemoryEntitlementStore();
    final service = PlanService(
      store: store,
      keys: keys,
      currentUserId: () => u.userId,
      api: api(u.token),
    );
    final g = await service.check();
    expect(g.tierAt(DateTime.now().toUtc()), Tier.lifetime);
    expect(
      (await service.cached())?.tierAt(DateTime.now().toUtc()),
      Tier.lifetime,
    );
    expect(store.entitlement?.userId, u.userId);
  }, skip: skip);

  test('the gate on: Free and lifetime have no cloud, Pro has', () async {
    final free = await user('ent-gate-free');
    final life = await user('ent-gate-life');
    final pro = await user('ent-gate-pro');
    await grant(life.userId, 'lifetime');
    await grant(pro.userId, 'pro', expires: '30 days');

    SupabaseSyncApi sync(Future<String> Function() token) {
      final s = SupabaseSyncApi(cloud.config!, token);
      addTearDown(s.close);
      return s;
    }

    final dir = Directory.systemTemp.createTempSync('centsy_ent_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/b.centsy')..writeAsBytesSync([1, 2, 3]);
    final name = CloudBackupNames.forTime(DateTime.now().toUtc());

    Future<SyncProblem?> pullProblem(Future<String> Function() token) async {
      try {
        await sync(token).pull(since: 0);
        return null;
      } on SyncFailure catch (e) {
        return e.problem;
      }
    }

    Future<CloudBackupProblem?> uploadProblem(
      ({String userId, Future<String> Function() token}) u,
    ) async {
      final api = SupabaseCloudBackupApi(
        cloud.config!,
        u.token,
        () => u.userId,
      );
      addTearDown(api.close);
      try {
        await api.upload(name, file);
        return null;
      } on CloudBackupFailure catch (e) {
        return e.problem;
      }
    }

    // Off (until M6.3): everyone syncs.
    expect(await pullProblem(free.token), isNull);

    await Cloud.sql('update centsy_billing.settings set enforce_cloud = true');
    addTearDown(
      () =>
          Cloud.sql('update centsy_billing.settings set enforce_cloud = false'),
    );
    expect(await pullProblem(free.token), SyncProblem.notIncluded);
    expect(await pullProblem(life.token), SyncProblem.notIncluded);
    expect(await pullProblem(pro.token), isNull);
    expect(await uploadProblem(free), CloudBackupProblem.notIncluded);
    expect(await uploadProblem(pro), isNull);
  }, skip: skip);
}
