import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/accounts/data/account_repository.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/presentation/account_screen.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:centsy_finance_tracker/features/profile/data/profile_repository.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_providers.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_service.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_api.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_digest.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:centsy_finance_tracker/features/sync/presentation/sync_section.dart';
import 'package:drift/drift.dart' show Variable, driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_sync_server.dart';

const phone = Size(390, 2000);
const user = 'user-1'; // FakeAuthService's account
const ana = SignedInAccount(userId: user, email: 'ana@mail.ph');

/// Sync on screen and by itself (M5.3b): Settings → Account's Sync card
/// and SyncRunner, in the running app against FakeSyncServer.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late SeededApp app;
  late FakeSyncServer server;
  late FakeAuthService auth;

  Future<void> pump(
    WidgetTester tester, {
    bool syncOn = false,
    String? linkedTo,
    EntitlementService? entitlements,
  }) async {
    tester.view
      ..physicalSize = phone
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    app = await SeededApp.create();
    server = FakeSyncServer();
    auth = FakeAuthService(account: ana);
    final store = SyncStore(app.db, clock: sampleClock, ids: ids());
    if (syncOn) await store.enable(app.profileId, user);
    if (linkedTo != null) await store.link(linkedTo);
    final container = ProviderContainer(
      overrides: [
        ...appOverrides(
          app.db,
          location: accountPath,
          auth: auth,
          syncApi: server.api(user),
        ),
        if (entitlements != null)
          entitlementServiceProvider.overrideWithValue(entitlements),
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

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Finder button(String label) => find.widgetWithText(FilledButton, label);

  Future<bool> cloudEnabled() async =>
      (await app.db
              .customSelect(
                'SELECT cloud_enabled FROM profiles WHERE id = ?',
                variables: [Variable(app.profileId)],
              )
              .getSingle())
          .read<int>('cloud_enabled') ==
      1;

  testWidgets('the card marks sync as Pro, open to everyone until Pro is '
      'available (M6.1)', (tester) async {
    await pump(tester);
    final card = find.widgetWithText(SectionCard, 'Sync');
    expect(
      find.descendant(of: card, matching: find.byType(ProBadge)),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: card,
        matching: find.text(
          'Part of Centsy Pro. Open to everyone until Pro is available.',
        ),
      ),
      findsOneWidget,
    );
    expect(button('Turn on sync'), findsOneWidget);
  });

  testWidgets('a plan without sync explains instead of offering it; '
      'nothing goes online', (tester) async {
    await pump(
      tester,
      entitlements: const EntitlementService(enforcesLimits: true),
    );
    expect(
      find.text(
        'Sync needs a Centsy Pro subscription. Everything on this device '
        'keeps working.',
      ),
      findsOneWidget,
    );
    expect(button('Turn on sync'), findsNothing);
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
    expect(server.pullCalls, 0);
    expect(server.pushCalls, 0);
  });

  testWidgets('a plan without sync on a device that syncs: the sync is '
      'refused and says why', (tester) async {
    await pump(
      tester,
      syncOn: true,
      entitlements: const EntitlementService(enforcesLimits: true),
    );
    await tap(tester, button('Sync now'));
    expect(
      find.textContaining("Sync isn't part of your plan, so nothing was sent."),
      findsWidgets,
    );
    expect(server.pullCalls, 0);
    expect(server.pushCalls, 0);
  });

  testWidgets('turns sync on after saying what it uploads', (tester) async {
    await pump(tester);
    expect(find.widgetWithText(SectionCard, 'Sync'), findsOneWidget);
    expect(find.textContaining('Sync is off'), findsOneWidget);
    expect(server.pullCalls, 0, reason: 'nothing goes online while off');

    await tap(tester, button('Turn on sync'));
    expect(find.text('Turn on sync?'), findsOneWidget);
    expect(find.textContaining('not end to end'), findsOneWidget);
    expect(find.textContaining('Attached files stay'), findsOneWidget);
    await tap(tester, find.widgetWithText(TextButton, 'Cancel'));
    expect(await cloudEnabled(), isFalse);
    expect(server.pullCalls, 0);

    await tap(tester, button('Turn on sync'));
    await tap(
      tester,
      find.descendant(
        of: find.byType(GlassDialog),
        matching: button('Turn on sync'),
      ),
    );
    expect(find.text('Sync is on'), findsOneWidget); // toast
    expect(find.text('Sync is on. Last synced just now.'), findsOneWidget);
    expect(await cloudEnabled(), isTrue);
    expect(server.record(user, 'profile', app.profileId), isNotNull);
    final account = app.accountIds.values.first;
    expect(server.record(user, 'account', account), isNotNull);
    expect(find.textContaining('waiting to upload'), findsNothing);
  });

  testWidgets('an account holding another profile asks first; keep local '
      'only joins nothing (M5.5b)', (tester) async {
    await pump(tester);
    // Another device's profile is already in the account.
    final other = emptyDatabase();
    addTearDown(other.close);
    final profile = await ProfileRepository(
      other,
      clock: sampleClock,
      ids: ids(),
    ).createProfile();
    await SyncService(
      SyncStore(other, clock: sampleClock, ids: ids()),
      server.api(user),
      currentUserId: () => user,
    ).turnOn(profile);

    await tap(tester, button('Turn on sync'));
    await tap(
      tester,
      find.descendant(
        of: find.byType(GlassDialog),
        matching: button('Turn on sync'),
      ),
    );
    expect(find.text('Your account already has data'), findsOneWidget);
    await tap(tester, find.widgetWithText(TextButton, 'Keep local only'));
    expect(
      find.text(syncProblemMessage(SyncProblem.cloudHasOtherData)),
      findsOneWidget,
    );
    expect(find.textContaining('Sync is off'), findsOneWidget);
    expect(await cloudEnabled(), isFalse);
    expect(server.record(user, 'profile', app.profileId), isNull);
  });

  testWidgets('syncs when the app starts, and Sync now reports problems', (
    tester,
  ) async {
    await pump(tester, syncOn: true);
    expect(server.pullCalls, greaterThan(0));
    expect(server.record(user, 'profile', app.profileId), isNotNull);
    expect(find.text('Sync is on. Last synced just now.'), findsOneWidget);

    server.offline = true;
    // An edit while offline waits in the queue.
    final account = app.accountIds.values.first;
    await AccountRepository(
      app.db,
      clock: sampleClock,
      ids: ids(),
    ).rename(app.profileId, account, 'Wallet');
    await tester.pumpAndSettle();
    expect(find.text('1 change waiting to upload.'), findsOneWidget);

    await tap(tester, button('Sync now'));
    final offline = syncProblemMessage(SyncProblem.offline);
    expect(find.text(offline), findsWidgets); // toast and card
    expect(find.text('1 change waiting to upload.'), findsOneWidget);

    server.offline = false;
    await tap(tester, button('Sync now'));
    expect(find.text('Synced'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5)); // toasts go
    expect(find.text(offline), findsNothing);
    expect(find.textContaining('waiting to upload'), findsNothing);
    final sent = server.record(user, 'account', account)!;
    expect((sent['payload']! as Map)['name'], 'Wallet');
  });

  testWidgets('the card says when the data was last checked against the '
      'account; Check now checks again and says what it found (M5.8b)', (
    tester,
  ) async {
    await pump(tester, syncOn: true);
    const matches =
        'Checked against your account just now: everything '
        'matches.';
    expect(find.text(matches), findsOneWidget, reason: 'after the first sync');
    final calls = server.digestCalls;

    await tap(tester, find.widgetWithText(TextButton, 'Check now'));
    expect(server.digestCalls, greaterThan(calls));
    expect(find.text(integrityToast(IntegrityResult.ok)), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));

    // A difference that stays: said on the card and in the toast.
    server.digestFault = (d) => SyncDigest(
      feedVersion: d.feedVersion,
      prunedThrough: d.prunedThrough,
      entities: {...d.entities, 'category': const DigestPart(0, 'x')},
      balances: d.balances,
    );
    await tap(tester, find.widgetWithText(TextButton, 'Check now'));
    expect(find.text(integrityToast(IntegrityResult.mismatch)), findsOneWidget);
    expect(
      find.textContaining('some data still differs after downloading it'),
      findsOneWidget,
    );
    await tester.pumpAndSettle(const Duration(seconds: 5));

    // Another device synced meanwhile: no conclusion.
    server.digestFault = (d) => SyncDigest(
      feedVersion: d.feedVersion + 1,
      prunedThrough: d.prunedThrough,
      entities: d.entities,
      balances: d.balances,
    );
    await tap(tester, find.widgetWithText(TextButton, 'Check now'));
    expect(find.text(integrityToast(null)), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('an edit is pushed a few seconds later', (tester) async {
    await pump(tester, syncOn: true);
    final before = server.pushCalls;
    final account = app.accountIds.values.first;
    await AccountRepository(
      app.db,
      clock: sampleClock,
      ids: ids(),
    ).rename(app.profileId, account, 'Wallet');
    await tester.pump(const Duration(seconds: 2));
    expect(server.pushCalls, before, reason: 'waits for writes to pause');
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(server.pushCalls, greaterThan(before));
    final sent = server.record(user, 'account', account)!;
    expect((sent['payload']! as Map)['name'], 'Wallet');

    // The sync's own writes do not start another.
    final after = server.pushCalls;
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(server.pushCalls, after);
  });

  testWidgets('syncs on resume and every few minutes', (tester) async {
    await pump(tester, syncOn: true);
    final start = server.pullCalls;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(server.pullCalls, greaterThan(start));

    final resumed = server.pullCalls;
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(server.pullCalls, greaterThan(resumed));
  });

  testWidgets('signed out, nothing syncs', (tester) async {
    await pump(tester, syncOn: true);
    await auth.signOut();
    await tester.pumpAndSettle();
    final calls = server.pullCalls;
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(server.pullCalls, calls);
  });

  testWidgets('turns sync off after asking; the data stays', (tester) async {
    await pump(tester, syncOn: true);
    await tap(tester, find.widgetWithText(TextButton, 'Turn off sync'));
    expect(find.text('Turn off sync?'), findsOneWidget);
    await tap(
      tester,
      find.descendant(
        of: find.byType(GlassDialog),
        matching: button('Turn off sync'),
      ),
    );
    expect(find.text('Sync is off'), findsOneWidget); // toast
    expect(find.textContaining('Sync is off. Turn it on'), findsOneWidget);
    expect(await cloudEnabled(), isFalse);
    expect(server.record(user, 'profile', app.profileId), isNotNull);

    // Edits are no longer captured or sent.
    final calls = server.pushCalls;
    final account = app.accountIds.values.first;
    await AccountRepository(
      app.db,
      clock: sampleClock,
      ids: ids(),
    ).rename(app.profileId, account, 'Wallet');
    await tester.pump(const Duration(minutes: 6));
    await tester.pumpAndSettle();
    expect(server.pushCalls, calls);
  });

  testWidgets("data linked to another account can't be synced here", (
    tester,
  ) async {
    await pump(tester, linkedTo: 'user-2');
    expect(
      find.text(syncProblemMessage(SyncProblem.otherAccount)),
      findsOneWidget,
    );
    expect(button('Turn on sync'), findsNothing);
    expect(button('Sync now'), findsNothing);
  });

  group('words', () {
    test('every problem has a message', () {
      for (final p in SyncProblem.values) {
        expect(syncProblemMessage(p), isNotEmpty);
      }
    });

    test('last synced', () {
      const min = 60000;
      const now = 1763700000000;
      expect(lastSyncedLabel(now - 30000, now), 'just now');
      expect(lastSyncedLabel(now - 5 * min, now), '5 min ago');
      expect(lastSyncedLabel(now - 59 * min, now), '59 min ago');
      expect(lastSyncedLabel(now - 3 * 60 * min, now), '3 h ago');
      expect(lastSyncedLabel(now - 3 * 24 * 60 * min, now), startsWith('on '));
    });

    test('token failures become sync problems', () async {
      Future<SyncProblem?> problemFor(AuthProblem p) async {
        try {
          await syncToken(_FailingAuth(p));
          return null;
        } on SyncFailure catch (e) {
          return e.problem;
        }
      }

      expect(await problemFor(AuthProblem.offline), SyncProblem.offline);
      expect(await problemFor(AuthProblem.sessionEnded), SyncProblem.signedOut);
      expect(await problemFor(AuthProblem.server), SyncProblem.server);
      expect(await syncToken(FakeAuthService(account: ana)), 'access-token');
    });
  });
}

IdGenerator ids() => UuidV7Generator(clock: sampleClock);

final class _FailingAuth implements AuthService {
  _FailingAuth(this.problem);
  final AuthProblem problem;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<String> accessToken() async => throw AuthFailure(problem);
}
