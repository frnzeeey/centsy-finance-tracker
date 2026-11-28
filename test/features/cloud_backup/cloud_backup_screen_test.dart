import 'dart:io';
import 'dart:typed_data';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_providers.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/auth/presentation/account_screen.dart';
import 'package:centsy_finance_tracker/features/backup/data/backup_exceptions.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/application/cloud_backup_controller.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/application/cloud_backup_providers.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_api.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/data/cloud_backup_key_store.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/presentation/cloud_backup_messages.dart';
import 'package:centsy_finance_tracker/features/cloud_backup/presentation/cloud_backup_runner.dart';
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../support/app_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_cloud_backup_api.dart';
import '../../support/fake_key_store.dart';

const user = 'user-1'; // FakeAuthService's account
const ana = SignedInAccount(userId: user, email: 'ana@mail.ph');
const secret = 'correct horse';

/// Cloud backup on screen and by itself (M5.6b, ADR-051): Settings →
/// Account's Cloud backup card, the restore from the account, the daily
/// backup (CloudBackupController.runDaily, CloudBackupRunner), on a real
/// encrypted file against FakeCloudBackupApi.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory dir;
  late File dbFile;
  late FakeCloudBackupApi server;
  late MemoryCloudBackupKeyStore cloudKeys;
  late FakeAuthService auth;
  late FixedClock clock;
  late ProviderContainer container;

  /// Waits (in real time: isolates and file I/O) until [done].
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

  /// Taps outside the fake clock, so file and network work runs.
  Future<void> tapReal(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.runAsync(() => tester.tap(f));
    await tester.pump();
  }

  Finder button(String label) => find.widgetWithText(FilledButton, label);
  Finder inDialog(Finder f) =>
      find.descendant(of: find.byType(GlassDialog), matching: f);

  CentsyDatabase db() => container.read(databaseProvider).value!;

  Future<int> count(CentsyDatabase db, String t) async =>
      (await db.customSelect('SELECT COUNT(*) AS n FROM $t').getSingle())
          .read<int>('n');

  /// The app's database on a real encrypted file and the account's
  /// Cloud backup card; [runner] adds the daily backup. [on] turns cloud
  /// backup on first.
  Future<void> start(
    WidgetTester tester, {
    bool on = false,
    bool runner = false,
    Future<void> Function(CentsyDatabase db)? spoil,
    EntitlementService? entitlements,
    Map<String, Uint8List> files = const {},
  }) async {
    tester.view
      ..physicalSize = const Size(390, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final keys = FakeKeyStore();
    late String profileId;
    await tester.runAsync(() async {
      dir = Directory.systemTemp.createTempSync('centsy_cbs_');
      dbFile = File(p.join(dir.path, 'centsy.db'));
      final db = await CentsyDatabase.open(dbFile, keys);
      profileId = (await SeededApp.create(into: db)).profileId;
      await spoil?.call(db);
      await db.close();
    });
    server = FakeCloudBackupApi();
    server.files.addAll(files);
    cloudKeys = MemoryCloudBackupKeyStore();
    if (on) await cloudKeys.write((userId: user, passphrase: secret));
    auth = FakeAuthService(account: ana);
    clock = FixedClock(sampleClock.millis);
    container = ProviderContainer(
      overrides: [
        databaseFileProvider.overrideWith((ref) async => dbFile),
        databaseKeyStoreProvider.overrideWithValue(keys),
        clockProvider.overrideWithValue(clock),
        todayProvider.overrideWithValue(sampleToday),
        profileIdProvider.overrideWith((ref) => profileId),
        authServiceProvider.overrideWithValue(auth),
        cloudBackupApiProvider.overrideWithValue(server),
        cloudBackupKeyStoreProvider.overrideWithValue(cloudKeys),
        if (entitlements != null)
          entitlementServiceProvider.overrideWithValue(entitlements),
      ],
    );
    await tester.runAsync(() => container.read(databaseProvider.future));
    // Settings → Account, gone while the database reopens, as in the app.
    Widget page = Consumer(
      builder: (context, ref, _) => ref.watch(databaseReopeningProvider)
          ? const SizedBox()
          : const AccountScreen(),
    );
    if (runner) page = CloudBackupRunner(child: page);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildCentsyTheme(Brightness.light),
          home: page,
        ),
      ),
    );
    await pumpUntilFound(tester, find.text('Backups in your account'));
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

  /// Back up now, then waits until it is done.
  Future<void> backUpNow(WidgetTester tester) async {
    await tapReal(tester, button('Back up now'));
    await pumpUntil(
      tester,
      () => !container.read(cloudBackupControllerProvider).running,
    );
    await pumpUntil(
      tester,
      () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
    );
  }

  testWidgets('turning on asks for the passphrase twice, warns, then makes '
      'the first backup', (tester) async {
    await start(tester);
    expect(find.textContaining('Cloud backup is off'), findsOneWidget);
    expect(find.text('No backups in your account yet.'), findsOneWidget);

    await tapReal(tester, button('Turn on cloud backup'));
    await pumpUntilFound(tester, button('Turn on'));
    await tester.pump(const Duration(seconds: 1)); // the sheet slides up
    expect(find.textContaining('cannot be read on the server'), findsOne);
    expect(find.textContaining("can't be opened"), findsOneWidget);
    final first = find.widgetWithText(TextField, 'Passphrase');
    final repeat = find.widgetWithText(TextField, 'Repeat passphrase');
    await tester.enterText(first, 'short');
    await tester.enterText(repeat, 'short');
    await tester.pump();
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
    expect(tester.widget<FilledButton>(button('Turn on')).onPressed, isNull);
    await tester.enterText(first, secret);
    await tester.enterText(repeat, '${secret}x');
    await tester.pump();
    expect(find.text("The passphrases don't match."), findsOneWidget);
    await tester.enterText(repeat, secret);
    await tester.pump();

    await tapReal(tester, button('Turn on'));
    await pumpUntil(tester, () => server.files.length == 1);
    await pumpUntilFound(tester, find.text('Backed up to your account'));
    expect(await cloudKeys.read(), (userId: user, passphrase: secret));
    await pumpUntilFound(tester, find.textContaining('Last backup'));
    expect(find.text('Cloud backup is on. Not backed up yet.'), findsNothing);
    final name = server.files.keys.single;
    expect(
      find.text(cloudBackupTimeLabel(CloudBackupNames.parse(name)!)),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextButton, 'Restore'), findsOneWidget);

    // Back up now again a minute later: the same day keeps only the newer
    // one (CloudBackupRetention); a day later both are kept.
    clock.advance(const Duration(minutes: 1));
    await backUpNow(tester);
    expect(server.files.keys, isNot(contains(name)));
    expect(server.files, hasLength(1));
    clock.advance(const Duration(days: 1));
    await backUpNow(tester);
    expect(server.files, hasLength(2));
    expect(find.widgetWithText(TextButton, 'Restore'), findsNWidgets(2));
  });

  testWidgets('the card marks cloud backup as Pro, open to everyone until '
      'Pro is available (M6.1)', (tester) async {
    await start(tester);
    expect(find.byType(ProBadge), findsOneWidget);
    expect(
      find.text('Part of Centsy Pro. Open to everyone until Pro is available.'),
      findsOneWidget,
    );
    expect(button('Turn on cloud backup'), findsOneWidget);
  });

  testWidgets('a plan without cloud backup: no backing up, but turning off '
      'and the account\'s backups stay', (tester) async {
    final name = CloudBackupNames.forTime(DateTime.utc(2026, 11, 20, 9));
    await start(
      tester,
      on: true,
      entitlements: const EntitlementService(enforcesLimits: true),
      files: {name: Uint8List(2048)},
    );
    expect(
      find.text(
        'Making cloud backups needs a Centsy Pro subscription. Backups '
        'already in your account can still be restored.',
      ),
      findsOneWidget,
    );
    expect(button('Back up now'), findsNothing);
    expect(button('Turn on cloud backup'), findsNothing);
    expect(
      find.widgetWithText(TextButton, 'Turn off cloud backup'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextButton, 'Restore'), findsOneWidget);
    expect(server.uploads, 0);
  });

  testWidgets('a failed backup is explained, and the card says it was not '
      'made', (tester) async {
    await start(tester, on: true);
    expect(find.text('Cloud backup is on. Not backed up yet.'), findsOne);
    server.offline = true;
    await tapReal(tester, button('Back up now'));
    await pumpUntilFound(tester, find.text("Couldn't reach the server"));
    await tapReal(tester, inDialog(button('OK')));
    await pumpUntilFound(
      tester,
      find.textContaining('The last backup was not made'),
    );
    expect(server.files, isEmpty);

    server.offline = false;
    await backUpNow(tester);
    expect(server.files, hasLength(1));
    expect(find.textContaining('The last backup was not made'), findsNothing);
  });

  testWidgets('problems in the data: asks, then backs up anyway', (
    tester,
  ) async {
    await start(
      tester,
      on: true,
      spoil: (db) => db.customStatement(
        'UPDATE ledger_entries SET amount_minor = amount_minor + 1 '
        'WHERE rowid = (SELECT MIN(rowid) FROM ledger_entries)',
      ),
    );
    await tapReal(tester, button('Back up now'));
    await pumpUntilFound(tester, inDialog(button('Back up anyway')));
    expect(find.textContaining('found a problem'), findsOneWidget);
    await tapReal(tester, inDialog(find.widgetWithText(TextButton, 'Cancel')));
    expect(server.files, isEmpty);

    await tapReal(tester, button('Back up now'));
    await pumpUntilFound(tester, inDialog(button('Back up anyway')));
    await tapReal(tester, inDialog(button('Back up anyway')));
    await pumpUntil(tester, () => server.files.length == 1);
  });

  testWidgets('restore on a device without the passphrase: asks for it, '
      "confirms, and the backup's data opens", (tester) async {
    await start(tester, on: true);
    final first = db();
    late int transactions;
    await tester.runAsync(() async {
      transactions = await count(first, 'transactions');
    });
    await backUpNow(tester);
    expect(server.files, hasLength(1));

    // Off on this device: the passphrase is forgotten.
    await tapReal(
      tester,
      find.widgetWithText(
        TextButton,
        'Turn off cloud '
        'backup',
      ),
    );
    await pumpUntilFound(tester, find.text('Turn off cloud backup?'));
    await tapReal(tester, inDialog(button('Turn off cloud backup')));
    await pumpUntilFound(tester, button('Turn on cloud backup'));
    expect(await cloudKeys.read(), isNull);
    expect(server.files, hasLength(1), reason: 'the backups stay');
    // Data changes after the backup.
    await tester.runAsync(
      () => first.customStatement('UPDATE transactions SET deleted_at = 1'),
    );

    await tapReal(tester, find.widgetWithText(TextButton, 'Restore'));
    await pumpUntilFound(tester, find.text('Enter the passphrase'));
    await tester.enterText(find.byType(TextField), 'not the passphrase');
    await tester.pump();
    await tapReal(tester, inDialog(button('Open')));
    await pumpUntilFound(
      tester,
      find.text("That passphrase doesn't open this backup."),
    );
    await tester.enterText(find.byType(TextField), secret);
    await tester.pump();
    await tapReal(tester, inDialog(button('Open')));
    await pumpUntilFound(
      tester,
      find.text('Replace your data with this backup?'),
    );
    await tapReal(tester, inDialog(button('Restore')));

    CentsyDatabase? now;
    await pumpUntil(tester, () {
      final d = container.read(databaseProvider).value;
      if (d != null && d != first) now = d;
      return now != null && !container.read(databaseReopeningProvider);
    });
    expect(
      container.read(appNoticeProvider),
      'Backup restored from your account',
    );
    await tester.runAsync(() async {
      final live = await now!
          .customSelect(
            'SELECT COUNT(*) AS n FROM transactions WHERE deleted_at IS NULL',
          )
          .getSingle();
      expect(live.read<int>('n'), transactions);
    });
    final kept = Directory(p.join(dir.path, 'backups'))
        .listSync()
        .map((f) => p.basename(f.path))
        .where((n) => n.startsWith('centsy.replaced.'));
    expect(kept, isNotEmpty);
  });

  testWidgets('restore with the kept passphrase asks for none; cancelling '
      'changes nothing', (tester) async {
    await start(tester, on: true);
    final first = db();
    await backUpNow(tester);
    await tapReal(tester, find.widgetWithText(TextButton, 'Restore'));
    await pumpUntilFound(
      tester,
      find.text('Replace your data with this backup?'),
    );
    expect(find.text('Enter the passphrase'), findsNothing);
    await tapReal(tester, inDialog(find.widgetWithText(TextButton, 'Cancel')));
    await tester.pump();
    expect(container.read(databaseProvider).value, same(first));
    expect(Directory(p.join(dir.path, 'backups')).existsSync(), isFalse);

    // Gone from the account meanwhile: explained.
    server.files.clear();
    await tapReal(tester, find.widgetWithText(TextButton, 'Restore'));
    await pumpUntilFound(
      tester,
      find.text('That backup is no longer in your account'),
    );
    await tapReal(tester, inDialog(button('OK')));
  });

  testWidgets("the list explains when it can't load", (tester) async {
    await start(tester);
    server
      ..offline = true
      ..files['centsy-backup-20261127-010203.centsy'] = Uint8List(3);
    container.invalidate(cloudBackupListProvider);
    await pumpUntilFound(tester, find.textContaining("Couldn't load"));
    server.offline = false;
    await tapReal(tester, find.widgetWithText(TextButton, 'Try again'));
    await pumpUntilFound(tester, find.widgetWithText(TextButton, 'Restore'));
    expect(find.text('3 bytes'), findsOneWidget);
  });

  testWidgets('the runner makes the daily backup when the app starts', (
    tester,
  ) async {
    await start(tester, on: true, runner: true);
    await pumpUntil(tester, () => server.files.length == 1);
    await pumpUntilFound(tester, find.textContaining('Last backup'));
  });

  group('the daily backup', () {
    Future<bool> daily(WidgetTester tester) async => (await tester.runAsync(
      () => container.read(cloudBackupControllerProvider.notifier).runDaily(),
    ))!;

    testWidgets('once a day, only when on and signed in', (tester) async {
      await start(tester);
      expect(await daily(tester), isFalse, reason: 'off');
      await cloudKeys.write((userId: user, passphrase: secret));
      expect(await daily(tester), isTrue);
      expect(server.files, hasLength(1));
      clock.advance(const Duration(minutes: 5));
      expect(await daily(tester), isFalse, reason: 'already today');
      clock.advance(const Duration(days: 1));
      expect(await daily(tester), isTrue);
      expect(server.files, hasLength(2));
      // Recorded with the account it went to.
      final last = parseCloudBackupLast(
        await tester.runAsync<String?>(
          () => SettingsRepository(
            db(),
            clock: clock,
          ).read(SettingKeys.cloudBackupLast),
        ),
      );
      expect(last, (userId: user, at: clock.millis ~/ 1000 * 1000));

      await tester.runAsync(auth.signOut);
      expect(await daily(tester), isFalse, reason: 'signed out');
      expect(server.files, hasLength(2));
    });

    testWidgets('after a failure, waits a while before trying again', (
      tester,
    ) async {
      await start(tester, on: true);
      server.offline = true;
      expect(await daily(tester), isFalse);
      final activity = container.read(cloudBackupControllerProvider);
      expect(
        activity.error,
        isA<CloudBackupFailure>().having(
          (f) => f.problem,
          'problem',
          CloudBackupProblem.offline,
        ),
      );
      server.offline = false;
      clock.advance(const Duration(minutes: 10));
      expect(await daily(tester), isFalse, reason: 'too soon');
      expect(server.files, isEmpty);
      clock.advance(CloudBackupController.retryAfter);
      expect(await daily(tester), isTrue);
      expect(container.read(cloudBackupControllerProvider).error, isNull);
    });

    testWidgets('problems in the data: no backup, said in the card', (
      tester,
    ) async {
      await start(
        tester,
        on: true,
        spoil: (db) => db.customStatement(
          'UPDATE ledger_entries SET amount_minor = amount_minor + 1 '
          'WHERE rowid = (SELECT MIN(rowid) FROM ledger_entries)',
        ),
      );
      expect(await daily(tester), isFalse);
      expect(server.files, isEmpty);
      expect(
        container.read(cloudBackupControllerProvider).error,
        isA<BackupLedgerIssuesException>(),
      );
      await pumpUntilFound(
        tester,
        find.textContaining('the data check found problems'),
      );
    });
  });

  group('words', () {
    test('every problem has a message', () {
      for (final problem in CloudBackupProblem.values) {
        final (title, message) = cloudBackupFailureMessage(
          CloudBackupFailure(problem),
        );
        expect(title, isNotEmpty);
        expect(message, isNotEmpty);
        expect(
          cloudBackupProblemLine(CloudBackupFailure(problem)),
          startsWith('The last backup was not made'),
        );
      }
      expect(
        cloudBackupFailureMessage(const BackupDamagedException('test')).$1,
        'This backup is damaged',
      );
    });

    test('the last backup setting', () {
      expect(parseCloudBackupLast('u-1:1700'), (userId: 'u-1', at: 1700));
      for (final bad in [null, '', ':1', 'u-1:', 'u-1:x', '1700']) {
        expect(parseCloudBackupLast(bad), isNull, reason: bad);
      }
    });
  });
}
