import 'package:centsy_engine/centsy_engine.dart';
import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../../core/database/centsy_database.dart';
import 'attachment_type.dart';

/// Why an attachment could not be added, read, renamed or removed.
enum AttachmentViolation {
  /// The file is empty.
  empty,

  /// The file is larger than [AttachmentRepository.maxBytes].
  tooLarge,

  /// Not a photo (JPEG, PNG, WebP, GIF, HEIC) or a PDF.
  unsupportedType,

  /// The transaction already keeps
  /// [AttachmentRepository.maxPerTransaction] files.
  tooMany,

  /// The name is blank once cleaned.
  invalidName,

  /// No live transaction (when adding) or attachment with that id in the
  /// profile.
  notFound,

  /// The stored bytes no longer match their size or SHA-256.
  damaged,
}

final class AttachmentException implements Exception {
  const AttachmentException(this.violation);
  final AttachmentViolation violation;

  @override
  String toString() => 'AttachmentException(${violation.name})';
}

/// What is known about an attachment without reading its bytes.
@immutable
final class Attachment {
  const Attachment({
    required this.id,
    required this.transactionId,
    required this.fileName,
    required this.type,
    required this.sizeBytes,
    required this.sha256,
    required this.addedAt,
  });

  final String id;
  final String transactionId;
  final String fileName;
  final AttachmentType type;
  final int sizeBytes;

  /// Lowercase hex.
  final String sha256;

  /// UTC epoch milliseconds.
  final int addedAt;
}

/// Files kept with transactions (schema v9, M4.6, ADR-042). The bytes are
/// stored in the encrypted database ([AttachmentContentTable]), so they
/// are protected, backed up and restored like every other record and never
/// lie around as loose files.
///
/// Attachments follow their transaction: deleting it keeps them so undo
/// brings them back, and [purgeDeleted] removes them for good later.
class AttachmentRepository {
  AttachmentRepository(this._db, {required this._clock, required this._ids});

  final CentsyDatabase _db;
  final Clock _clock;
  final IdGenerator _ids;

  /// 10 MiB: a phone photo or a statement, with room to spare. Bigger
  /// files would make backups slow to write and restore (ADR-034).
  static const maxBytes = 10 * 1024 * 1024;

  /// Files per transaction.
  static const maxPerTransaction = 10;

  /// Longest name kept, in UTF-16 units (the schema allows 255).
  static const maxNameLength = 120;

  /// Why [bytes] cannot be kept ([AttachmentViolation.empty],
  /// [AttachmentViolation.tooLarge] or [AttachmentViolation.unsupportedType]),
  /// or null when they can. The same rules [add] applies, for checking a
  /// file before its transaction is saved.
  static AttachmentViolation? checkFile(Uint8List bytes) {
    if (bytes.isEmpty) return AttachmentViolation.empty;
    if (bytes.length > maxBytes) return AttachmentViolation.tooLarge;
    if (AttachmentType.sniff(bytes) == null) {
      return AttachmentViolation.unsupportedType;
    }
    return null;
  }

  SimpleSelectStatement<$AttachmentTableTable, AttachmentRow> _live(
    String profileId,
  ) =>
      _db.select(_db.attachmentTable)
        ..where((a) => a.profileId.equals(profileId) & a.deletedAt.isNull());

  /// The live attachments of [transactionId], oldest first; re-emitted on
  /// every change. Never reads the bytes.
  Stream<List<Attachment>> watchFor(String profileId, String transactionId) =>
      (_live(profileId)
            ..where((a) => a.transactionId.equals(transactionId))
            ..orderBy([
              (a) => OrderingTerm.asc(a.createdAt),
              (a) => OrderingTerm.asc(a.id),
            ]))
          .watch()
          .map((rows) => rows.map(_toModel).toList());

  /// How many live attachments each of the profile's transactions keeps
  /// (transactions without any are left out); re-emitted on every change.
  /// For marking rows in lists.
  Stream<Map<String, int>> watchCounts(String profileId) {
    final n = _db.attachmentTable.id.count();
    final q = _db.selectOnly(_db.attachmentTable)
      ..addColumns([_db.attachmentTable.transactionId, n])
      ..where(
        _db.attachmentTable.profileId.equals(profileId) &
            _db.attachmentTable.deletedAt.isNull(),
      )
      ..groupBy([_db.attachmentTable.transactionId]);
    return q.watch().map(
      (rows) => {
        for (final r in rows)
          r.read(_db.attachmentTable.transactionId)!: r.read(n)!,
      },
    );
  }

  /// Keeps [bytes] with live transaction [transactionId] under [fileName]
  /// (any folders in it are dropped). The kind is read from the bytes.
  /// Returns the attachment's id.
  ///
  /// Throws [AttachmentException]: [AttachmentViolation.empty],
  /// [AttachmentViolation.tooLarge], [AttachmentViolation.unsupportedType],
  /// [AttachmentViolation.invalidName], [AttachmentViolation.notFound] (no
  /// live transaction) or [AttachmentViolation.tooMany].
  Future<String> add(
    String profileId,
    String transactionId, {
    required String fileName,
    required Uint8List bytes,
  }) async {
    final problem = checkFile(bytes);
    if (problem != null) throw AttachmentException(problem);
    final type = AttachmentType.sniff(bytes)!;
    final name = cleanAttachmentName(fileName);
    if (name == null) {
      throw const AttachmentException(AttachmentViolation.invalidName);
    }
    final hash = sha256.convert(bytes).toString();
    return _db.transaction(() async {
      final txn =
          await (_db.select(_db.transactionTable)..where(
                (t) =>
                    t.id.equals(transactionId) &
                    t.profileId.equals(profileId) &
                    t.deletedAt.isNull(),
              ))
              .getSingleOrNull();
      if (txn == null) {
        throw const AttachmentException(AttachmentViolation.notFound);
      }
      final existing = await (_live(
        profileId,
      )..where((a) => a.transactionId.equals(transactionId))).get();
      if (existing.length >= maxPerTransaction) {
        throw const AttachmentException(AttachmentViolation.tooMany);
      }
      final id = _ids.newId();
      final now = _clock.nowMillis();
      await _db
          .into(_db.attachmentTable)
          .insert(
            AttachmentTableCompanion.insert(
              id: id,
              createdAt: now,
              updatedAt: now,
              profileId: profileId,
              transactionId: transactionId,
              fileName: name,
              mimeType: type.mimeType,
              sizeBytes: bytes.length,
              sha256: hash,
            ),
          );
      await _db
          .into(_db.attachmentContentTable)
          .insert(
            AttachmentContentTableCompanion.insert(
              attachmentId: id,
              bytes: bytes,
            ),
          );
      return id;
    });
  }

  /// The bytes of live attachment [id], checked against their size and
  /// SHA-256.
  ///
  /// Throws [AttachmentException]: [AttachmentViolation.notFound] or
  /// [AttachmentViolation.damaged].
  Future<Uint8List> read(String profileId, String id) async {
    final row = await _find(profileId, id);
    final content = await (_db.select(
      _db.attachmentContentTable,
    )..where((c) => c.attachmentId.equals(id))).getSingleOrNull();
    if (content == null) {
      throw const AttachmentException(AttachmentViolation.damaged);
    }
    final bytes = content.bytes;
    if (bytes.length != row.sizeBytes ||
        sha256.convert(bytes).toString() != row.sha256) {
      throw const AttachmentException(AttachmentViolation.damaged);
    }
    return bytes;
  }

  /// Renames live attachment [id] (cleaned as in [add]).
  ///
  /// Throws [AttachmentException]: [AttachmentViolation.invalidName] or
  /// [AttachmentViolation.notFound].
  Future<void> rename(String profileId, String id, String fileName) async {
    final name = cleanAttachmentName(fileName);
    if (name == null) {
      throw const AttachmentException(AttachmentViolation.invalidName);
    }
    await _db.transaction(() async {
      final row = await _find(profileId, id);
      if (row.fileName == name) return;
      await _write(row, AttachmentTableCompanion(fileName: Value(name)));
    });
  }

  /// Removes live attachment [id]: the bytes are deleted at once, and the
  /// description is kept, marked deleted, for sync.
  ///
  /// Throws [AttachmentException] ([AttachmentViolation.notFound]).
  Future<void> remove(String profileId, String id) => _db.transaction(() async {
    final row = await _find(profileId, id);
    await _discard([row]);
  });

  /// Removes for good the attachments of transactions deleted more than
  /// [olderThan] ago (long after undo was offered). Returns how many.
  /// Transactions cannot be restored that late, so nothing reachable is
  /// lost; it frees the space and stops keeping files the user threw away.
  Future<int> purgeDeleted({Duration olderThan = purgeAfter}) =>
      _db.transaction(() async {
        final cutoff = _clock.nowMillis() - olderThan.inMilliseconds;
        final rows = await _db
            .customSelect(
              'SELECT a.id FROM attachments a JOIN transactions t '
              'ON t.id = a.transaction_id WHERE a.deleted_at IS NULL '
              'AND t.deleted_at IS NOT NULL AND t.deleted_at < ?',
              variables: [Variable.withInt(cutoff)],
              readsFrom: {_db.attachmentTable, _db.transactionTable},
            )
            .get();
        final ids = [for (final r in rows) r.read<String>('id')];
        if (ids.isEmpty) return 0;
        final found = await (_db.select(
          _db.attachmentTable,
        )..where((a) => a.id.isIn(ids))).get();
        await _discard(found);
        return found.length;
      });

  /// How long a deleted transaction's attachments are kept.
  static const purgeAfter = Duration(days: 30);

  Future<void> _discard(List<AttachmentRow> rows) async {
    final ids = [for (final r in rows) r.id];
    await (_db.delete(
      _db.attachmentContentTable,
    )..where((c) => c.attachmentId.isIn(ids))).go();
    final now = _clock.nowMillis();
    for (final row in rows) {
      await _write(row, AttachmentTableCompanion(deletedAt: Value(now)));
    }
  }

  Future<AttachmentRow> _find(String profileId, String id) async {
    final row = await (_live(
      profileId,
    )..where((a) => a.id.equals(id))).getSingleOrNull();
    if (row == null) {
      throw const AttachmentException(AttachmentViolation.notFound);
    }
    return row;
  }

  Future<void> _write(
    AttachmentRow row,
    AttachmentTableCompanion changes,
  ) async {
    final now = _clock.nowMillis();
    await (_db.update(
      _db.attachmentTable,
    )..where((a) => a.id.equals(row.id))).write(
      changes.copyWith(
        updatedAt: Value(now < row.updatedAt ? row.updatedAt : now),
        version: Value(row.version + 1),
      ),
    );
  }

  Attachment _toModel(AttachmentRow row) => Attachment(
    id: row.id,
    transactionId: row.transactionId,
    fileName: row.fileName,
    // The schema only allows these types.
    type: AttachmentType.fromMimeType(row.mimeType)!,
    sizeBytes: row.sizeBytes,
    sha256: row.sha256,
    addedAt: row.createdAt,
  );
}

/// [raw] as an attachment name: the last part of a path, control
/// characters dropped, spaces trimmed, at most
/// [AttachmentRepository.maxNameLength] units with the extension kept.
/// Null when nothing is left.
String? cleanAttachmentName(String raw) {
  final base = raw.split(RegExp(r'[/\\]')).last;
  final name = base.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '').trim();
  if (name.isEmpty) return null;
  const max = AttachmentRepository.maxNameLength;
  if (name.length <= max) return name;
  final dot = name.lastIndexOf('.');
  final ext = dot > 0 && name.length - dot <= 10 ? name.substring(dot) : '';
  var stem = name.substring(0, max - ext.length);
  // Don't leave half a surrogate pair (an emoji) at the cut.
  final last = stem.codeUnitAt(stem.length - 1);
  if (last >= 0xD800 && last <= 0xDBFF) {
    stem = stem.substring(0, stem.length - 1);
  }
  return stem.trimRight() + ext;
}
