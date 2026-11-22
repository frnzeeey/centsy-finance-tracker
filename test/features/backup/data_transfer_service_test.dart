import 'dart:convert';
import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/features/backup/application/backup_service.dart';
import 'package:centsy_finance_tracker/features/backup/application/csv_export_service.dart';
import 'package:centsy_finance_tracker/features/backup/application/data_transfer_service.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../support/app_harness.dart';
import '../../support/fake_file_dialogs.dart';
import '../../support/fake_key_store.dart';
import '../../support/sample_history.dart';

/// Backups and exports handed to the system's file dialogs: complete,
/// checked files only, and no working copies left behind.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory dir;
  late File dbFile;
  late CentsyDatabase db;
  late SeededApp app;
  late BackupService backups;
  late FakeFileDialogs dialogs;
  late DataTransferService transfer;
  // 2026-11-22 09:30 local.
  final clock = FixedClock(
    DateTime(2026, 11, 22, 9, 30).millisecondsSinceEpoch,
  );

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('centsy_transfer_');
    dbFile = File(p.join(dir.path, 'centsy.db'));
    final keys = FakeKeyStore();
    db = await CentsyDatabase.open(dbFile, keys);
    app = await SeededApp.create(into: db);
    await seedSampleHistory(app);
    backups = BackupService(
      databaseFile: dbFile,
      keyStore: keys,
      clock: clock,
      kdfIterations: 20000,
    );
    dialogs = FakeFileDialogs();
    transfer = DataTransferService(
      backups: backups,
      dialogs: dialogs,
      clock: clock,
    );
  });

  tearDown(() async {
    await db.close();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Best-effort on Windows.
    }
  });

  Directory work(String name) => Directory(p.join(dir.path, name));

  test('a backup is checked, then saved under its dated name', () async {
    final prepared = await transfer.prepareBackup(
      db,
      passphrase: 'correct horse',
    );
    expect(prepared.manifest.isEncrypted, isTrue);
    expect(await transfer.saveBackup(prepared), isTrue);
    expect(work('backup-out').existsSync(), isFalse);

    final saved = dialogs.saved.single;
    expect(saved.name, 'centsy-backup-20261122-0930.centsy');
    final copy = File(p.join(dir.path, 'copy.centsy'))
      ..writeAsBytesSync(saved.bytes);
    final manifest = await backups.verify(copy, passphrase: 'correct horse');
    expect(manifest.databaseSha256, prepared.manifest.databaseSha256);
  });

  test('a cancelled save leaves nothing behind', () async {
    dialogs.confirmSave = false;
    final prepared = await transfer.prepareBackup(
      db,
      passphrase: 'correct horse',
    );
    expect(await transfer.saveBackup(prepared), isFalse);
    expect(dialogs.saved, isEmpty);
    expect(work('backup-out').existsSync(), isFalse);
  });

  test('a failed backup leaves nothing behind', () async {
    await expectLater(
      transfer.prepareBackup(db, passphrase: 'short'),
      throwsArgumentError,
    );
    expect(work('backup-out').existsSync(), isFalse);
  });

  test('a picked backup is copied in and cleared afterwards', () async {
    final source = File(p.join(dir.path, 'elsewhere.centsy'))
      ..writeAsStringSync('x');
    dialogs.toPick = source;
    final picked = await transfer.pickBackup();
    expect(p.isWithin(work('backup-in').path, picked!.path), isTrue);
    transfer.clearPicked();
    expect(work('backup-in').existsSync(), isFalse);

    dialogs.toPick = null;
    expect(await transfer.pickBackup(), isNull);
  });

  test('CSV export: rows counted, nothing to export opens no dialog', () async {
    final export = CsvExportService(db);
    final rows = await transfer.exportTransactions(export, app.profileId);
    final saved = dialogs.saved.single;
    expect(saved.name, 'centsy-transactions-20261122.csv');
    expect(saved.mimeType, 'text/csv');
    // UTF-8 byte order mark first (utf8.decode drops it).
    expect(saved.bytes.take(3), [0xEF, 0xBB, 0xBF]);
    final text = utf8.decode(saved.bytes);
    expect(text, startsWith(CsvExportService.header.join(',')));
    expect(rows, greaterThan(0));
    expect('\r\n'.allMatches(text).length, rows! + 1);

    expect(
      await transfer.exportTransactions(
        export,
        app.profileId,
        from: CalendarDate(2001, 1, 1),
        to: CalendarDate(2001, 12, 31),
      ),
      0,
    );
    expect(dialogs.saved, hasLength(1));

    dialogs.confirmSave = false;
    expect(await transfer.exportTransactions(export, app.profileId), isNull);
  });
}
