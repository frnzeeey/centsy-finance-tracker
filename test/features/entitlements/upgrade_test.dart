import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/presentation/account_screen.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/application/cloud_backup_providers.dart';
import 'package:centsy_finance_tracker/features/entitlements/application/plan_providers.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/billing_store.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_store.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:centsy_finance_tracker/features/entitlements/presentation/cloud_paused_banner.dart';
import 'package:centsy_finance_tracker/features/entitlements/presentation/plan_section.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_providers.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/entitlement_signer.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_billing.dart';

const reportsReason =
    'See a year against the one before, or any dates against the same '
    'days last year, with Centsy Pro. Your monthly report stays free.';

/// The upgrade sheet and the cloud-paused banner (M6.5, ADR-061), in the
/// running app with the free limits enforced and the plan coming from
/// the signed-in account's verified token, as in a release build.
void main() {
  late TestSigner signer;
  late FixedClock clock;
  late FakeEntitlementApi api;
  late MemoryEntitlementStore tokens;

  setUpAll(() async => signer = await TestSigner.create());
  setUp(() {
    clock = FixedClock(DateTime.utc(2026, 11, 21, 1).millisecondsSinceEpoch);
    api = FakeEntitlementApi(signer, clock: clock);
    tokens = MemoryEntitlementStore();
  });

  Future<void> pump(
    WidgetTester tester, {
    required String location,
    bool signedIn = true,
    bool enforce = true,
    FakeBillingStore? shop,
    FakeBillingApi? billing,
    bool syncOn = false,
    bool backupOn = false,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = await SeededApp.create();
    final auth = FakeAuthService(
      account: signedIn
          ? const SignedInAccount(userId: 'user-1', email: 'a@mail.ph')
          : null,
    );
    final container = ProviderContainer(
      overrides: [
        ...appOverrides(
          app.db,
          location: location,
          auth: auth,
          clock: clock,
          entitlementApi: api,
          entitlementKeys: signer.keys,
          entitlementStore: tokens,
          billingStore: shop,
          billingApi: billing,
        ),
        entitlementServiceProvider.overrideWith(
          (ref) => EntitlementService(
            tier: ref.watch(planTierProvider),
            enforcesLimits: enforce,
          ),
        ),
        if (syncOn)
          syncStatusProvider.overrideWith(
            (ref) => Stream.value(
              const SyncStatus(
                on: true,
                linkedUser: 'user-1',
                counts: SyncCounts(
                  pending: 0,
                  openIssues: 0,
                  resyncRequired: false,
                ),
              ),
            ),
          ),
        if (backupOn)
          cloudBackupStatusProvider.overrideWith(
            (ref) async => (on: true, lastAt: null),
          ),
      ],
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

  Future<void> tapText(WidgetTester tester, String text) async {
    final target = find.text(text).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  group('the upgrade sheet', () {
    testWidgets('Free on Android: from the locked reports, bought in the '
        'sheet; the reports open', (tester) async {
      final shop = FakeBillingStore();
      final billing = FakeBillingApi()
        ..onRecorded = (_) => api.tiers = [('pro', DateTime.utc(2026, 12, 12))];
      await pump(tester, location: '/analytics', shop: shop, billing: billing);
      await tapText(tester, 'Year');
      expect(find.text('Year and custom reports'), findsOneWidget);
      await tapText(tester, 'See Centsy Pro');

      expect(find.text('Centsy Pro'), findsOneWidget);
      expect(find.text(reportsReason), findsNWidgets(2));
      expect(
        find.text('No limits on accounts, goals and recurring items'),
        findsOneWidget,
      );
      expect(
        find.text('Everything you have keeps working on any plan.'),
        findsOneWidget,
      );
      expect(find.text('Lifetime · ₱999.00'), findsOneWidget);

      await tapText(tester, 'Pro yearly · ₱499.00');
      expect(shop.buys.single.item, StoreItem.proYearly);
      shop.emit([storePurchase('tok', item: StoreItem.proYearly)]);
      await tester.pumpAndSettle();
      expect(find.text('You have Centsy Pro.'), findsOneWidget);
      expect(
        find.text('Thank you! Your purchase is confirmed.'),
        findsOneWidget,
      );
      await tapText(tester, 'Done');
      expect(find.text('Centsy Pro'), findsNothing);
      expect(find.text('Year and custom reports'), findsNothing);
    });

    testWidgets('no store here (Windows): See plans leads to the Plan card', (
      tester,
    ) async {
      await pump(tester, location: '/analytics');
      await tapText(tester, 'Year');
      await tapText(tester, 'See Centsy Pro');
      expect(find.text('Pro yearly · ₱499.00'), findsNothing);
      await tapText(tester, 'See plans');
      expect(find.text('Centsy Pro'), findsNothing);
      expect(find.text('Plan'), findsOneWidget);
      expect(find.text(noStoreFreeNote), findsOneWidget);
    });

    testWidgets('signed out: it asks to sign in first', (tester) async {
      await pump(tester, location: '/analytics', signedIn: false);
      await tapText(tester, 'Year');
      await tapText(tester, 'See Centsy Pro');
      expect(find.text('Sign in to get Pro'), findsOneWidget);
      await tapText(tester, 'Not now');
      expect(find.text('Centsy Pro'), findsNothing);
      expect(find.text('Year and custom reports'), findsOneWidget);
    });

    testWidgets('the Sync card leads to it', (tester) async {
      await pump(tester, location: accountPath);
      // The harness has no cloud backup server, so only Sync shows its
      // note here; the Cloud backup card uses the same PlanNote.
      expect(find.text('See Centsy Pro'), findsOneWidget);
      await tapText(tester, 'See Centsy Pro');
      expect(find.text('Centsy Pro'), findsOneWidget);
      expect(
        find.text(
          'Sync needs a Centsy Pro subscription. Everything on this device '
          'keeps working.',
        ),
        findsNWidgets(2),
      );
    });
  });

  group('after a plan with the cloud ends (FREEMIUM §3)', () {
    testWidgets('sync and cloud backup on: Home says they are paused and '
        'nothing is lost; Back up to a file', (tester) async {
      await pump(tester, location: '/', syncOn: true, backupOn: true);
      final text = cloudPausedText(sync: true, backup: true);
      expect(find.text('Sync and cloud backup are paused'), findsOneWidget);
      expect(find.text(text.body), findsOneWidget);
      await tapText(tester, 'Back up to a file');
      expect(find.widgetWithText(AppBar, 'Your data'), findsOneWidget);
    });

    testWidgets('only sync on: says only sync; See Centsy Pro; Close hides '
        'it for this run', (tester) async {
      await pump(tester, location: '/', syncOn: true);
      expect(find.text('Sync is paused'), findsOneWidget);
      await tapText(tester, 'See Centsy Pro');
      expect(find.text('Centsy Pro'), findsOneWidget);
      await tapText(tester, 'Not now');
      await tester.tap(find.byTooltip('Close').first);
      await tester.pumpAndSettle();
      expect(find.text('Sync is paused'), findsNothing);
    });

    testWidgets('nothing on, Pro, or limits not enforced: no banner', (
      tester,
    ) async {
      await pump(tester, location: '/');
      expect(find.byType(CloudPausedBanner), findsOneWidget);
      expect(find.textContaining('paused'), findsNothing);
    });

    testWidgets('Pro: no banner', (tester) async {
      tokens.entitlement = (
        userId: 'user-1',
        token: await signer.token(
          sub: 'user-1',
          iat: DateTime.utc(2026, 11, 21),
          tiers: [('pro', DateTime.utc(2026, 12, 12))],
        ),
      );
      await pump(tester, location: '/', syncOn: true, backupOn: true);
      expect(find.textContaining('paused'), findsNothing);
    });

    testWidgets('not enforced (until release): no banner', (tester) async {
      await pump(
        tester,
        location: '/',
        enforce: false,
        syncOn: true,
        backupOn: true,
      );
      expect(find.textContaining('paused'), findsNothing);
    });
  });
}
