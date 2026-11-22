import 'dart:convert';
import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/app/startup_screens.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/database_exceptions.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/backup/application/backup_service.dart';
import 'package:centsy_finance_tracker/features/backup/data/backup_exceptions.dart';
import 'package:centsy_finance_tracker/features/backup/presentation/backup_messages.dart';
import 'package:centsy_finance_tracker/features/backup/presentation/your_data_screen.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../support/app_harness.dart';
import '../../support/fake_file_dialogs.dart';
import '../../support/fake_key_store.dart';
import '../../support/sample_history.dart';

/// Settings → Your data on a real encrypted file: back up, export and
/// restore through stand-in file dialogs.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final clock = FixedClock(
    DateTime(2026, 11, 22, 9, 30).millisecondsSinceEpoch,
  );

  late Directory dir;
  late File dbFile;
  late FakeKeyStore keys;
  late FakeFileDialogs dialogs;
  late String profileId;
  late ProviderContainer container;

  BackupService backupService() => BackupService(
    databaseFile: dbFile,
    keyStore: keys,
    clock: clock,
    kdfIterations: 20000,
  );

  /// Waits (in real time: isolates and file I/O) until [done].
  Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
    final end = DateTime.now().add(const Duration(seconds: 60));
    while (!done()) {
      if (DateTime.now().isAfter(end)) fail('timed out');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pump();
  }

  Future<void> pumpUntilFound(WidgetTester tester, Finder f) =>
      pumpUntil(tester, () => f.evaluate().isNotEmpty);

  /// Taps outside the fake clock, so the work it starts (Drift opening a
  /// connection on a background isolate) runs in real time.
  Future<void> tapReal(WidgetTester tester, Finder f) =>
      tester.runAsync(() => tester.tap(f));

  /// A seeded encrypted database at [dbFile], closed again. [extra] runs
  /// on it first.
  Future<void> seed(
    WidgetTester tester, {
    Future<void> Function(CentsyDatabase db, SeededApp app)? extra,
  }) async {
    await tester.runAsync(() async {
      dir = Directory.systemTemp.createTempSync('centsy_your_data_');
      dbFile = File(p.join(dir.path, 'centsy.db'));
      keys = FakeKeyStore();
      dialogs = FakeFileDialogs();
      final db = await CentsyDatabase.open(dbFile, keys);
      final app = await SeededApp.create(into: db);
      await seedSampleHistory(app);
      profileId = app.profileId;
      await extra?.call(db, app);
      await db.close();
    });
  }

  Future<void> pumpScreen(WidgetTester tester) async {
    container = ProviderContainer(
      overrides: [
        databaseFileProvider.overrideWith((ref) async => dbFile),
        databaseKeyStoreProvider.overrideWithValue(keys),
        dataFileDialogsProvider.overrideWithValue(dialogs),
        clockProvider.overrideWithValue(clock),
        todayProvider.overrideWithValue(CalendarDate(2026, 11, 22)),
        backupServiceProvider.overrideWith((ref) => backupService()),
        profileIdProvider.overrideWith((ref) => profileId),
      ],
    );
    await tester.runAsync(() => container.read(databaseProvider.future));
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: buildCentsyTheme(Brightness.light),
          home: const YourDataScreen(),
        ),
      ),
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        final db = container.read(databaseProvider).value;
        container.dispose();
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

  Future<int> transactionCount(CentsyDatabase db) async =>
      (await db
              .customSelect('SELECT count(*) AS n FROM transactions')
              .getSingle())
          .read<int>('n');

  testWidgets('back up with a passphrase: checked, then saved', (tester) async {
    await seed(tester);
    await pumpScreen(tester);

    await tester.tap(find.text('Back up now'));
    await tester.pumpAndSettle();
    final backUp = find.widgetWithText(FilledButton, 'Back up');
    expect(tester.widget<FilledButton>(backUp).onPressed, isNull);

    await tester.enterText(
      find.widgetWithText(TextField, 'Passphrase'),
      'short',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Repeat passphrase'),
      'short',
    );
    await tester.pump();
    expect(find.text('Use at least 8 characters.'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Passphrase'),
      'correct horse',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Repeat passphrase'),
      'correct hors',
    );
    await tester.pump();
    expect(find.text("The passphrases don't match."), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Repeat passphrase'),
      'correct horse',
    );
    await tester.pump();
    await tester.tap(backUp);
    await tester.pump();
    expect(find.text('Making your backup…'), findsOneWidget);

    await pumpUntilFound(tester, find.text('Backup saved'));
    final saved = dialogs.saved.single;
    expect(saved.name, 'centsy-backup-20261122-0930.centsy');
    await tester.runAsync(() async {
      final copy = File(p.join(dir.path, 'saved.centsy'))
        ..writeAsBytesSync(saved.bytes);
      final manifest = await backupService().verify(
        copy,
        passphrase: 'correct horse',
      );
      expect(manifest.isEncrypted, isTrue);
    });
  });

  testWidgets('back up without protection warns; cancelling saves nothing', (
    tester,
  ) async {
    await seed(tester);
    await pumpScreen(tester);
    dialogs.confirmSave = false;

    await tester.tap(find.text('Back up now'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Protect with a passphrase'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Anyone who gets the file'), findsOneWidget);
    await tester.tap(find.text('Back up without protection'));
    await tester.pump();
    await pumpUntil(
      tester,
      () => find.text('Making your backup…').evaluate().isEmpty,
    );
    final out = Directory(p.join(dir.path, 'backup-out'));
    await pumpUntil(tester, () => !out.existsSync());
    expect(dialogs.saved, isEmpty);
    expect(find.text('Backup saved'), findsNothing);
  });

  testWidgets('problems found by the data check: back up anyway', (
    tester,
  ) async {
    await seed(
      tester,
      extra: (db, _) async {
        final entry = await db
            .customSelect(
              'SELECT id FROM ledger_entries WHERE category_id IS NOT NULL '
              'LIMIT 1',
            )
            .getSingle();
        await db.customStatement(
          'UPDATE ledger_entries SET amount_minor = amount_minor + 1 '
          'WHERE id = ?',
          [entry.read<String>('id')],
        );
      },
    );
    await pumpScreen(tester);

    await tester.tap(find.text('Back up now'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Protect with a passphrase'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back up without protection'));
    await tester.pump();
    await pumpUntilFound(tester, find.text('Back up anyway'));
    expect(find.textContaining('Centsy found'), findsOneWidget);
    await tester.tap(find.text('Back up anyway'));
    await tester.pump();
    await pumpUntilFound(tester, find.text('Backup saved'));
    expect(dialogs.saved, hasLength(1));
  });

  testWidgets('export: a period with rows is saved, an empty one is not', (
    tester,
  ) async {
    await seed(tester);
    await pumpScreen(tester);

    await tester.tap(find.text('Export transactions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All transactions'));
    await tester.pump();
    await pumpUntilFound(tester, find.textContaining('Exported'));
    final csv = utf8.decode(dialogs.saved.single.bytes);
    expect(csv, startsWith('Date,Time,Type'));

    // Clear the toast before tapping under it.
    ScaffoldMessenger.of(
      tester.element(find.byType(YourDataScreen)),
    ).removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Export transactions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Last year'));
    await tester.pump();
    await pumpUntilFound(tester, find.textContaining('No transactions'));
    expect(dialogs.saved, hasLength(1));
  });

  testWidgets(
    'restore: wrong passphrase, then the right one, replaces the data',
    (tester) async {
      late File backup;
      late int before;
      await seed(
        tester,
        extra: (db, app) async {
          backup = (await backupService().create(
            db,
            File(p.join(dir.path, 'out', 'b.centsy'))
              ..parent.createSync(recursive: true),
            passphrase: 'correct horse',
          )).file;
          before = await transactionCount(db);
          // Recorded after the backup: gone once it is restored.
          final food = (await (db.select(
            db.categoryTable,
          )..where((c) => c.name.equals('Food'))).getSingle()).id;
          await LedgerService(
            LedgerRepository(
              db,
              clock: clock,
              ids: UuidV7Generator(clock: clock),
            ),
          ).record(
            app.profileId,
            ExpenseDraft(
              accountId: app.accountIds['cash']!,
              lines: [CategoryLine(food, Money(100, Currencies.php))],
              occurredOn: CalendarDate(2026, 11, 22),
            ),
          );
        },
      );
      await pumpScreen(tester);
      dialogs.toPick = backup;

      await tapReal(tester, find.text('Restore from a backup'));
      await pumpUntilFound(tester, find.text('Enter the passphrase'));
      await tester.enterText(find.byType(TextField), 'wrong horse');
      await tester.pump();
      await tapReal(tester, find.text('Open'));
      await tester.pump();
      await pumpUntilFound(
        tester,
        find.text("That passphrase doesn't open this backup."),
      );

      await tester.enterText(find.byType(TextField), 'correct horse');
      await tester.pump();
      await tapReal(tester, find.text('Open'));
      await tester.pump();
      await pumpUntilFound(
        tester,
        find.text('Replace your data with this backup?'),
      );
      expect(find.text('Made Nov 22, 2026 at 9:30 AM'), findsOneWidget);

      final reopened = <CentsyDatabase>[];
      final first = container.read(databaseProvider).value;
      await tapReal(tester, find.widgetWithText(FilledButton, 'Restore'));
      await tester.pump();
      await pumpUntil(tester, () {
        final db = container.read(databaseProvider).value;
        if (db != null && db != first) reopened.add(db);
        return reopened.isNotEmpty &&
            !container.read(databaseReopeningProvider);
      });
      expect(container.read(appNoticeProvider), 'Backup restored');
      await tester.runAsync(() async {
        expect(await transactionCount(reopened.first), before);
      });
      final kept = Directory(p.join(dir.path, 'backups'))
          .listSync()
          .map((f) => p.basename(f.path))
          .where((n) => n.startsWith('centsy.replaced.'));
      expect(kept, isNotEmpty);
      expect(Directory(p.join(dir.path, 'backup-in')).existsSync(), isFalse);
    },
  );

  testWidgets('restore: a file that is not a backup changes nothing', (
    tester,
  ) async {
    await seed(tester);
    await pumpScreen(tester);
    dialogs.toPick = File(p.join(dir.path, 'notes.txt'))
      ..writeAsStringSync('hello');
    final db = container.read(databaseProvider).value;

    await tapReal(tester, find.text('Restore from a backup'));
    await pumpUntilFound(tester, find.text("This isn't a Centsy backup"));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(container.read(databaseProvider).value, same(db));
    expect(BackupService.pendingRestoreFile(dbFile).existsSync(), isFalse);
  });

  testWidgets('restore: cancelling at the confirmation changes nothing', (
    tester,
  ) async {
    late File backup;
    await seed(
      tester,
      extra: (db, _) async {
        backup = (await backupService().create(
          db,
          File(p.join(dir.path, 'out', 'b.centsy'))
            ..parent.createSync(recursive: true),
        )).file;
      },
    );
    await pumpScreen(tester);
    dialogs.toPick = backup;

    await tapReal(tester, find.text('Restore from a backup'));
    await pumpUntilFound(
      tester,
      find.text('Replace your data with this backup?'),
    );
    await tester.tap(find.text('Cancel'));
    final restoreDir = Directory(p.join(dir.path, 'restore'));
    await pumpUntil(tester, () => !restoreDir.existsSync());
    expect(find.byType(GlassDialog), findsNothing);
    expect(BackupService.pendingRestoreFile(dbFile).existsSync(), isFalse);
    expect(container.read(databaseReopeningProvider), isFalse);
  });

  group('start-up error screen', () {
    Future<void> pumpError(
      WidgetTester tester,
      Object error, {
      void Function(BuildContext)? onRestore,
    }) => tester.pumpWidget(
      MaterialApp(
        theme: buildCentsyTheme(Brightness.light),
        home: StartupErrorScreen(
          error: error,
          onRetry: () {},
          onRestore: onRestore,
        ),
      ),
    );

    testWidgets('offers a restore when a backup can help', (tester) async {
      var asked = 0;
      await pumpError(
        tester,
        const DatabaseKeyMissingException('f'),
        onRestore: (_) => asked++,
      );
      expect(find.textContaining('you can restore it'), findsOneWidget);
      await tester.tap(find.text('Restore from a backup'));
      expect(asked, 1);

      await pumpError(
        tester,
        const DatabaseNewerThanAppException(9, 4),
        onRestore: (_) => asked++,
      );
      expect(find.text('Restore from a backup'), findsNothing);

      await pumpError(tester, const DatabaseCorruptException());
      expect(find.text('Restore from a backup'), findsNothing);
    });

    test('which failures a backup can recover from', () {
      expect(
        StartupErrorScreen.canRestoreFrom(const DatabaseKeyMismatchException()),
        isTrue,
      );
      expect(
        StartupErrorScreen.canRestoreFrom(const DatabaseCorruptException()),
        isTrue,
      );
      expect(StartupErrorScreen.canRestoreFrom(StateError('x')), isFalse);
    });
  });

  group('wording', () {
    test('every failure says nothing was changed', () {
      for (final e in <Object>[
        const BackupNotRecognizedException('x'),
        const BackupTooLargeException(),
        const BackupDamagedException('x'),
        const BackupNewerThanAppException(schemaVersion: 9, formatVersion: 1),
        const BackupWrongPassphraseException(),
        const DatabaseKeyMissingException('f'),
        StateError('disk full'),
      ]) {
        final (title, message) = backupFailureMessage(e);
        expect(title, isNotEmpty);
        expect(
          message,
          anyOf(
            contains('Nothing was changed'),
            contains('Nothing was restored'),
          ),
          reason: '$e',
        );
      }
    });

    test('export periods', () {
      final jan = CalendarDate(2027, 1, 15);
      expect(ExportPeriod.all.range(jan), (null, null));
      expect(ExportPeriod.lastMonth.range(jan), (
        CalendarDate(2026, 12, 1),
        CalendarDate(2026, 12, 31),
      ));
      expect(ExportPeriod.thisMonth.range(CalendarDate(2028, 2, 3)), (
        CalendarDate(2028, 2, 1),
        CalendarDate(2028, 2, 29),
      ));
      expect(ExportPeriod.thisYear.range(jan), (
        CalendarDate(2027, 1, 1),
        CalendarDate(2027, 12, 31),
      ));
      expect(ExportPeriod.lastYear.range(jan), (
        CalendarDate(2026, 1, 1),
        CalendarDate(2026, 12, 31),
      ));
    });
  });
}
