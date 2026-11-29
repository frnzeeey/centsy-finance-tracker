import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/presentation/account_screen.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/billing_api.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/billing_store.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_api.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_store.dart';
import 'package:centsy_finance_tracker/features/entitlements/presentation/plan_section.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/entitlement_signer.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_billing.dart';

const phone = Size(390, 2000);
const openNote = 'Part of Centsy Pro. Open to everyone until Pro is available.';
const windowsNote = noStoreFreeNote;

/// Settings → Account → Plan (M6.2, ADR-056) in the running app against
/// a fake verification server signing with a test key.
void main() {
  late TestSigner signer;
  late FixedClock clock;
  late FakeEntitlementApi api;
  late MemoryEntitlementStore store;

  DateTime days(int n) => DateTime.fromMillisecondsSinceEpoch(
    clock.millis,
    isUtc: true,
  ).add(Duration(days: n));

  setUpAll(() async => signer = await TestSigner.create());
  setUp(() {
    clock = FixedClock(DateTime.utc(2026, 6, 15, 1).millisecondsSinceEpoch);
    api = FakeEntitlementApi(signer, clock: clock);
    store = MemoryEntitlementStore();
  });

  Future<void> pump(
    WidgetTester tester, {
    bool backend = true,
    FakeBillingStore? billingStore,
    FakeBillingApi? billingApi,
  }) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = await SeededApp.create();
    final auth = FakeAuthService(
      account: const SignedInAccount(userId: 'user-1', email: 'a@mail.ph'),
    );
    final container = ProviderContainer(
      overrides: appOverrides(
        app.db,
        location: accountPath,
        auth: auth,
        clock: clock,
        entitlementApi: backend ? api : null,
        entitlementKeys: signer.keys,
        entitlementStore: store,
        billingStore: billingStore,
        billingApi: billingApi,
      ),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      auth.dispose();
      await app.db.close();
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CentsyApp()),
    );
    await tester.pumpAndSettle();
  }

  Future<void> checkAgain(WidgetTester tester) async {
    final button = find.text('Check again');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('first time signed in: checked by itself, Free', (tester) async {
    await pump(tester);
    expect(api.calls, 1);
    expect(find.text('Plan'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);
    expect(find.text(windowsNote), findsOneWidget);
    expect(find.textContaining('Checked '), findsOneWidget);
    expect(find.text('Check again'), findsOneWidget);
    expect(find.text(openNote), findsWidgets);
  });

  testWidgets('Check again picks up Pro; the Pro notes go', (tester) async {
    await pump(tester);
    api.tiers = [('pro', days(21))];
    await checkAgain(tester);
    expect(api.calls, 2);
    expect(find.text('Centsy Pro'), findsOneWidget);
    expect(find.textContaining('Works offline until'), findsOneWidget);
    expect(find.text(openNote), findsNothing);
    expect(store.entitlement, isNotNull);
  });

  testWidgets('lifetime says the cloud needs a subscription', (tester) async {
    api.tiers = [('lifetime', null)];
    await pump(tester);
    expect(find.text('Centsy Pro, lifetime'), findsOneWidget);
    expect(
      find.textContaining('Sync and cloud backup need a subscription'),
      findsOneWidget,
    );
    // Lifetime has no cloud (D-3): the Sync card still says so.
    expect(find.text(openNote), findsWidgets);
  });

  testWidgets('offline: the plan stays and the card says why', (tester) async {
    store.entitlement = (
      userId: 'user-1',
      token: await signer.token(
        sub: 'user-1',
        iat: days(0),
        tiers: [('pro', days(21))],
      ),
    );
    await pump(tester);
    expect(api.calls, 0, reason: 'a fresh kept token is not asked again');
    api.problem = EntitlementProblem.offline;
    await checkAgain(tester);
    expect(find.text('Centsy Pro'), findsOneWidget);
    expect(
      find.text("Couldn't reach the server. Your plan stays as it was."),
      findsOneWidget,
    );
  });

  testWidgets('an answer that does not verify is not used', (tester) async {
    final forger = await TestSigner.create(seed: 9);
    api.answer = await forger.token(
      sub: 'user-1',
      iat: days(0),
      tiers: [('lifetime', null)],
    );
    await pump(tester);
    expect(find.text('Free'), findsOneWidget);
    expect(find.text('Not checked yet.'), findsOneWidget);
    expect(find.textContaining("couldn't be verified"), findsOneWidget);
    expect(store.entitlement, isNull);
  });

  testWidgets('an ended Pro plan asks to be checked again', (tester) async {
    store.entitlement = (
      userId: 'user-1',
      token: await signer.token(
        sub: 'user-1',
        iat: days(-30),
        tiers: [('pro', days(-9))],
        refreshIn: const Duration(days: 365),
      ),
    );
    // Opening Account asks again (M6.4); offline, the note stays.
    api.problem = EntitlementProblem.offline;
    await pump(tester);
    expect(api.calls, 1);
    expect(find.text('Free'), findsOneWidget);
    expect(find.textContaining('needs checking again'), findsOneWidget);
  });

  group('Pro through the account, no store here (M6.4)', () {
    testWidgets('opening Account picks up Pro bought on Android', (
      tester,
    ) async {
      store.entitlement = (
        userId: 'user-1',
        token: await signer.token(
          sub: 'user-1',
          iat: days(0).subtract(const Duration(hours: 2)),
        ),
      );
      api.tiers = [('pro', days(21))];
      await pump(tester);
      expect(api.calls, 1);
      expect(find.text('Centsy Pro'), findsOneWidget);
      expect(find.text(noStoreManageNote), findsOneWidget);
      expect(find.text(storeManageNote), findsNothing);
      expect(find.text('Restore purchases'), findsNothing);
    });

    testWidgets('checked within the hour: shown as kept, not asked', (
      tester,
    ) async {
      store.entitlement = (
        userId: 'user-1',
        token: await signer.token(
          sub: 'user-1',
          iat: days(0).subtract(const Duration(minutes: 20)),
        ),
      );
      await pump(tester);
      expect(api.calls, 0);
      expect(find.text('Free'), findsOneWidget);
      expect(find.text(windowsNote), findsOneWidget);
    });
  });

  testWidgets('without a backend: the plan, no button', (tester) async {
    await pump(tester, backend: false);
    expect(find.text('Free'), findsOneWidget);
    expect(find.text('Not checked yet.'), findsOneWidget);
    expect(find.text('Check again'), findsNothing);
  });

  group('buying (M6.3)', () {
    late FakeBillingStore shop;
    late FakeBillingApi billing;

    setUp(() {
      shop = FakeBillingStore();
      billing = FakeBillingApi()
        ..onRecorded = (product) => api.tiers = [
          if (product == 'centsy_lifetime')
            ('lifetime', null)
          else
            ('pro', days(21)),
        ];
    });

    Future<void> tapText(WidgetTester tester, String text) async {
      final target = find.text(text);
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    testWidgets('Free: the three products with store prices, and restore', (
      tester,
    ) async {
      await pump(tester, billingStore: shop, billingApi: billing);
      expect(
        find.text(
          "Pro adds sync, cloud backup and no limits on what you're tracking.",
        ),
        findsOneWidget,
      );
      expect(find.text('Pro monthly · ₱59.00'), findsOneWidget);
      expect(find.text('Pro yearly · ₱499.00'), findsOneWidget);
      expect(find.text('Lifetime · ₱999.00'), findsOneWidget);
      expect(find.textContaining('Lifetime is everything'), findsOneWidget);
      expect(find.text('Restore purchases'), findsOneWidget);
    });

    testWidgets('buying Pro: confirmed, thanked, Pro', (tester) async {
      await pump(tester, billingStore: shop, billingApi: billing);
      await tapText(tester, 'Pro yearly · ₱499.00');
      expect(shop.buys.single.item.productId, 'centsy_pro_yearly');
      // Buttons wait while the store sheet is open.
      final monthly = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Pro monthly · ₱59.00'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(monthly.onPressed, isNull);

      shop.emit([storePurchase('tok', item: StoreItem.proYearly)]);
      await tester.pumpAndSettle();
      expect(
        find.text('Thank you! Your purchase is confirmed.'),
        findsOneWidget,
      );
      expect(find.text('Centsy Pro'), findsOneWidget);
      expect(find.textContaining('Google Play → Payments'), findsOneWidget);
      expect(find.text('Pro monthly · ₱59.00'), findsNothing);
      expect(shop.finished, ['tok']);
    });

    testWidgets('lifetime: subscriptions still offered for the cloud', (
      tester,
    ) async {
      await pump(tester, billingStore: shop, billingApi: billing);
      await tapText(tester, 'Lifetime · ₱999.00');
      shop.emit([storePurchase('life', item: StoreItem.lifetime)]);
      await tester.pumpAndSettle();
      expect(find.text('Centsy Pro, lifetime'), findsOneWidget);
      expect(find.text('Pro monthly · ₱59.00'), findsOneWidget);
      expect(find.text('Lifetime · ₱999.00'), findsNothing);
    });

    testWidgets('problems are said in words', (tester) async {
      billing.answers['other'] = BillingProblem.otherAccount;
      await pump(tester, billingStore: shop, billingApi: billing);
      shop.emit([storePurchase('other')]);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('belongs to another Centsy account'),
        findsOneWidget,
      );
      expect(find.text('Free'), findsOneWidget);
    });

    testWidgets('restore with nothing to restore', (tester) async {
      await pump(tester, billingStore: shop, billingApi: billing);
      await tapText(tester, 'Restore purchases');
      expect(
        find.text('This Google Play account has no Centsy purchases.'),
        findsOneWidget,
      );
    });

    group('switching between monthly and yearly (M6.5, ADR-061)', () {
      final mine = accountRef('user-1');

      StorePurchase owned(String token, StoreItem item, {String? account}) =>
          storePurchase(
            token,
            item: item,
            status: StorePurchaseStatus.restored,
            needsFinishing: false,
            accountRef: account ?? mine,
          );

      testWidgets('monthly: yearly offered with what it costs; switched '
          'at once', (tester) async {
        api.tiers = [('pro', days(21))];
        shop.owned = [owned('month', StoreItem.proMonthly)];
        await pump(tester, billingStore: shop, billingApi: billing);
        expect(find.text('You pay monthly.'), findsOneWidget);
        expect(
          find.text(
            'Yearly starts today. Google Play charges ₱499.00 now and adds '
            'the unused part of your month to the year.',
          ),
          findsOneWidget,
        );
        await tapText(tester, 'Switch to yearly · ₱499.00');
        expect(shop.switches.single.now, isTrue);
        shop.emit([
          storePurchase('year', item: StoreItem.proYearly, accountRef: mine),
        ]);
        await tester.pumpAndSettle();
        expect(
          find.text(
            "You're on Pro yearly now. Google Play added the unused part of "
            'your month to the year.',
          ),
          findsOneWidget,
        );
        expect(find.text('You pay yearly.'), findsOneWidget);
        expect(find.text('Switch to monthly · ₱59.00'), findsOneWidget);
        expect(find.text(storeManageNote), findsOneWidget);
      });

      testWidgets('yearly: monthly from the renewal, then not offered again', (
        tester,
      ) async {
        api.tiers = [('pro', days(21))];
        shop.owned = [owned('year', StoreItem.proYearly)];
        await pump(tester, billingStore: shop, billingApi: billing);
        expect(
          find.text(
            'Monthly starts when your paid year ends and costs ₱59.00 a '
            'month from then. Nothing changes until then.',
          ),
          findsOneWidget,
        );
        await tapText(tester, 'Switch to monthly · ₱59.00');
        expect(shop.switches.single.now, isFalse);
        shop.emit([
          storePurchase(
            'year',
            item: StoreItem.proYearly,
            needsFinishing: false,
            accountRef: mine,
          ),
        ]);
        await tester.pumpAndSettle();
        expect(
          find.text('Pro monthly starts when your paid year ends.'),
          findsOneWidget,
        );
        expect(find.text('Switch to monthly · ₱59.00'), findsNothing);
      });

      testWidgets("Pro from another device or another account's purchase "
          'here: no switch', (tester) async {
        api.tiers = [('pro', days(21))];
        shop.owned = [
          owned('theirs', StoreItem.proMonthly, account: accountRef('user-2')),
        ];
        await pump(tester, billingStore: shop, billingApi: billing);
        expect(find.text('Centsy Pro'), findsOneWidget);
        expect(find.textContaining('Switch to'), findsNothing);
        expect(find.textContaining('You pay'), findsNothing);
      });
    });

    testWidgets('no store on this device (Windows): how to buy instead', (
      tester,
    ) async {
      await pump(tester);
      expect(find.text(windowsNote), findsOneWidget);
      expect(find.text('Restore purchases'), findsNothing);
    });
  });
}
