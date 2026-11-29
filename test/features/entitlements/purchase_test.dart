import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_providers.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/entitlements/application/plan_providers.dart';
import 'package:centsy_finance_tracker/features/entitlements/application/purchase_providers.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/billing_api.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/billing_store.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_store.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entitlement_signer.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_billing.dart';

/// Buying and restoring in the store (M6.3, ADR-057): a purchase counts
/// only once the server recorded it and a new plan token shows it; the
/// store is told it was delivered only then.
void main() {
  late TestSigner signer;
  late FixedClock clock;
  late FakeEntitlementApi planApi;
  late FakeBillingStore store;
  late FakeBillingApi billing;
  late FakeAuthService auth;
  const user = 'user-1';

  DateTime now() =>
      DateTime.fromMillisecondsSinceEpoch(clock.nowMillis(), isUtc: true);

  setUpAll(() async => signer = await TestSigner.create());
  setUp(() {
    clock = FixedClock(DateTime.utc(2026, 12, 2, 9).millisecondsSinceEpoch);
    planApi = FakeEntitlementApi(signer, clock: clock);
    store = FakeBillingStore();
    billing = FakeBillingApi()
      ..onRecorded = (product) => planApi.tiers = [
        if (product == StoreItem.lifetime.productId)
          ('lifetime', null)
        else
          ('pro', now().add(const Duration(days: 21))),
      ];
    auth = FakeAuthService(
      account: const SignedInAccount(userId: user, email: 'a@example.com'),
    );
  });

  ProviderContainer start({bool withStore = true, bool withApi = true}) {
    final c = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(clock),
        authServiceProvider.overrideWithValue(auth),
        entitlementStoreProvider.overrideWithValue(MemoryEntitlementStore()),
        entitlementKeysProvider.overrideWithValue(signer.keys),
        entitlementApiProvider.overrideWithValue(planApi),
        billingStoreProvider.overrideWithValue(withStore ? store : null),
        billingApiProvider.overrideWithValue(withApi ? billing : null),
      ],
    );
    addTearDown(c.dispose);
    c.listen(purchaseControllerProvider, (_, _) {});
    return c;
  }

  Future<PurchaseState> settle(ProviderContainer c) async {
    for (var i = 0; i < 30; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    return c.read(purchaseControllerProvider);
  }

  PurchaseController controller(ProviderContainer c) =>
      c.read(purchaseControllerProvider.notifier);

  group('nothing to sell', () {
    test('no store (Windows): nothing offered, nothing asked', () async {
      final state = await settle(start(withStore: false));
      expect(state.available, isFalse);
      expect(store.restores, 0);
    });

    test('signed out: nothing offered (buying needs an account)', () async {
      auth = FakeAuthService();
      final state = await settle(start());
      expect(state.available, isFalse);
      expect(store.restores, 0);
      // No Play connection, so none of Play Billing's own logging (N5).
      expect(store.calls, 0, reason: 'the store is never touched');
    });

    test('no backend: nothing offered', () async {
      final state = await settle(start(withApi: false));
      expect(state.available, isFalse);
      expect(store.calls, 0, reason: 'the store is never touched');
    });

    test('Google Play unavailable on the device', () async {
      store.available = false;
      final state = await settle(start());
      expect(state.available, isFalse);
      expect(state.products, isEmpty);
    });
  });

  test('signed in: the products with store prices, and unfinished '
      'purchases looked for once', () async {
    final state = await settle(start());
    expect(state.available, isTrue);
    expect(state.products.map((p) => p.item), StoreItem.values);
    expect(state.products.first.price, '₱59.00');
    expect(store.restores, 1);
    expect(billing.verified, isEmpty);
    expect(state.notice, isNull);
  });

  group('buying', () {
    test('made for the account; confirmed, finished, then Pro', () async {
      final c = start();
      await settle(c);
      await controller(c).buy(c.read(purchaseControllerProvider).products[0]);
      expect(store.buys.single.item, StoreItem.proMonthly);
      expect(store.buys.single.accountRef, accountRef(user));
      expect(c.read(purchaseControllerProvider).busy, isTrue);
      expect(c.read(planTierProvider), Tier.free);

      store.emit([storePurchase('t1')]);
      final state = await settle(c);
      expect(billing.verified, ['t1']);
      expect(store.finished, ['t1']);
      expect(state.notice, PurchaseNotice.bought);
      expect(state.busy, isFalse);
      expect(c.read(planTierProvider), Tier.pro);
    });

    test('lifetime', () async {
      final c = start();
      await settle(c);
      await controller(c).buy(c.read(purchaseControllerProvider).products[2]);
      store.emit([storePurchase('t2', item: StoreItem.lifetime)]);
      await settle(c);
      expect(c.read(planTierProvider), Tier.lifetime);
    });

    test('server unreachable: kept unfinished, said so; confirmed at the '
        'next start', () async {
      billing.answers['t3'] = BillingProblem.offline;
      final c = start();
      await settle(c);
      store.emit([storePurchase('t3')]);
      final state = await settle(c);
      expect(state.notice, PurchaseNotice.offline);
      expect(store.finished, isEmpty);
      expect(c.read(planTierProvider), Tier.free);

      // Next start: Play still has it unfinished.
      billing.answers.remove('t3');
      store.owned = [storePurchase('t3', status: StorePurchaseStatus.restored)];
      final next = start();
      final later = await settle(next);
      expect(store.finished, ['t3']);
      expect(later.notice, PurchaseNotice.bought);
      expect(next.read(planTierProvider), Tier.pro);
    });

    test('made for another account: refused, never finished (Play refunds '
        'it)', () async {
      billing.answers['t4'] = BillingProblem.otherAccount;
      final c = start();
      await settle(c);
      store.emit([storePurchase('t4')]);
      final state = await settle(c);
      expect(state.notice, PurchaseNotice.otherAccount);
      expect(store.finished, isEmpty);
    });

    test('other server answers', () async {
      final c = start();
      await settle(c);
      for (final (problem, notice) in [
        (BillingProblem.invalid, PurchaseNotice.invalid),
        (BillingProblem.server, PurchaseNotice.failed),
        (BillingProblem.signedOut, PurchaseNotice.signedOut),
      ]) {
        billing.answers['p-${problem.name}'] = problem;
        store.emit([storePurchase('p-${problem.name}')]);
        expect((await settle(c)).notice, notice);
      }
      expect(store.finished, isEmpty);
    });

    test('waiting for payment: said so, not finished; paid later, '
        'confirmed', () async {
      final c = start();
      await settle(c);
      store.emit([storePurchase('t5', status: StorePurchaseStatus.pending)]);
      expect((await settle(c)).notice, PurchaseNotice.pending);
      expect(billing.verified, isEmpty);
      store.emit([storePurchase('t5')]);
      expect((await settle(c)).notice, PurchaseNotice.bought);
    });

    test('the server says pending: not finished', () async {
      billing.answers['t6'] = PurchaseVerdict.pending;
      final c = start();
      await settle(c);
      store.emit([storePurchase('t6')]);
      expect((await settle(c)).notice, PurchaseNotice.pending);
      expect(store.finished, isEmpty);
    });

    test('a pending purchase never paid: finished, nothing recorded', () async {
      billing.answers['t7'] = PurchaseVerdict.canceled;
      final c = start();
      await settle(c);
      store.emit([storePurchase('t7')]);
      expect((await settle(c)).notice, PurchaseNotice.canceled);
      expect(store.finished, ['t7']);
      expect(c.read(planTierProvider), Tier.free);
    });

    test('canceled or failed in the store', () async {
      final c = start();
      await settle(c);
      store.emit([
        storePurchase(
          'c1',
          status: StorePurchaseStatus.canceled,
          needsFinishing: false,
        ),
      ]);
      expect((await settle(c)).notice, PurchaseNotice.canceled);
      store.emit([storePurchase('e1', status: StorePurchaseStatus.error)]);
      expect((await settle(c)).notice, PurchaseNotice.storeError);
      expect(store.finished, ['e1']);
      expect(billing.verified, isEmpty);
    });

    test('the store would not start', () async {
      final c = start();
      await settle(c);
      store.buyStarts = false;
      await controller(c).buy(c.read(purchaseControllerProvider).products[0]);
      expect(
        c.read(purchaseControllerProvider).notice,
        PurchaseNotice.storeError,
      );
      expect(c.read(purchaseControllerProvider).busy, isFalse);
      store.buyError = StateError('already owned');
      await controller(c).buy(c.read(purchaseControllerProvider).products[0]);
      expect(
        c.read(purchaseControllerProvider).notice,
        PurchaseNotice.storeError,
      );
    });

    test('restored updates on the stream are left to restore', () async {
      final c = start();
      await settle(c);
      store.emit([storePurchase('r0', status: StorePurchaseStatus.restored)]);
      await settle(c);
      expect(billing.verified, isEmpty);
    });
  });

  group('at start', () {
    test('finished purchases are not sent again by themselves', () async {
      store.owned = [
        storePurchase(
          'old',
          status: StorePurchaseStatus.restored,
          needsFinishing: false,
        ),
      ];
      final state = await settle(start());
      expect(billing.verified, isEmpty);
      expect(state.notice, isNull);
    });

    test('an unreadable store is left alone', () async {
      store.restoreError = StateError('play busy');
      final state = await settle(start());
      expect(state.available, isTrue);
      expect(state.notice, isNull);
    });
  });

  group('restore purchases', () {
    test('what the store account owns is confirmed for this account', () async {
      final c = start();
      await settle(c);
      store.owned = [
        storePurchase(
          'own',
          item: StoreItem.lifetime,
          status: StorePurchaseStatus.restored,
          needsFinishing: false,
        ),
      ];
      await controller(c).restore();
      final state = await settle(c);
      expect(billing.verified, ['own']);
      expect(state.notice, PurchaseNotice.restored);
      expect(store.finished, isEmpty); // Already acknowledged.
      expect(c.read(planTierProvider), Tier.lifetime);
    });

    test('nothing owned', () async {
      final c = start();
      await settle(c);
      await controller(c).restore();
      expect(
        c.read(purchaseControllerProvider).notice,
        PurchaseNotice.nothingToRestore,
      );
    });

    test('says why nothing was restored, or that payment is pending', () async {
      final c = start();
      await settle(c);
      store.owned = [
        storePurchase('a', status: StorePurchaseStatus.restored),
        storePurchase('b', status: StorePurchaseStatus.restored),
      ];
      billing.answers
        ..['a'] = PurchaseVerdict.pending
        ..['b'] = BillingProblem.otherAccount;
      await controller(c).restore();
      expect(
        c.read(purchaseControllerProvider).notice,
        PurchaseNotice.otherAccount,
      );
      billing.answers['b'] = PurchaseVerdict.canceled;
      await controller(c).restore();
      expect(c.read(purchaseControllerProvider).notice, PurchaseNotice.pending);
    });

    test('one recorded is enough', () async {
      final c = start();
      await settle(c);
      store.owned = [
        storePurchase('x', status: StorePurchaseStatus.restored),
        storePurchase('y', status: StorePurchaseStatus.restored),
      ];
      billing.answers['x'] = BillingProblem.offline;
      await controller(c).restore();
      expect(
        c.read(purchaseControllerProvider).notice,
        PurchaseNotice.restored,
      );
    });

    test('the store failed', () async {
      final c = start();
      await settle(c);
      store.restoreError = StateError('no connection to Play');
      await controller(c).restore();
      final state = c.read(purchaseControllerProvider);
      expect(state.notice, PurchaseNotice.storeError);
      expect(state.busy, isFalse);
    });
  });

  group('switching between monthly and yearly (M6.5, ADR-061)', () {
    final ref = accountRef(user);

    StorePurchase owned(
      String token, {
      StoreItem item = StoreItem.proMonthly,
      String? account,
    }) => storePurchase(
      token,
      item: item,
      status: StorePurchaseStatus.restored,
      needsFinishing: false,
      accountRef: account ?? ref,
    );

    test("at start, the account's own subscription is known; another "
        "account's, or lifetime, is not", () async {
      store.owned = [owned('mine')];
      var state = await settle(start());
      expect(state.subscription?.token, 'mine');
      expect(state.subscribed, StoreItem.proMonthly);

      store.owned = [
        owned('theirs', account: accountRef('user-2')),
        owned('life', item: StoreItem.lifetime),
      ];
      state = await settle(start());
      expect(state.subscription, isNull);
    });

    test('Restore purchases finds it too', () async {
      final c = start();
      await settle(c);
      store.owned = [owned('later', item: StoreItem.proYearly)];
      await controller(c).restore();
      expect(
        c.read(purchaseControllerProvider).subscribed,
        StoreItem.proYearly,
      );
    });

    test('to yearly: replaced at once; confirmed and said so', () async {
      store.owned = [owned('month')];
      final c = start();
      final before = await settle(c);
      await controller(c).switchTo(before.products[1]);
      expect(store.switches.single, (
        item: StoreItem.proYearly,
        from: 'month',
        accountRef: ref,
        now: true,
      ));
      expect(c.read(purchaseControllerProvider).busy, isTrue);
      store.emit([
        storePurchase('year', item: StoreItem.proYearly, accountRef: ref),
      ]);
      final state = await settle(c);
      expect(billing.verified, contains('year'));
      expect(store.finished, ['year']);
      expect(state.notice, PurchaseNotice.switchedNow);
      expect(state.subscribed, StoreItem.proYearly);
      expect(state.scheduled, isNull);
      expect(c.read(planTierProvider), Tier.pro);
    });

    test(
      'to monthly: from the next renewal; said so, not offered again',
      () async {
        store.owned = [owned('year', item: StoreItem.proYearly)];
        final c = start();
        final before = await settle(c);
        await controller(c).switchTo(before.products[0]);
        expect(store.switches.single.now, isFalse);
        // Play answers with the subscription as it now stands.
        store.emit([
          storePurchase(
            'year',
            item: StoreItem.proYearly,
            needsFinishing: false,
            accountRef: ref,
          ),
        ]);
        final state = await settle(c);
        expect(state.notice, PurchaseNotice.switchScheduled);
        expect(state.scheduled, StoreItem.proMonthly);
        expect(state.busy, isFalse);
      },
    );

    test(
      'canceled in the store: nothing changes, and a later buy is a buy',
      () async {
        store.owned = [owned('month')];
        final c = start();
        final before = await settle(c);
        await controller(c).switchTo(before.products[1]);
        store.emit([storePurchase('x', status: StorePurchaseStatus.canceled)]);
        var state = await settle(c);
        expect(state.notice, PurchaseNotice.canceled);
        expect(state.subscribed, StoreItem.proMonthly);
        store.emit([storePurchase('other', item: StoreItem.lifetime)]);
        state = await settle(c);
        expect(state.notice, PurchaseNotice.bought);
      },
    );

    test('the store would not start, or threw', () async {
      store.owned = [owned('month')];
      final c = start();
      final before = await settle(c);
      store.buyStarts = false;
      await controller(c).switchTo(before.products[1]);
      expect(
        c.read(purchaseControllerProvider).notice,
        PurchaseNotice.storeError,
      );
      store.buyError = Exception('play');
      await controller(c).switchTo(before.products[1]);
      final state = c.read(purchaseControllerProvider);
      expect(state.notice, PurchaseNotice.storeError);
      expect(state.busy, isFalse);
    });

    test('nothing to switch from, to the same plan, or to lifetime: '
        'nothing asked', () async {
      final c = start();
      final products = (await settle(c)).products;
      await controller(c).switchTo(products[1]);
      store.owned = [owned('month')];
      final c2 = start();
      await settle(c2);
      await controller(c2).switchTo(products[0]);
      await controller(c2).switchTo(products[2]);
      expect(store.switches, isEmpty);
    });
  });

  test('billing problems from the sign-in', () async {
    Future<BillingProblem> problemOf(AuthProblem p) async {
      try {
        await billingToken(_FailingAuth(p));
      } on BillingFailure catch (e) {
        return e.problem;
      }
      fail('no failure');
    }

    expect(await problemOf(AuthProblem.offline), BillingProblem.offline);
    expect(await problemOf(AuthProblem.sessionEnded), BillingProblem.signedOut);
    expect(await problemOf(AuthProblem.server), BillingProblem.server);
  });

  test('the account reference is the SHA-256 of the user id', () {
    expect(
      accountRef('abc'),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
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
