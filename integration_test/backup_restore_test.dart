// M3.8 acceptance (MASTER_ROADMAP): restore from a backup on a device
// whose key was lost, in the real app, then back up again. Measures the
// passphrase work (PBKDF2, 600,000 iterations) on this device.
//
//   flutter test integration_test/backup_restore_test.dart -d <device>
//
// Uses its own folder and an in-memory key store, so the app's real data
// and keys on the device are untouched. The file dialogs are stood in for
// (they are the operating system's).
import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/app/router.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/app_lock/application/app_lock.dart';
import 'package:centsy_finance_tracker/features/backup/application/backup_service.dart';
import 'package:centsy_finance_tracker/features/backup/presentation/your_data_screen.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../test/support/app_harness.dart';
import '../test/support/fake_app_lock.dart';
import '../test/support/fake_file_dialogs.dart';
import '../test/support/fake_key_store.dart';
import '../test/support/fake_reminder_scheduler.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('locked data restored from a backup, then backed up again', (
    tester,
  ) async {
    final dir = Directory(
      p.join(
        (await getApplicationSupportDirectory()).path,
        'integration_test',
        'backup_restore',
      ),
    );
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final file = File(p.join(dir.path, 'centsy.db'));
    final keys = FakeKeyStore();
    final dialogs = FakeFileDialogs();
    const passphrase = 'correct horse battery';

    // A device with data and a protected backup of it.
    final backupsOff = BackupService(databaseFile: file, keyStore: keys);
    late int backedUpTransactions;
    final made = Stopwatch()..start();
    {
      final db = await CentsyDatabase.open(file, keys);
      final app = await SeededApp.create(into: db);
      final backup = await backupsOff.create(
        db,
        File(p.join(dir.path, 'out', 'b.centsy'))
          ..parent.createSync(recursive: true),
        passphrase: passphrase,
      );
      made.stop();
      dialogs.toPick = backup.file;
      backedUpTransactions = backup.manifest.counts['transactions']!;
      // Recorded after the backup: gone once it is restored.
      final food = (await (db.select(
        db.categoryTable,
      )..where((c) => c.name.equals('Food'))).getSingle()).id;
      await LedgerService(
        LedgerRepository(
          db,
          clock: const SystemClock(),
          ids: UuidV7Generator(),
        ),
      ).record(
        app.profileId,
        ExpenseDraft(
          accountId: app.accountIds['cash']!,
          lines: [CategoryLine(food, Money(100, Currencies.php))],
          occurredOn: sampleToday,
        ),
      );
      await db.close();
    }
    debugPrint('BACKUP_CREATE_MS=${made.elapsedMilliseconds}');
    // The key is lost (e.g. after a system reset).
    keys.key = null;

    final container = ProviderContainer(
      overrides: [
        databaseFileProvider.overrideWith((ref) async => file),
        databaseKeyStoreProvider.overrideWithValue(keys),
        dataFileDialogsProvider.overrideWithValue(dialogs),
        todayProvider.overrideWithValue(sampleToday),
        reminderSchedulerProvider.overrideWithValue(FakeReminderScheduler()),
        // The device's own app lock (secure storage) stays out of it.
        appLockStoreProvider.overrideWithValue(MemoryAppLockStore()),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(container: container, child: const CentsyApp()),
    );

    Future<void> waitFor(Finder f, {int seconds = 30}) async {
      for (var i = 0; i < seconds * 10 && f.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      if (f.evaluate().isEmpty) {
        debugPrint(
          'ON SCREEN: '
          '${find.byType(Text).evaluate().map((e) => (e.widget as Text).data).join(' / ')}',
        );
      }
      expect(f, findsWidgets);
      await tester.pump();
    }

    await waitFor(find.text('Your data is locked'));
    await tester.tap(find.text('Restore from a backup'));
    await waitFor(find.text('Enter the passphrase'));
    await tester.enterText(find.byType(TextField), passphrase);
    await tester.pump();
    final checked = Stopwatch()..start();
    await tester.tap(find.text('Open'));
    await waitFor(find.text('Replace your data with this backup?'));
    checked.stop();
    debugPrint('RESTORE_CHECK_MS=${checked.elapsedMilliseconds}');
    await tester.tap(find.widgetWithText(FilledButton, 'Restore'));
    await waitFor(find.text('Backup restored'));
    await waitFor(find.text('Available to spend'));

    // A new key was saved, the data is the backup's, and the locked file
    // was kept.
    expect(keys.key, isNotNull);
    final db = container.read(dbProvider);
    final count =
        (await db
                .customSelect('SELECT count(*) AS n FROM transactions')
                .getSingle())
            .read<int>('n');
    expect(count, backedUpTransactions);
    expect(
      Directory(p.join(dir.path, 'backups')).listSync().any(
        (f) => p.basename(f.path).startsWith('centsy.replaced.'),
      ),
      isTrue,
    );

    // And a new backup from Settings → Your data.
    container.read(routerProvider).go(yourDataPath);
    await waitFor(find.text('Back up now'));
    await tester.tap(find.text('Back up now'));
    await waitFor(find.text('Repeat passphrase'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Passphrase'),
      passphrase,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Repeat passphrase'),
      passphrase,
    );
    await tester.pump();
    final again = Stopwatch()..start();
    await tester.tap(find.widgetWithText(FilledButton, 'Back up'));
    await waitFor(find.text('Backup saved'));
    again.stop();
    debugPrint('BACKUP_FROM_SCREEN_MS=${again.elapsedMilliseconds}');
    expect(dialogs.saved, hasLength(1));

    // Restore again from Settings → Your data, with the database open:
    // the app closes it, swaps the backup in and opens it again (on a
    // phone, M7.5, this stayed on "Opening Centsy").
    await tester.pump(const Duration(seconds: 5)); // the toast goes
    await tester.tap(find.text('Restore from a backup'));
    await waitFor(find.text('Enter the passphrase'));
    await tester.enterText(find.byType(TextField), passphrase);
    await tester.pump();
    await tester.tap(find.text('Open'));
    await waitFor(find.text('Replace your data with this backup?'));
    final reopened = Stopwatch()..start();
    await tester.tap(find.widgetWithText(FilledButton, 'Restore'));
    await waitFor(find.text('Backup restored'));
    reopened.stop();
    debugPrint('RESTORE_FROM_SETTINGS_MS=${reopened.elapsedMilliseconds}');
    expect(container.read(databaseReopeningProvider), isFalse);
  });
}
