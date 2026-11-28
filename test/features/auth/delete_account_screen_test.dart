import 'dart:io';
import 'dart:typed_data';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/auth/application/account_deletion_providers.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_providers.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/data/account_deletion_api.dart';
import 'package:centsy_finance_tracker/features/auth/presentation/account_screen.dart';
import 'package:centsy_finance_tracker/features/auth/presentation/delete_account_section.dart';
import 'package:centsy_finance_tracker/features/auth/presentation/privacy_notice.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/application/cloud_backup_providers.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_api.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_key_store.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_providers.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../support/app_harness.dart';
import '../../support/fake_account_deletion_api.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_cloud_backup_api.dart';
import '../../support/fake_key_store.dart';
import '../../support/fake_sync_server.dart';

const user = 'user-1'; // FakeAuthService's account
const otherUser = 'user-2';
const ana = SignedInAccount(userId: user, email: 'ana@mail.ph');

/// Deleting the account on screen (M5.7, ADR-052): Settings → Account's
/// Delete account card and its confirmation, and stopping sync with
/// another (deleted) account on the Sync card, on a real encrypted file
/// against the fake server.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory dir;
  late File dbFile;
  late FakeSyncServer syncServer;
  late FakeCloudBackupApi backups;
  late FakeAccountDeletionApi server;
  late MemoryCloudBackupKeyStore cloudKeys;
  late FakeAuthService auth;
  late ProviderContainer container;
  late String profileId;

  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    final end = DateTime.now().add(const Duration(seconds: 60));
    while (!done()) {
      if (DateTime.now().isAfter(end)) {
        fail(
          'timed out; on screen: ${find.byType(Text).evaluate().map((e) => (e.widget as Text).data).join(' | ')}',
        );
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump();
  }

  Future<void> pumpUntilFound(WidgetTester tester, Finder f) =>
      pumpUntil(tester, () => f.evaluate().isNotEmpty);

  Future<void> tapReal(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.runAsync(() => tester.tap(f));
    await tester.pump();
  }

  Finder inDialog(Finder f) =>
      find.descendant(of: find.byType(GlassDialog), matching: f);
  Finder deleteButton() =>
      find.widgetWithText(OutlinedButton, 'Delete account');
  Finder confirmButton() =>
      inDialog(find.widgetWithText(FilledButton, 'Delete account'));

  SyncStore store() => container.read(syncStoreProvider);

  /// Settings → Account on a real encrypted file, signed in as [ana] with
  /// sync on and cloud backup on with two backups. [linkTo] links this
  /// device's data to that account instead.
  Future<void> start(WidgetTester tester, {String? linkTo}) async {
    tester.view
      ..physicalSize = const Size(390, 3000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final keys = FakeKeyStore();
    await tester.runAsync(() async {
      dir = Directory.systemTemp.createTempSync('centsy_del_');
      dbFile = File(p.join(dir.path, 'centsy.db'));
      final db = await CentsyDatabase.open(dbFile, keys);
      profileId = (await SeededApp.create(into: db)).profileId;
      await db.close();
    });
    syncServer = FakeSyncServer();
    backups = FakeCloudBackupApi();
    for (final d in [26, 27]) {
      backups.files[CloudBackupNames.forTime(DateTime.utc(2026, 11, d, 9))] =
          Uint8List(3);
    }
    server = FakeAccountDeletionApi(
      userId: user,
      backups: backups,
      sync: syncServer,
    );
    cloudKeys = MemoryCloudBackupKeyStore();
    await cloudKeys.write((userId: user, passphrase: 'correct horse'));
    auth = FakeAuthService(account: ana);
    container = ProviderContainer(
      overrides: [
        databaseFileProvider.overrideWith((ref) async => dbFile),
        databaseKeyStoreProvider.overrideWithValue(keys),
        clockProvider.overrideWithValue(FixedClock(sampleClock.millis)),
        todayProvider.overrideWithValue(sampleToday),
        profileIdProvider.overrideWith((ref) => profileId),
        authServiceProvider.overrideWithValue(auth),
        syncApiProvider.overrideWithValue(syncServer.api(user)),
        cloudBackupApiProvider.overrideWithValue(backups),
        cloudBackupKeyStoreProvider.overrideWithValue(cloudKeys),
        accountDeletionApiProvider.overrideWithValue(server),
      ],
    );
    await tester.runAsync(() async {
      await container.read(databaseProvider.future);
      if (linkTo == null) {
        expect(
          await container.read(syncControllerProvider.notifier).turnOn(),
          isNull,
        );
      } else {
        await store().enable(profileId, linkTo);
      }
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildCentsyTheme(Brightness.light),
          home: const AccountScreen(),
        ),
      ),
    );
    await pumpUntilFound(tester, deleteButton());
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        final db = container.read(databaseProvider).value;
        container.dispose();
        auth.dispose();
        await db?.close();
        await Future<void>.delayed(const Duration(milliseconds: 50));
        try {
          dir.deleteSync(recursive: true);
        } on FileSystemException {
          // Best-effort on Windows.
        }
      });
    });
  }

  Future<void> openDialog(WidgetTester tester) async {
    await tapReal(tester, deleteButton());
    await pumpUntilFound(tester, confirmButton());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('says what happens, asks for the email address, then deletes '
      'the account and keeps the data here', (tester) async {
    await start(tester);
    expect(find.textContaining('everything it holds on our'), findsOne);
    final transactions = await tester.runAsync(
      () => container
          .read(databaseProvider)
          .value!
          .customSelect('SELECT COUNT(*) AS n FROM transactions')
          .getSingle()
          .then((r) => r.read<int>('n')),
    );

    await openDialog(tester);
    expect(find.text('Delete your account?'), findsOneWidget);
    for (final (_, text) in AccountDeletionText.points) {
      expect(find.text(text), findsOneWidget);
    }
    FilledButton confirm() => tester.widget<FilledButton>(confirmButton());
    expect(confirm().onPressed, isNull);
    final field = inDialog(find.byType(TextField));
    await tester.enterText(field, 'ana@mail.p');
    await tester.pump();
    expect(confirm().onPressed, isNull, reason: 'not the address');
    await tester.enterText(field, ' Ana@Mail.PH ');
    await tester.pump();
    expect(confirm().onPressed, isNotNull);

    await tapReal(tester, confirmButton());
    await pumpUntilFound(
      tester,
      find.text('Your account was deleted. Your data is still on this device.'),
    );
    await pumpUntil(tester, () => find.byType(GlassDialog).evaluate().isEmpty);
    expect(
      find.text(PrivacyNotice.title),
      findsOneWidget,
      reason: 'signed out',
    );
    expect(server.deleted, isTrue);
    expect(backups.files, isEmpty);
    expect(syncServer.hasUser(user), isFalse);
    await tester.runAsync(() async {
      expect(await store().linkedUser(), isNull);
      expect(await store().syncedProfileId(), isNull);
      expect(await cloudKeys.read(), isNull);
      expect(
        await container
            .read(databaseProvider)
            .value!
            .customSelect('SELECT COUNT(*) AS n FROM transactions')
            .getSingle()
            .then((r) => r.read<int>('n')),
        transactions,
      );
    });
  });

  testWidgets('a failure is explained in the dialog and changes nothing '
      'here; Cancel closes it', (tester) async {
    await start(tester);
    server.offline = true;
    await openDialog(tester);
    await tester.enterText(inDialog(find.byType(TextField)), ana.email);
    await tester.pump();
    await tapReal(tester, confirmButton());
    await pumpUntilFound(
      tester,
      find.text(accountDeletionProblemMessage(AccountDeletionProblem.offline)),
    );
    expect(find.byType(GlassDialog), findsOneWidget);
    expect(auth.account, ana);
    await tester.runAsync(() async {
      expect(await store().linkedUser(), user);
      expect(await cloudKeys.read(), isNotNull);
    });

    await tapReal(tester, inDialog(find.widgetWithText(TextButton, 'Cancel')));
    await pumpUntil(tester, () => find.byType(GlassDialog).evaluate().isEmpty);
    expect(deleteButton(), findsOneWidget);
  });

  testWidgets('every problem reads as not deleted, or as signed out', (
    tester,
  ) async {
    for (final problem in AccountDeletionProblem.values) {
      final text = accountDeletionProblemMessage(problem);
      expect(
        text,
        problem == AccountDeletionProblem.signedOut
            ? contains('signed out')
            : contains('Your account was not deleted'),
      );
    }
  });

  testWidgets('a device linked to another account can stop syncing with it, '
      'then turn on sync with this one', (tester) async {
    await start(tester, linkTo: otherUser);
    await pumpUntilFound(tester, find.textContaining('syncs with another'));
    expect(find.textContaining('syncs with another account'), findsOne);
    final stop = find.widgetWithText(
      OutlinedButton,
      'Stop syncing with that account',
    );

    // Cancel changes nothing.
    await tapReal(tester, stop);
    await pumpUntilFound(tester, find.text('Stop syncing'));
    expect(find.textContaining(ana.email), findsWidgets);
    await tapReal(tester, inDialog(find.widgetWithText(TextButton, 'Cancel')));
    await pumpUntil(tester, () => find.byType(GlassDialog).evaluate().isEmpty);
    await tester.runAsync(() async {
      expect(await store().linkedUser(), otherUser);
    });

    await tapReal(tester, stop);
    await pumpUntilFound(tester, find.text('Stop syncing'));
    await tapReal(
      tester,
      inDialog(find.widgetWithText(FilledButton, 'Stop syncing')),
    );
    await pumpUntilFound(
      tester,
      find.text('This device no longer syncs with the other account'),
    );
    await pumpUntilFound(
      tester,
      find.widgetWithText(FilledButton, 'Turn on sync'),
    );
    await tester.runAsync(() async {
      expect(await store().linkedUser(), isNull);
    });
  });

  testWidgets('a failed unlink says so and changes nothing', (tester) async {
    await start(tester, linkTo: otherUser);
    await tester.runAsync(
      () => container
          .read(databaseProvider)
          .value!
          .customStatement('DROP TABLE sync_base'),
    );
    await pumpUntilFound(
      tester,
      find.widgetWithText(OutlinedButton, 'Stop syncing with that account'),
    );
    await tapReal(
      tester,
      find.widgetWithText(OutlinedButton, 'Stop syncing with that account'),
    );
    await pumpUntilFound(tester, find.text('Stop syncing'));
    await tapReal(
      tester,
      inDialog(find.widgetWithText(FilledButton, 'Stop syncing')),
    );
    await pumpUntilFound(
      tester,
      find.textContaining("Couldn't stop syncing with the other account"),
    );
    await tester.runAsync(() async {
      expect(await store().linkedUser(), otherUser);
    });
  });
}
