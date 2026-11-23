import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/features/attachments/data/attachment_repository.dart';
import 'package:centsy_finance_tracker/features/attachments/data/attachment_type.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_integrity_service.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/ledger_harness.dart';

Matcher refused(AttachmentViolation v) => throwsA(
  isA<AttachmentException>().having((e) => e.violation, 'violation', v),
);

Uint8List bytes(List<int> head, [int size = 64]) =>
    Uint8List.fromList([...head, ...List.filled(size - head.length, 7)]);

final jpeg = bytes([0xFF, 0xD8, 0xFF, 0xE0]);
final png = bytes([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
final pdf = bytes(ascii.encode('%PDF-1.7\n'));

/// Files kept with transactions (M4.6a, ADR-042): stored in the encrypted
/// database, typed from their bytes, checked on every read, removed with
/// their bytes, and purged with long-deleted transactions.
void main() {
  late LedgerHarness h;
  late AttachmentRepository files;
  late String p;
  late String txn;

  Future<String> expense([int pesos = 100]) => h.service.record(
    p,
    ExpenseDraft(
      accountId: h.acct['cash']!,
      lines: [CategoryLine(h.cat['food']!, Money(pesos * 100, Currencies.php))],
      occurredOn: CalendarDate(2026, 11, 20),
    ),
  );

  setUp(() async {
    h = await LedgerHarness.create();
    files = h.attachments;
    p = h.profile;
    txn = await expense();
  });
  tearDown(() => h.close());

  group('the kind comes from the bytes, never the name', () {
    test('photos and PDFs are recognised', () {
      final webp = bytes([
        ...ascii.encode('RIFF'),
        0,
        0,
        0,
        0,
        ...ascii.encode('WEBP'),
      ]);
      final gif = bytes(ascii.encode('GIF89a'));
      final heic = bytes([0, 0, 0, 24, ...ascii.encode('ftypheic')]);
      expect(AttachmentType.sniff(jpeg), AttachmentType.jpeg);
      expect(AttachmentType.sniff(png), AttachmentType.png);
      expect(AttachmentType.sniff(webp), AttachmentType.webp);
      expect(AttachmentType.sniff(gif), AttachmentType.gif);
      expect(
        AttachmentType.sniff(bytes(ascii.encode('GIF87a'))),
        AttachmentType.gif,
      );
      expect(AttachmentType.sniff(heic), AttachmentType.heic);
      expect(AttachmentType.sniff(pdf), AttachmentType.pdf);
      expect(AttachmentType.pdf.isImage, isFalse);
      expect(AttachmentType.jpeg.isImage, isTrue);
      for (final t in AttachmentType.values) {
        expect(AttachmentType.fromMimeType(t.mimeType), t);
      }
      expect(AttachmentType.fromMimeType('text/html'), isNull);
    });

    test('anything else is not', () {
      for (final other in [
        Uint8List(0),
        Uint8List.fromList([0xFF, 0xD8]), // too short
        bytes(ascii.encode('<html><script>')),
        bytes(ascii.encode('<svg xmlns=')),
        bytes(ascii.encode('PK\x03\x04')), // ZIP
        bytes(ascii.encode('MZ')), // Windows program
        bytes([...ascii.encode('RIFF'), 0, 0, 0, 0, ...ascii.encode('WAVE')]),
        bytes([0, 0, 0, 24, ...ascii.encode('ftypavif')]),
        bytes([0, 0, 0, 24, ...ascii.encode('ftypmif1')]),
      ]) {
        expect(AttachmentType.sniff(other), isNull, reason: '$other');
      }
    });
  });

  group('names', () {
    test('the last part of a path, without control characters', () {
      expect(cleanAttachmentName('receipt.jpg'), 'receipt.jpg');
      expect(
        cleanAttachmentName(r'C:\Users\me\Pictures\receipt.jpg'),
        'receipt.jpg',
      );
      expect(
        cleanAttachmentName('/storage/emulated/0/DCIM/IMG_1.heic'),
        'IMG_1.heic',
      );
      expect(cleanAttachmentName('  lunch\n\t.png  '), 'lunch.png');
      expect(cleanAttachmentName('../../etc/passwd'), 'passwd');
      for (final blank in ['', '   ', 'folder/', '\x00\x01']) {
        expect(cleanAttachmentName(blank), isNull, reason: blank);
      }
    });

    test('long names are cut, keeping the extension and whole emoji', () {
      final long = '${'a' * 200}.jpeg';
      final cut = cleanAttachmentName(long)!;
      expect(cut.length, AttachmentRepository.maxNameLength);
      expect(cut, endsWith('a.jpeg'));
      // An emoji (two UTF-16 units) straddling the cut is dropped whole.
      final emoji = '${'a' * 115}😀😀.pdf';
      final e = cleanAttachmentName(emoji)!;
      expect(e, '${'a' * 115}.pdf');
      expect(utf8.decode(utf8.encode(e)), e);
      // No extension worth keeping: a plain cut.
      expect(
        cleanAttachmentName('b' * 300)!.length,
        AttachmentRepository.maxNameLength,
      );
    });
  });

  group('adding', () {
    test('kept with its description; the bytes read back exactly', () async {
      final id = await files.add(
        p,
        txn,
        fileName: 'C:/tmp/receipt.jpg',
        bytes: jpeg,
      );
      final list = await files.watchFor(p, txn).first;
      expect(list, hasLength(1));
      final a = list.single;
      expect(a.id, id);
      expect(a.transactionId, txn);
      expect(a.fileName, 'receipt.jpg');
      expect(a.type, AttachmentType.jpeg);
      expect(a.sizeBytes, jpeg.length);
      expect(a.sha256, sha256.convert(jpeg).toString());
      expect(a.addedAt, h.clock.nowMillis());
      expect(await files.read(p, id), jpeg);
    });

    test('a misnamed file keeps its name but is typed by its bytes', () async {
      final id = await files.add(p, txn, fileName: 'statement.jpg', bytes: pdf);
      final a = (await files.watchFor(p, txn).first).single;
      expect(a.id, id);
      expect(a.type, AttachmentType.pdf);
      expect(a.fileName, 'statement.jpg');
    });

    test('refused: empty, too large, unknown kind, blank name', () async {
      await expectLater(
        files.add(p, txn, fileName: 'a.jpg', bytes: Uint8List(0)),
        refused(AttachmentViolation.empty),
      );
      await expectLater(
        files.add(
          p,
          txn,
          fileName: 'a.jpg',
          bytes: bytes([0xFF, 0xD8, 0xFF], AttachmentRepository.maxBytes + 1),
        ),
        refused(AttachmentViolation.tooLarge),
      );
      await expectLater(
        files.add(
          p,
          txn,
          fileName: 'a.html',
          bytes: bytes(ascii.encode('<html>')),
        ),
        refused(AttachmentViolation.unsupportedType),
      );
      await expectLater(
        files.add(p, txn, fileName: ' / ', bytes: jpeg),
        refused(AttachmentViolation.invalidName),
      );
      expect(await files.watchFor(p, txn).first, isEmpty);
    });

    test('the largest allowed file fits', () async {
      final big = bytes([0xFF, 0xD8, 0xFF], AttachmentRepository.maxBytes);
      final id = await files.add(p, txn, fileName: 'big.jpg', bytes: big);
      expect((await files.read(p, id)).length, AttachmentRepository.maxBytes);
    });

    test('only on a live transaction of the profile', () async {
      await expectLater(
        files.add(p, h.ids.newId(), fileName: 'a.jpg', bytes: jpeg),
        refused(AttachmentViolation.notFound),
      );
      final other = await h.profiles.createProfile();
      await expectLater(
        files.add(other, txn, fileName: 'a.jpg', bytes: jpeg),
        refused(AttachmentViolation.notFound),
      );
      await h.service.delete(p, txn);
      await expectLater(
        files.add(p, txn, fileName: 'a.jpg', bytes: jpeg),
        refused(AttachmentViolation.notFound),
      );
    });

    test('at most ${AttachmentRepository.maxPerTransaction} per transaction; '
        'removing one makes room', () async {
      final ids = <String>[];
      for (var i = 0; i < AttachmentRepository.maxPerTransaction; i++) {
        ids.add(await files.add(p, txn, fileName: '$i.png', bytes: png));
      }
      await expectLater(
        files.add(p, txn, fileName: 'x.png', bytes: png),
        refused(AttachmentViolation.tooMany),
      );
      await files.remove(p, ids.first);
      await files.add(p, txn, fileName: 'x.png', bytes: png);
      // Another transaction has its own room.
      await files.add(p, await expense(5), fileName: 'y.png', bytes: png);
    });
  });

  group('listing', () {
    test('oldest first, per transaction; counts per transaction', () async {
      final second = await expense(50);
      final a = await files.add(p, txn, fileName: 'a.jpg', bytes: jpeg);
      h.clock.advance(const Duration(seconds: 1));
      final b = await files.add(p, txn, fileName: 'b.pdf', bytes: pdf);
      await files.add(p, second, fileName: 'c.png', bytes: png);
      expect(
        [for (final x in await files.watchFor(p, txn).first) x.id],
        [a, b],
      );
      expect(await files.watchCounts(p).first, {txn: 2, second: 1});
      await files.remove(p, b);
      expect(await files.watchCounts(p).first, {txn: 1, second: 1});
      final other = await h.profiles.createProfile();
      expect(await files.watchCounts(other).first, isEmpty);
      expect(await files.watchFor(other, txn).first, isEmpty);
    });

    test('streams follow changes', () async {
      final seen = <int>[];
      final sub = files.watchFor(p, txn).listen((l) => seen.add(l.length));
      await pumpEventQueue();
      final id = await files.add(p, txn, fileName: 'a.jpg', bytes: jpeg);
      await pumpEventQueue();
      await files.remove(p, id);
      await pumpEventQueue();
      await sub.cancel();
      expect(seen, [0, 1, 0]);
    });
  });

  group('renaming and removing', () {
    test('rename cleans the name; the bytes stay', () async {
      final id = await files.add(p, txn, fileName: 'IMG_0001.jpg', bytes: jpeg);
      await files.rename(p, id, '  Lunch at Jollibee.jpg ');
      expect(
        (await files.watchFor(p, txn).first).single.fileName,
        'Lunch at Jollibee.jpg',
      );
      await files.rename(p, id, 'Lunch at Jollibee.jpg'); // no change
      await expectLater(
        files.rename(p, id, '   '),
        refused(AttachmentViolation.invalidName),
      );
      await expectLater(
        files.rename(p, h.ids.newId(), 'x.jpg'),
        refused(AttachmentViolation.notFound),
      );
      expect(await files.read(p, id), jpeg);
      final row = await (h.db.select(
        h.db.attachmentTable,
      )..where((a) => a.id.equals(id))).getSingle();
      expect(row.version, 2, reason: 'one real change');
    });

    test(
      'remove deletes the bytes at once and keeps a marked description',
      () async {
        final id = await files.add(p, txn, fileName: 'a.jpg', bytes: jpeg);
        h.clock.advance(const Duration(minutes: 1));
        await files.remove(p, id);
        expect(await files.watchFor(p, txn).first, isEmpty);
        expect(await h.db.select(h.db.attachmentContentTable).get(), isEmpty);
        final row = await h.db.select(h.db.attachmentTable).getSingle();
        expect(row.deletedAt, h.clock.nowMillis());
        expect(row.version, 2);
        await expectLater(
          files.read(p, id),
          refused(AttachmentViolation.notFound),
        );
        await expectLater(
          files.remove(p, id),
          refused(AttachmentViolation.notFound),
        );
        expect((await LedgerIntegrityService(h.db).check()).isHealthy, isTrue);
      },
    );
  });

  group('deleted transactions', () {
    test('keep their attachments, so undo brings them back', () async {
      final id = await files.add(p, txn, fileName: 'a.jpg', bytes: jpeg);
      await h.service.delete(p, txn);
      expect(await files.purgeDeleted(), 0, reason: 'just deleted');
      await h.service.restore(p, txn);
      expect(await files.read(p, id), jpeg);
    });

    test('are purged ${AttachmentRepository.purgeAfter.inDays} days later, '
        'bytes and all', () async {
      final keep = await expense(7);
      final kept = await files.add(p, keep, fileName: 'k.jpg', bytes: jpeg);
      final gone = await files.add(p, txn, fileName: 'a.jpg', bytes: jpeg);
      final gone2 = await files.add(p, txn, fileName: 'b.pdf', bytes: pdf);
      await h.service.delete(p, txn);
      h.clock.advance(AttachmentRepository.purgeAfter);
      expect(await files.purgeDeleted(), 0, reason: 'exactly 30 days: not yet');
      h.clock.advance(const Duration(milliseconds: 1));
      expect(await files.purgeDeleted(), 2);
      expect(await files.purgeDeleted(), 0, reason: 'nothing left to purge');
      final contents = await h.db.select(h.db.attachmentContentTable).get();
      expect([for (final c in contents) c.attachmentId], [kept]);
      for (final id in [gone, gone2]) {
        await expectLater(
          files.read(p, id),
          refused(AttachmentViolation.notFound),
        );
      }
      expect(await files.read(p, kept), jpeg);
      expect((await LedgerIntegrityService(h.db).check()).isHealthy, isTrue);
    });
  });

  group('damage is caught', () {
    test('bytes that no longer match their SHA-256 or size', () async {
      final id = await files.add(p, txn, fileName: 'a.jpg', bytes: jpeg);
      // Simulate damage: replace the bytes behind the triggers' back.
      await h.db.customStatement('DROP TRIGGER attachment_contents_no_update');
      final flipped = Uint8List.fromList(jpeg)..[10] ^= 1;
      await h.db.customStatement(
        'UPDATE attachment_contents SET bytes = ? WHERE attachment_id = ?',
        [flipped, id],
      );
      await expectLater(
        files.read(p, id),
        refused(AttachmentViolation.damaged),
      );
      await h.db.customStatement(
        'UPDATE attachment_contents SET bytes = ? WHERE attachment_id = ?',
        [Uint8List.fromList(jpeg.sublist(0, 10)), id],
      );
      await expectLater(
        files.read(p, id),
        refused(AttachmentViolation.damaged),
      );
    });

    test('the data check finds missing and leftover bytes', () async {
      final missing = await files.add(p, txn, fileName: 'a.jpg', bytes: jpeg);
      final leftover = await files.add(p, txn, fileName: 'b.jpg', bytes: jpeg);
      await h.db.customStatement(
        'DELETE FROM attachment_contents WHERE attachment_id = ?',
        [missing],
      );
      await h.db.customStatement(
        'UPDATE attachments SET deleted_at = 1 WHERE id = ?',
        [leftover],
      );
      await expectLater(
        files.read(p, missing),
        refused(AttachmentViolation.damaged),
      );
      final report = await LedgerIntegrityService(
        h.db,
      ).check(depth: IntegrityCheckDepth.ledgerOnly);
      expect(
        [for (final i in report.issues) '${i.kind.name} ${i.table} ${i.rowId}'],
        unorderedEquals([
          'attachmentWithoutContent attachments $missing',
          'orphanAttachmentContent attachment_contents $leftover',
        ]),
      );
    });
  });

  test('random files: whatever is added reads back byte for byte', () async {
    final rnd = Random(46);
    final added = <String, Uint8List>{};
    for (var i = 0; i < 25; i++) {
      final heads = [
        [0xFF, 0xD8, 0xFF],
        [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
        ascii.encode('%PDF-'),
      ];
      final head = heads[rnd.nextInt(heads.length)];
      final size = head.length + 1 + rnd.nextInt(5000);
      final data = Uint8List.fromList([
        ...head,
        for (var j = head.length; j < size; j++) rnd.nextInt(256),
      ]);
      final on = i % 10 == 0 ? txn = await expense(i + 1) : txn;
      added[await files.add(p, on, fileName: 'f$i', bytes: data)] = data;
    }
    for (final MapEntry(:key, :value) in added.entries) {
      expect(await files.read(p, key), value);
    }
  });
}
