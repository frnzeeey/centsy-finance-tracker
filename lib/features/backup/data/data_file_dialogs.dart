import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'backup_exceptions.dart';
import 'backup_format.dart';

/// The system's open and save dialogs, for backups and exports (ADR-034).
/// Screens use this interface so tests can stand in for the platform.
abstract interface class DataFileDialogs {
  /// Asks where to save [bytes] as [fileName] and writes them there.
  /// Returns false if the user cancelled.
  Future<bool> save({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required String dialogTitle,
  });

  /// Asks for a backup file and copies it into [into] (the app's own
  /// folder: on Android the picked file is a content URI, not a path).
  /// Returns null if the user cancelled. Throws
  /// [BackupTooLargeException] for a file over the format's limit.
  Future<File?> pickBackup({
    required Directory into,
    required String dialogTitle,
  });
}

/// [DataFileDialogs] through `file_picker`: the Storage Access Framework on
/// Android (no storage permission), the common file dialogs on Windows.
class FilePickerDataFileDialogs implements DataFileDialogs {
  const FilePickerDataFileDialogs();

  @override
  Future<bool> save({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required String dialogTitle,
  }) async {
    final uri = await FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
      dialogTitle: dialogTitle,
    );
    return uri != null;
  }

  @override
  Future<File?> pickBackup({
    required Directory into,
    required String dialogTitle,
  }) async {
    // Android's picker filters by MIME type and has none for `.centsy`, so
    // it shows every file; the backup is checked anyway.
    final android = !kIsWeb && Platform.isAndroid;
    final picked = await FilePicker.pickFile(
      dialogTitle: dialogTitle,
      type: android ? FileType.any : FileType.custom,
      allowedExtensions: android ? null : const [BackupFormat.extension],
    );
    if (picked == null) return null;
    final size = picked.lengthSync() ?? await picked.length();
    if (size != null && size > BackupFormat.maxBackupBytes) {
      throw const BackupTooLargeException();
    }
    into.createSync(recursive: true);
    final copy = File(p.join(into.path, 'picked.${BackupFormat.extension}'));
    final sink = copy.openWrite();
    var written = 0;
    try {
      await for (final chunk in picked.readAsByteStream()) {
        written += chunk.length;
        // A size the picker did not report is enforced while copying.
        if (written > BackupFormat.maxBackupBytes) {
          throw const BackupTooLargeException();
        }
        sink.add(chunk);
      }
      await sink.close();
    } catch (_) {
      await sink.close();
      if (copy.existsSync()) copy.deleteSync();
      rethrow;
    }
    return copy;
  }
}

/// Runs a system dialog that sends the app to the background, so that
/// coming back from it does not lock the app (AppLockNotifier.whileOwnDialog).
typedef OwnDialogGuard = Future<T> Function<T>(Future<T> Function() dialog);

/// [DataFileDialogs] whose dialogs do not count as leaving the app.
class GuardedDataFileDialogs implements DataFileDialogs {
  const GuardedDataFileDialogs(this._inner, this._guard);

  final DataFileDialogs _inner;
  final OwnDialogGuard _guard;

  @override
  Future<bool> save({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required String dialogTitle,
  }) => _guard(
    () => _inner.save(
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
      dialogTitle: dialogTitle,
    ),
  );

  @override
  Future<File?> pickBackup({
    required Directory into,
    required String dialogTitle,
  }) => _guard(() => _inner.pickBackup(into: into, dialogTitle: dialogTitle));
}
