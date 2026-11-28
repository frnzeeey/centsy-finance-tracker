import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_providers.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/backup/application/backup_service.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_integrity_service.dart';
import 'package:centsy_finance_tracker/features/sync/application/guest_migration_service.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_providers.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_service.dart';
import 'package:centsy_finance_tracker/features/sync/data/migration_builder.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_api.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_store.dart';
import 'package:centsy_finance_tracker/features/sync/presentation/join_account_flow.dart';
import 'package:centsy_finance_tracker/features/sync/presentation/sync_section.dart';
import 'package:drift/drift.dart' show Variable, driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../support/app_harness.dart';
import '../../support/fake_auth_service.dart';
import '../../support/fake_key_store.dart';
import '../../support/fake_sync_server.dart';

const user = 'user-1'; // FakeAuthService's account
const ana = SignedInAccount(userId: user, email: 'ana@mail.ph');

/// The merge choices on screen (M5.5b, ADR-050): turning sync on with an
/// account that holds another device's data, on a real encrypted file. The
/// account's device is a sample ledger already syncing through
/// FakeSyncServer; this device has its own sample ledger.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory dir;
  late File dbFile;
  late FakeKeyStore keys;
  late FakeSyncServer server;
  late SeededApp account;
  late String profileId;
  late ProviderContainer container;
  late FakeAuthService auth;

  IdGenerator ids() => UuidV7Generator(clock: sampleClock);

  /// Waits (in real time: isolates and file I/O) until [done]. The fake
  /// clock moves along too, as the real one would. Without it, after a
  /// refused turn-on the database's close waited forever: something waits
  /// on a fake-clock timer (not identified). Moving the fake clock frees it.
  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    final end = DateTime.now().add(const Duration(seconds: 60));
    while (!done()) {
      if (DateTime.now().isAfter(end)) fail('timed out');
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

  Future<int> count(CentsyDatabase db, String t) async =>
      (await db.customSelect('SELECT COUNT(*) AS n FROM $t').getSingle())
          .read<int>('n');

  /// The id of the only live account named Cash (throws if there are two).
  Future<String> cashIdOf(CentsyDatabase db) async =>
      (await db
              .customSelect(
                "SELECT id FROM accounts WHERE name = 'Cash' "
                'AND deleted_at IS NULL',
              )
              .getSingle())
          .read<String>('id');

  Future<int> cashOf(CentsyDatabase db) async =>
      (await db
              .customSelect(
                'SELECT COALESCE(SUM(amount_minor), 0) AS b FROM ledger_entries '
                'WHERE is_live = 1 AND account_id = ?',
                variables: [Variable(await cashIdOf(db))],
              )
              .getSingle())
          .read<int>('b');

  Future<void> start(
    WidgetTester tester, {
    Future<void> Function(CentsyDatabase db)? spoil,
  }) async {
    tester.view
      ..physicalSize = const Size(390, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      dir = Directory.systemTemp.createTempSync('centsy_join_');
      dbFile = File(p.join(dir.path, 'centsy.db'));
      keys = FakeKeyStore();
      server = FakeSyncServer();
      account = await SeededApp.create();
      await SyncService(
        SyncStore(account.db, clock: sampleClock, ids: ids()),
        server.api(user),
        currentUserId: () => user,
      ).turnOn(account.profileId);
      final db = await CentsyDatabase.open(dbFile, keys);
      profileId = (await SeededApp.create(into: db)).profileId;
      await spoil?.call(db);
      await db.close();
    });
    auth = FakeAuthService(account: ana);
    container = ProviderContainer(
      overrides: [
        databaseFileProvider.overrideWith((ref) async => dbFile),
        databaseKeyStoreProvider.overrideWithValue(keys),
        clockProvider.overrideWithValue(sampleClock),
        todayProvider.overrideWithValue(sampleToday),
        profileIdProvider.overrideWith((ref) => profileId),
        authServiceProvider.overrideWithValue(auth),
        syncApiProvider.overrideWithValue(server.api(user)),
      ],
    );
    await tester.runAsync(() => container.read(databaseProvider.future));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildCentsyTheme(Brightness.light),
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) =>
                  // Gone while the database reopens, as in the app.
                  ref.watch(databaseReopeningProvider)
                  ? const SizedBox()
                  : ListView(children: const [SyncSection(account: ana)]),
            ),
          ),
        ),
      ),
    );
    await pumpUntilFound(tester, button('Turn on sync'));
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        final db = container.read(databaseProvider).value;
        container.dispose();
        auth.dispose();
        await db?.close();
        await account.db.close();
        await Future<void>.delayed(const Duration(milliseconds: 50));
        try {
          dir.deleteSync(recursive: true);
        } on FileSystemException {
          // Best-effort on Windows.
        }
      });
    });
  }

  /// Turn on sync → its dialog → the account holds data: the choice.
  Future<void> reachChoice(WidgetTester tester) async {
    await tapReal(tester, button('Turn on sync'));
    await pumpUntilFound(tester, inDialog(button('Turn on sync')));
    await tapReal(tester, inDialog(button('Turn on sync')));
    await pumpUntilFound(tester, find.text('Your account already has data'));
  }

  /// Waits for the reopened database and returns it.
  Future<CentsyDatabase> reopened(
    WidgetTester tester,
    CentsyDatabase first,
  ) async {
    CentsyDatabase? now;
    await pumpUntil(tester, () {
      final db = container.read(databaseProvider).value;
      if (db != null && db != first) now = db;
      return now != null && !container.read(databaseReopeningProvider);
    });
    return now!;
  }

  testWidgets('merge both: tick a matching account, confirm, and the '
      'merged data opens with the old copy kept', (tester) async {
    await start(tester);
    final first = container.read(databaseProvider).value!;
    late int mine;
    late int cashHere;
    late int cashThere;
    late String cashId;
    await tester.runAsync(() async {
      mine = await count(first, 'transactions');
      cashHere = await cashOf(first);
      cashThere = await cashOf(account.db);
      cashId = await cashIdOf(account.db);
    });
    await reachChoice(tester);

    await tapReal(tester, button('Merge both'));
    await pumpUntilFound(tester, find.text('Combine matching items'));
    expect(find.textContaining('built-in categories are combined'), findsOne);
    expect(find.text('Accounts'), findsOneWidget);
    expect(find.text('PHP account'), findsWidgets);
    await tapReal(tester, find.widgetWithText(CheckboxListTile, 'Cash'));
    await tapReal(tester, button('Continue'));
    await pumpUntilFound(
      tester,
      find.text('Merge this device with your account?'),
    );
    expect(find.textContaining('one entered on both devices'), findsOne);

    await tapReal(tester, inDialog(button('Merge')));
    final db = await reopened(tester, first);
    expect(
      container.read(appNoticeProvider),
      "This device's data is merged with your account",
    );
    await tester.runAsync(() async {
      final profiles = await db.select(db.profileTable).get();
      expect(profiles.map((r) => r.id), [account.profileId]);
      expect(
        await count(db, 'transactions'),
        await count(account.db, 'transactions') + mine,
      );
      expect(
        await SyncStore(db, clock: sampleClock, ids: ids()).linkedUser(),
        user,
      );
      // One Cash account, holding both devices' money.
      expect(await cashIdOf(db), cashId);
      expect(await cashOf(db), cashHere + cashThere);
    });
    final kept = Directory(p.join(dir.path, 'backups'))
        .listSync()
        .map((f) => p.basename(f.path))
        .where((n) => n.startsWith('centsy.replaced.'));
    expect(kept, isNotEmpty);
  });

  testWidgets("use your account's data: confirmed, then only the account's "
      'data opens', (tester) async {
    await start(tester);
    final first = container.read(databaseProvider).value!;
    await reachChoice(tester);

    await tapReal(
      tester,
      find.widgetWithText(OutlinedButton, "Use your account's data"),
    );
    await pumpUntilFound(
      tester,
      find.text("Use your account's data on this device?"),
    );
    // Cancel changes nothing.
    await tapReal(tester, find.widgetWithText(TextButton, 'Cancel'));
    expect(BackupService.pendingRestoreFile(dbFile).existsSync(), isFalse);
    expect(container.read(databaseProvider).value, same(first));

    await reachChoice(tester);
    await tapReal(
      tester,
      find.widgetWithText(OutlinedButton, "Use your account's data"),
    );
    await pumpUntilFound(tester, inDialog(button('Replace')));
    await tapReal(tester, inDialog(button('Replace')));
    final db = await reopened(tester, first);
    expect(
      container.read(appNoticeProvider),
      "This device now uses your account's data",
    );
    await tester.runAsync(() async {
      expect(
        await count(db, 'transactions'),
        await count(account.db, 'transactions'),
      );
    });
  });

  testWidgets("this device's data failing its check blocks a merge, and "
      'says so', (tester) async {
    await start(
      tester,
      spoil: (db) => db.customStatement(
        'UPDATE ledger_entries SET amount_minor = amount_minor + 1 '
        'WHERE rowid = (SELECT MIN(rowid) FROM ledger_entries)',
      ),
    );
    final first = container.read(databaseProvider).value!;
    await reachChoice(tester);
    await tapReal(tester, button('Merge both'));
    await pumpUntilFound(tester, button('Continue'));
    await tapReal(tester, button('Continue'));
    await pumpUntilFound(tester, inDialog(button('Merge')));
    await tapReal(tester, inDialog(button('Merge')));
    await pumpUntilFound(tester, find.text("This device's data has problems"));
    expect(BackupService.pendingRestoreFile(dbFile).existsSync(), isFalse);
    expect(Directory(p.join(dir.path, 'migration-work')).existsSync(), isFalse);
    expect(container.read(databaseProvider).value, same(first));
  });

  group('matches page', () {
    const plan = MergePlan(
      localProfileId: 'here',
      cloudProfileId: 'there',
      matches: [
        MergeMatch(
          kind: MergeKind.category,
          localId: 'equity',
          cloudId: 'e2',
          name: 'Opening balance',
          automatic: true,
          detail: 'equity',
        ),
        MergeMatch(
          kind: MergeKind.account,
          localId: 'cash',
          cloudId: 'c2',
          name: 'Cash',
          automatic: false,
          detail: 'PHP',
        ),
        MergeMatch(
          kind: MergeKind.category,
          localId: 'pets',
          cloudId: 'p2',
          name: 'Pets',
          automatic: false,
          detail: 'expense',
        ),
        MergeMatch(
          kind: MergeKind.category,
          localId: 'vet',
          cloudId: 'v2',
          name: 'Vet',
          automatic: false,
          detail: 'expense',
          parentLocalId: 'pets',
        ),
      ],
    );

    late Future<Set<String>?> pushed;

    Future<void> open(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(390, 1200)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildCentsyTheme(Brightness.light),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => pushed = Navigator.of(context).push<Set<String>>(
                MaterialPageRoute(
                  builder: (_) => const MergeMatchesPage(plan: plan),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('nothing is ticked at first; a subcategory waits for its '
        'parent, and unticking the parent unticks it', (tester) async {
      await open(tester);

      CheckboxListTile tile(String name) => tester.widget<CheckboxListTile>(
        find.widgetWithText(CheckboxListTile, name),
      );
      expect(
        find.text('1 built-in category is combined automatically.'),
        findsOne,
      );
      expect(find.text('Opening balance'), findsNothing);
      expect(tile('Cash').value, isFalse);
      expect(tile('Vet').onChanged, isNull);
      expect(
        find.text('Expense subcategory of Pets. Combine it first.'),
        findsOne,
      );

      await tester.tap(find.text('Pets'));
      await tester.pump();
      expect(tile('Vet').onChanged, isNotNull);
      await tester.tap(find.text('Vet'));
      await tester.pump();
      expect(tile('Vet').value, isTrue);
      await tester.tap(find.text('Pets'));
      await tester.pump();
      expect(tile('Vet').value, isFalse);

      for (final name in ['Pets', 'Vet', 'Cash']) {
        await tester.tap(find.text(name));
        await tester.pump();
      }
      await tester.tap(button('Continue'));
      await tester.pumpAndSettle();
      expect(await pushed, {'pets', 'vet', 'cash'});
    });

    testWidgets('closing the page picks nothing', (tester) async {
      await open(tester);
      expect(find.text('Combine matching items'), findsOne);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Combine matching items'), findsNothing);
      expect(await pushed, isNull);
    });

    testWidgets('the page reads out cleanly', (tester) async {
      final handle = tester.ensureSemantics();
      await open(tester);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      // Text contrast is enforced on exact token pairs (contrast_test.dart):
      // Flutter's pixel-sampling textContrastGuideline reads anti-aliased
      // Manrope edges as 1.4:1 (see test/app/accessibility_test.dart).
      handle.dispose();
    });
  });

  test('failures are explained in words, and nothing changed', () {
    final blocked = joinFailureMessage(
      MigrationBlockedException(IntegrityReport(const [], Duration.zero)),
    );
    expect(blocked.$1, "This device's data has problems");
    final offline = joinFailureMessage(const SyncFailure(SyncProblem.offline));
    expect(offline.$2, startsWith(syncProblemMessage(SyncProblem.offline)));
    expect(offline.$2, endsWith('Nothing changed on this device.'));
    expect(
      joinFailureMessage(const MigrationCheckException('x')).$2,
      contains('nothing changed'),
    );
    expect(joinFailureMessage(StateError('x')).$1, 'Something went wrong');
  });
}
