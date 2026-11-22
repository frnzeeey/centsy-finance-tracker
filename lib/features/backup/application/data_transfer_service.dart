import 'dart:convert';
import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:path/path.dart' as p;

import '../../../core/database/centsy_database.dart';
import '../data/backup_format.dart';
import '../data/data_file_dialogs.dart';
import 'backup_service.dart';
import 'csv_export_service.dart';

/// Joins the backup and export services to the system's file dialogs
/// (Settings → Your data). Files are made in the app's own folder first
/// and handed to the dialog only once complete and checked; the working
/// copies are removed afterwards.
class DataTransferService {
  DataTransferService({
    required this.backups,
    required this.dialogs,
    this.clock = const SystemClock(),
  });

  final BackupService backups;
  final DataFileDialogs dialogs;
  final Clock clock;

  Directory get _outbox =>
      Directory(p.join(backups.databaseFile.parent.path, 'backup-out'));
  Directory get _inbox =>
      Directory(p.join(backups.databaseFile.parent.path, 'backup-in'));

  DateTime get _nowLocal =>
      DateTime.fromMillisecondsSinceEpoch(clock.nowMillis());

  /// Makes a backup of [db] in the app's folder (BackupService.create,
  /// which reads it back before returning). Hand it to [saveBackup].
  /// BackupException and friends propagate, leaving nothing behind.
  Future<BackupResult> prepareBackup(
    CentsyDatabase db, {
    String? passphrase,
    bool allowLedgerIssues = false,
  }) async {
    final out = _fresh(_outbox);
    try {
      return await backups.create(
        db,
        File(p.join(out.path, BackupFormat.fileName(_nowLocal))),
        passphrase: passphrase,
        allowLedgerIssues: allowLedgerIssues,
      );
    } catch (_) {
      _remove(out);
      rethrow;
    }
  }

  /// Asks where to save a [prepareBackup] result and writes it there.
  /// Returns false if the user cancelled. The working copy is removed
  /// either way.
  ///
  /// The whole file passes through memory (the plugin's save API takes
  /// bytes; ADR-034), which is fine for the sizes a personal ledger
  /// reaches.
  Future<bool> saveBackup(BackupResult backup) async {
    try {
      return await dialogs.save(
        fileName: p.basename(backup.file.path),
        bytes: await backup.file.readAsBytes(),
        mimeType: 'application/octet-stream',
        dialogTitle: 'Save your backup',
      );
    } finally {
      _remove(_outbox);
    }
  }

  /// Asks for a backup file and copies it into the app's folder. Null if
  /// the user cancelled. Call [clearPicked] when done with it.
  Future<File?> pickBackup() async => dialogs.pickBackup(
    into: _fresh(_inbox),
    dialogTitle: 'Choose a Centsy backup',
  );

  /// Removes the copy made by [pickBackup].
  void clearPicked() => _remove(_inbox);

  /// Writes the transactions of [profileId] dated [from]–[to] (all when
  /// null) as CSV and asks where to save it. Returns the number of rows,
  /// 0 without opening the dialog when there is nothing to export, or null
  /// if the user cancelled.
  Future<int?> exportTransactions(
    CsvExportService export,
    String profileId, {
    CalendarDate? from,
    CalendarDate? to,
  }) async {
    final (:text, :rows) = await export.transactionsExport(
      profileId,
      from: from,
      to: to,
    );
    if (rows == 0) return 0;
    final now = _nowLocal;
    String two(int n) => n.toString().padLeft(2, '0');
    final saved = await dialogs.save(
      fileName:
          'centsy-transactions-${now.year}${two(now.month)}${two(now.day)}.csv',
      bytes: utf8.encode(text),
      mimeType: 'text/csv',
      dialogTitle: 'Save your transactions',
    );
    return saved ? rows : null;
  }

  static Directory _fresh(Directory dir) {
    _remove(dir);
    return dir..createSync(recursive: true);
  }

  static void _remove(Directory dir) {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}
