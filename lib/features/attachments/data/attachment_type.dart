import 'dart:typed_data';

/// The kinds of file a transaction can keep (M4.6, ADR-042): photos and
/// PDFs, the forms receipts and statements come in. The kind is read from
/// the file's first bytes, never from its name, so a renamed file cannot
/// pass for something it is not.
enum AttachmentType {
  jpeg('image/jpeg', 'jpg'),
  png('image/png', 'png'),
  webp('image/webp', 'webp'),
  gif('image/gif', 'gif'),
  heic('image/heic', 'heic'),
  pdf('application/pdf', 'pdf');

  const AttachmentType(this.mimeType, this.extension);

  /// As stored in `attachments.mime_type` (CHECKed against this list).
  final String mimeType;

  /// The usual file extension, without the dot.
  final String extension;

  /// Photos can be shown in the app; other kinds are opened elsewhere.
  bool get isImage => this != pdf;

  static AttachmentType? fromMimeType(String mimeType) {
    for (final t in values) {
      if (t.mimeType == mimeType) return t;
    }
    return null;
  }

  /// The kind [bytes] are, or null when they are none of these.
  static AttachmentType? sniff(Uint8List bytes) {
    bool at(int offset, List<int> sig) {
      if (bytes.length < offset + sig.length) return false;
      for (var i = 0; i < sig.length; i++) {
        if (bytes[offset + i] != sig[i]) return false;
      }
      return true;
    }

    List<int> ascii(String s) => s.codeUnits;

    if (at(0, const [0xFF, 0xD8, 0xFF])) return jpeg;
    if (at(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return png;
    }
    if (at(0, ascii('RIFF')) && at(8, ascii('WEBP'))) return webp;
    if (at(0, ascii('GIF87a')) || at(0, ascii('GIF89a'))) return gif;
    if (at(0, ascii('%PDF-'))) return pdf;
    // ISO base media file: a size, then "ftyp" and the major brand. Only
    // HEVC brands: the generic "mif1" is also used by AVIF.
    if (at(4, ascii('ftyp'))) {
      for (final brand in const ['heic', 'heix', 'heim', 'heis']) {
        if (at(8, ascii(brand))) return heic;
      }
    }
    return null;
  }
}
