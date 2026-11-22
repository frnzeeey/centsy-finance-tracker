import 'dart:io';
import 'dart:typed_data';

import 'package:centsy_finance_tracker/features/backup/data/data_file_dialogs.dart';
import 'package:path/path.dart' as p;

/// A file "saved" through [FakeFileDialogs].
typedef SavedFile = ({String name, Uint8List bytes, String mimeType});

/// Stands in for the system's open and save dialogs.
class FakeFileDialogs implements DataFileDialogs {
  /// What the user "picks" next; null cancels.
  File? toPick;

  /// Whether the save dialog is "confirmed".
  bool confirmSave = true;

  final saved = <SavedFile>[];
  int pickCalls = 0;

  @override
  Future<bool> save({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    required String dialogTitle,
  }) async {
    if (!confirmSave) return false;
    saved.add((name: fileName, bytes: bytes, mimeType: mimeType));
    return true;
  }

  @override
  Future<File?> pickBackup({
    required Directory into,
    required String dialogTitle,
  }) async {
    pickCalls++;
    final source = toPick;
    if (source == null) return null;
    into.createSync(recursive: true);
    return source.copySync(p.join(into.path, 'picked.centsy'));
  }
}
