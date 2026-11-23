import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../../backup/data/data_file_dialogs.dart' show OwnDialogGuard;
import 'attachment_repository.dart';
import 'attachment_type.dart';

/// A file the user picked to attach: its name and contents, not yet
/// checked (the repository checks the kind and size again).
typedef PickedAttachment = ({String name, Uint8List bytes});

/// The system's file dialog, for attaching photos and PDFs (M4.6b). Screens
/// use this interface so tests can stand in for the platform.
abstract interface class AttachmentFilePicker {
  /// Asks for a photo or a PDF and reads it. Null if the user cancelled.
  ///
  /// Throws [AttachmentException] ([AttachmentViolation.tooLarge]) for a
  /// file over [AttachmentRepository.maxBytes], without reading all of it.
  Future<PickedAttachment?> pick({required String dialogTitle});
}

/// [AttachmentFilePicker] through `file_picker`: the system picker on
/// Android (no storage permission; photos from the gallery or any
/// provider), the common open dialog on Windows. Nothing is copied to
/// disk: the bytes are read into memory and go straight to the encrypted
/// database.
class FilePickerAttachmentPicker implements AttachmentFilePicker {
  const FilePickerAttachmentPicker();

  /// Extensions offered in the dialog. The kind is still read from the
  /// bytes, so a misnamed file is refused when it is attached.
  static final extensions = [
    for (final t in AttachmentType.values) t.extension,
    'jpeg',
    'heif',
  ];

  @override
  Future<PickedAttachment?> pick({required String dialogTitle}) async {
    final picked = await FilePicker.pickFile(
      dialogTitle: dialogTitle,
      type: FileType.custom,
      allowedExtensions: extensions,
    );
    if (picked == null) return null;
    const max = AttachmentRepository.maxBytes;
    final size = picked.lengthSync();
    if (size != null && size > max) {
      throw const AttachmentException(AttachmentViolation.tooLarge);
    }
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in picked.readAsByteStream()) {
      bytes.add(chunk);
      // A size the picker did not report is enforced while reading.
      if (bytes.length > max) {
        throw const AttachmentException(AttachmentViolation.tooLarge);
      }
    }
    return (name: picked.name, bytes: bytes.takeBytes());
  }
}

/// [AttachmentFilePicker] whose dialog does not count as leaving the app
/// (so coming back from it does not lock the app, ADR-036).
class GuardedAttachmentFilePicker implements AttachmentFilePicker {
  const GuardedAttachmentFilePicker(this._inner, this._guard);

  final AttachmentFilePicker _inner;
  final OwnDialogGuard _guard;

  @override
  Future<PickedAttachment?> pick({required String dialogTitle}) =>
      _guard(() => _inner.pick(dialogTitle: dialogTitle));
}
