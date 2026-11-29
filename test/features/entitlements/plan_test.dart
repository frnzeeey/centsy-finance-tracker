import 'dart:async';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_providers.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/entitlements/application/plan_providers.dart';
import 'package:centsy_finance_tracker/features/entitlements/application/plan_service.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_api.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_store.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entitlement_signer.dart';
import '../../support/fake_auth_service.dart';

/// The signed-in account's plan (M6.2, ADR-056): kept tokens verified
/// again, checks with the server, when the app asks by itself, and the
/// plan reaching EntitlementService.
void main() {
  late TestSigner signer;
  late FixedClock clock;
  late FakeEntitlementApi api;
  late MemoryEntitlementStore store;
  const user = 'user-1';

  DateTime now() =>
      DateTime.fromMillisecondsSinceEpoch(clock.nowMillis(), isUtc: true);
  DateTime days(int n) => now().add(Duration(days: n));

  setUpAll(() async => signer = await TestSigner.create());
  setUp(() {
    clock = FixedClock(DateTime.utc(2026, 12, 1, 9).millisecondsSinceEpoch);
    api = FakeEntitlementApi(signer, clock: clock);
    store = MemoryEntitlementStore();
  });

  group('PlanService', () {
    String? signedIn = user;
    setUp(() => signedIn = user);

    PlanService service({EntitlementApi? withApi, EntitlementStore? keep}) =>
        PlanService(
          store: keep ?? store,
          keys: signer.keys,
          currentUserId: () => signedIn,
          api: withApi ?? api,
        );

    test('check asks, verifies and keeps the token', () async {
      api.tiers = [('pro', days(21))];
      final grant = await service().check();
      expect(grant.tierAt(now()), Tier.pro);
      expect(store.entitlement?.userId, user);
      expect(store.entitlement?.token, grant.token);
      expect((await service().cached())?.tierAt(now()), Tier.pro);
    });

    test('a kept token for another account is not used', () async {
      store.entitlement = (
        userId: 'user-2',
        token: await signer.token(
          sub: 'user-2',
          iat: now(),
          tiers: [('lifetime', null)],
        ),
      );
      expect(await service().cached(), isNull);
    });

    test('a kept token that says another account is not used', () async {
      // The cache claims user-1 but the signed token is user-2's.
      store.entitlement = (
        userId: user,
        token: await signer.token(
          sub: 'user-2',
          iat: now(),
          tiers: [('lifetime', null)],
        ),
      );
      expect(await service().cached(), isNull);
    });

    test('an edited kept token is not used', () async {
      final token = await signer.token(sub: user, iat: now());
      store.entitlement = (userId: user, token: '${token}x');
      expect(await service().cached(), isNull);
    });

    test('unreadable storage counts as nothing kept', () async {
      expect(await service(keep: _BrokenStore()).cached(), isNull);
    });

    test('signed out: nothing is read or asked', () async {
      signedIn = null;
      store.entitlement = (
        userId: user,
        token: await signer.token(sub: user, iat: now()),
      );
      expect(await service().cached(), isNull);
      await expectLater(
        service().check(),
        throwsA(
          isA<EntitlementFailure>().having(
            (f) => f.problem,
            'problem',
            EntitlementProblem.signedOut,
          ),
        ),
      );
      expect(api.calls, 0);
    });

    test('an answer it cannot verify is refused and nothing changes', () async {
      final kept = await signer.token(sub: user, iat: now());
      store.entitlement = (userId: user, token: kept);
      final forger = await TestSigner.create(seed: 9);
      api.answer = await forger.token(
        sub: user,
        iat: now(),
        tiers: [('lifetime', null)],
      );
      await expectLater(
        service().check(),
        throwsA(
          isA<EntitlementFailure>().having(
            (f) => f.problem,
            'problem',
            EntitlementProblem.untrusted,
          ),
        ),
      );
      expect(store.entitlement?.token, kept);
    });

    test("another account's answer is refused", () async {
      api.userId = 'user-2';
      await expectLater(service().check(), throwsA(isA<EntitlementFailure>()));
      expect(store.entitlement, isNull);
    });

    test('switching accounts while asking keeps nothing', () async {
      final s = service();
      api.gate = Completer<void>();
      final checking = s.check();
      signedIn = 'user-2';
      api.gate!.complete();
      await expectLater(checking, throwsA(isA<EntitlementFailure>()));
      expect(store.entitlement, isNull);
    });

    test('a server failure is passed on and nothing changes', () async {
      api.problem = EntitlementProblem.offline;
      await expectLater(
        service().check(),
        throwsA(
          isA<EntitlementFailure>().having(
            (f) => f.problem,
            'problem',
            EntitlementProblem.offline,
          ),
        ),
      );
      expect(store.entitlement, isNull);
    });

    test('without a backend it cannot check', () {
      expect(
        PlanService(
          store: store,
          keys: signer.keys,
          currentUserId: () => user,
        ).canCheck,
        isFalse,
      );
      expect(service().canCheck, isTrue);
    });
  });

  group('PlanController', () {
    late FakeAuthService auth;

    ProviderContainer start({bool withApi = true}) {
      final container = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(clock),
          authServiceProvider.overrideWithValue(auth),
          entitlementStoreProvider.overrideWithValue(store),
          entitlementKeysProvider.overrideWithValue(signer.keys),
          entitlementApiProvider.overrideWithValue(withApi ? api : null),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    /// Lets the sign-in stream, the kept token and any check settle.
    Future<PlanState> settle(ProviderContainer c) async {
      c.listen(planControllerProvider, (_, _) {});
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      return c.read(planControllerProvider);
    }

    setUp(
      () => auth = FakeAuthService(
        account: const SignedInAccount(userId: user, email: 'a@example.com'),
      ),
    );

    test('signed out: Free, nothing read or asked', () async {
      auth = FakeAuthService();
      final c = start();
      final state = await settle(c);
      expect(state.grant, isNull);
      expect(c.read(planTierProvider), Tier.free);
      expect(api.calls, 0);
    });

    test('nothing kept: asks once by itself', () async {
      api.tiers = [('lifetime', null)];
      final c = start();
      final state = await settle(c);
      expect(api.calls, 1);
      expect(state.grant?.tierAt(now()), Tier.lifetime);
      expect(c.read(planTierProvider), Tier.lifetime);
      expect(c.read(entitlementServiceProvider).tier, Tier.lifetime);
      expect(store.entitlement, isNotNull);
    });

    test('a kept Free token: no network call, even when due', () async {
      store.entitlement = (
        userId: user,
        token: await signer.token(sub: user, iat: days(-3)),
      );
      final c = start();
      final state = await settle(c);
      expect(api.calls, 0);
      expect(state.grant, isNotNull);
      expect(c.read(planTierProvider), Tier.free);
    });

    test('a kept paid token not yet due: used offline, not asked', () async {
      store.entitlement = (
        userId: user,
        token: await signer.token(
          sub: user,
          iat: now(),
          tiers: [('pro', days(21))],
        ),
      );
      final c = start();
      await settle(c);
      expect(api.calls, 0);
      expect(c.read(planTierProvider), Tier.pro);
      expect(
        c.read(entitlementServiceProvider).allows(Feature.cloudSync),
        true,
      );
    });

    test('a kept paid token that is due: asked again', () async {
      store.entitlement = (
        userId: user,
        token: await signer.token(
          sub: user,
          iat: days(-2),
          tiers: [('pro', days(19))],
        ),
      );
      api.tiers = const []; // The subscription ended.
      final c = start();
      final state = await settle(c);
      expect(api.calls, 1);
      expect(state.grant?.paid, isFalse);
      expect(c.read(planTierProvider), Tier.free);
    });

    test('offline: the kept plan stays, with the problem', () async {
      store.entitlement = (
        userId: user,
        token: await signer.token(
          sub: user,
          iat: days(-2),
          tiers: [('pro', days(19))],
        ),
      );
      api.problem = EntitlementProblem.offline;
      final c = start();
      final state = await settle(c);
      expect(api.calls, 1);
      expect(state.problem, EntitlementProblem.offline);
      expect(state.checking, isFalse);
      expect(c.read(planTierProvider), Tier.pro);
    });

    test('past its offline limit a kept Pro token is Free', () async {
      store.entitlement = (
        userId: user,
        token: await signer.token(
          sub: user,
          iat: days(-30),
          tiers: [('pro', days(-9))],
        ),
      );
      api.problem = EntitlementProblem.offline;
      final c = start();
      await settle(c);
      expect(c.read(planTierProvider), Tier.free);
    });

    test('check on demand; one request for taps in a row', () async {
      store.entitlement = (
        userId: user,
        token: await signer.token(sub: user, iat: now()),
      );
      final c = start();
      await settle(c);
      expect(api.calls, 0);
      api.tiers = [('pro', days(21))];
      api.gate = Completer<void>();
      final controller = c.read(planControllerProvider.notifier);
      final first = controller.check();
      final second = controller.check();
      expect(c.read(planControllerProvider).checking, isTrue);
      api.gate!.complete();
      await Future.wait([first, second]);
      expect(api.calls, 1);
      expect(c.read(planControllerProvider).checking, isFalse);
      expect(c.read(planTierProvider), Tier.pro);
    });

    test('signing out drops the plan; signing in reads it again', () async {
      api.tiers = [('lifetime', null)];
      final c = start();
      await settle(c);
      expect(c.read(planTierProvider), Tier.lifetime);
      await auth.signOut();
      await settle(c);
      expect(c.read(planTierProvider), Tier.free);
      await auth.verifyCode('a@example.com', auth.validCode);
      await settle(c);
      expect(c.read(planTierProvider), Tier.lifetime);
      expect(api.calls, 1, reason: 'the kept token is used again');
    });

    group('opening Account (M6.4, ADR-060)', () {
      Future<void> keep(DateTime iat, [List<(String, DateTime?)>? t]) async =>
          store.entitlement = (
            userId: user,
            token: await signer.token(sub: user, iat: iat, tiers: t ?? []),
          );
      final hours = PlanController.staleAfter;

      test('a kept Free token an hour old: asked, Pro bought elsewhere '
          'arrives', () async {
        await keep(now().subtract(hours));
        final c = start();
        await settle(c);
        expect(api.calls, 0, reason: 'starting the app stays offline');
        api.tiers = [('pro', days(21))];
        await c.read(planControllerProvider.notifier).checkIfStale();
        expect(api.calls, 1);
        expect(c.read(planTierProvider), Tier.pro);
      });

      test('a kept Free token under an hour old: not asked', () async {
        await keep(now().subtract(hours - const Duration(minutes: 1)));
        final c = start();
        await settle(c);
        await c.read(planControllerProvider.notifier).checkIfStale();
        expect(api.calls, 0);
      });

      test('lifetime an hour old: asked (a subscription may follow)', () async {
        await keep(now().subtract(hours), [('lifetime', null)]);
        final c = start();
        await settle(c);
        await c.read(planControllerProvider.notifier).checkIfStale();
        expect(api.calls, 1);
      });

      test('Pro not yet due: not asked, however old', () async {
        await keep(days(-1).add(const Duration(minutes: 1)), [
          ('pro', days(20)),
        ]);
        final c = start();
        await settle(c);
        await c.read(planControllerProvider.notifier).checkIfStale();
        expect(api.calls, 0);
      });

      test('nothing kept: the first check is not repeated', () async {
        final c = start();
        final controller = c.read(planControllerProvider.notifier);
        await controller.checkIfStale();
        await settle(c);
        expect(api.calls, 1);
      });

      test('a failed check counts as asked: no retry for an hour', () async {
        api.problem = EntitlementProblem.offline;
        final c = start();
        await settle(c);
        expect(api.calls, 1);
        final controller = c.read(planControllerProvider.notifier);
        await controller.checkIfStale();
        expect(api.calls, 1);
        clock.advance(hours);
        api.problem = null;
        await controller.checkIfStale();
        expect(api.calls, 2);
        expect(c.read(planControllerProvider).problem, isNull);
      });

      test('signed out or without a backend: never asked', () async {
        auth = FakeAuthService();
        var c = start();
        await settle(c);
        await c.read(planControllerProvider.notifier).checkIfStale();
        c.dispose();
        auth = FakeAuthService(
          account: const SignedInAccount(userId: user, email: 'a@example.com'),
        );
        await keep(days(-3));
        c = start(withApi: false);
        await settle(c);
        await c.read(planControllerProvider.notifier).checkIfStale();
        expect(api.calls, 0);
      });
    });

    test('without a backend: the kept plan, never a check', () async {
      store.entitlement = (
        userId: user,
        token: await signer.token(
          sub: user,
          iat: days(-2),
          tiers: [('lifetime', null)],
        ),
      );
      final c = start(withApi: false);
      await settle(c);
      expect(c.read(planTierProvider), Tier.lifetime);
      expect(api.calls, 0);
    });
  });
}

final class _BrokenStore implements EntitlementStore {
  @override
  Future<CachedEntitlement?> read() async => throw StateError('locked');
  @override
  Future<void> write(CachedEntitlement entitlement) async {}
  @override
  Future<void> clear() async {}
}
