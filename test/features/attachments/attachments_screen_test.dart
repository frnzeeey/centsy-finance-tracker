import 'dart:convert';
import 'dart:typed_data';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/centsy_app.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/design_system/design_system.dart';
import 'package:centsy_finance_tracker/features/attachments/data/attachment_file_picker.dart';
import 'package:centsy_finance_tracker/features/attachments/data/attachment_repository.dart';
import 'package:centsy_finance_tracker/features/attachments/data/attachment_type.dart';
import 'package:centsy_finance_tracker/features/attachments/presentation/attachments_section.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';
import 'package:drift/drift.dart' show BooleanExpressionOperators, Variable;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/app_harness.dart';
import '../../support/fake_file_dialogs.dart';

/// Stands in for the system's file dialog.
class FakeAttachmentPicker implements AttachmentFilePicker {
  /// What the user "picks" next; null cancels.
  PickedAttachment? next;

  /// Thrown instead of picking, when set.
  Exception? error;

  @override
  Future<PickedAttachment?> pick({required String dialogTitle}) async {
    if (error case final e?) throw e;
    return next;
  }
}

/// A small PDF: 2,009 bytes ("2 KB").
final pdf = Uint8List.fromList(utf8.encode('%PDF-1.4\n${'x' * 2000}'));

const phone = Size(390, 1600);

late FakeAttachmentPicker picker;
late FakeFileDialogs dialogs;

Future<SeededApp> pumpAt(
  WidgetTester tester,
  String location, {
  Future<void> Function(SeededApp app)? before,
}) async {
  tester.view
    ..physicalSize = phone
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final app = await SeededApp.create();
  addTearDown(app.db.close);
  await before?.call(app);
  picker = FakeAttachmentPicker();
  dialogs = FakeFileDialogs();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...appOverrides(app.db, location: app.location(location)),
        attachmentFilePickerProvider.overrideWithValue(picker),
        dataFileDialogsProvider.overrideWithValue(dialogs),
      ],
      child: const CentsyApp(),
    ),
  );
  await tester.pumpAndSettle();
  return app;
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.tap(f);
  await tester.pumpAndSettle();
}

/// Lets the last toast go, so taps below reach their targets.
Future<void> clearToast(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 10));
  await tester.pumpAndSettle();
}

Finder row(String title) => find.widgetWithText(TransactionTile, title);

AttachmentRepository repoOf(SeededApp app) => AttachmentRepository(
  app.db,
  clock: sampleClock,
  ids: UuidV7Generator(clock: sampleClock),
);

/// The live attachments of [txId] (a plain query: a stream's `first`
/// never completes under the widget test's fake clock).
Future<List<AttachmentRow>> filesOf(SeededApp app, String txId) =>
    (app.db.select(
      app.db.attachmentTable,
    )..where((a) => a.transactionId.equals(txId) & a.deletedAt.isNull())).get();

Future<String> keep(SeededApp app, String sampleId, String name) => repoOf(
  app,
).add(app.profileId, app.transactionIds[sampleId]!, fileName: name, bytes: pdf);

Finder attachButton() =>
    find.widgetWithText(TextButton, 'Attach a photo or PDF');

void main() {
  group('labels', () {
    test('file sizes read as people expect', () {
      expect(fileSizeLabel(1), '1 byte');
      expect(fileSizeLabel(820), '820 bytes');
      expect(fileSizeLabel(1024), '1 KB');
      expect(fileSizeLabel(348 * 1024), '348 KB');
      expect(fileSizeLabel(1024 * 1024), '1.0 MB');
      expect(fileSizeLabel(2516582), '2.4 MB'); // 2.4000 MB
      expect(fileSizeLabel(AttachmentRepository.maxBytes), '10.0 MB');
    });

    test('a saved copy keeps a fitting extension, else gets one', () {
      Attachment a(String name, AttachmentType type) => Attachment(
        id: 'a',
        transactionId: 't',
        fileName: name,
        type: type,
        sizeBytes: 1,
        sha256: '',
        addedAt: 0,
      );
      expect(copyNameFor(a('Receipt.PDF', AttachmentType.pdf)), 'Receipt.PDF');
      expect(copyNameFor(a('shot.jpeg', AttachmentType.jpeg)), 'shot.jpeg');
      expect(copyNameFor(a('Receipt', AttachmentType.pdf)), 'Receipt.pdf');
      // Renamed to look like another kind: the real kind is added.
      expect(copyNameFor(a('photo.pdf', AttachmentType.png)), 'photo.pdf.png');
    });

    test('every violation has words', () {
      for (final v in AttachmentViolation.values) {
        expect(attachmentProblem(v), isNotEmpty);
      }
    });

    test('checkFile applies the add rules', () {
      expect(
        AttachmentRepository.checkFile(Uint8List(0)),
        AttachmentViolation.empty,
      );
      expect(
        AttachmentRepository.checkFile(Uint8List.fromList([1, 2, 3])),
        AttachmentViolation.unsupportedType,
      );
      expect(
        AttachmentRepository.checkFile(
          Uint8List(AttachmentRepository.maxBytes + 1),
        ),
        AttachmentViolation.tooLarge,
      );
      expect(AttachmentRepository.checkFile(pdf), isNull);
    });
  });

  group('details', () {
    testWidgets('attach a PDF: listed with its size, the row gets a mark', (
      tester,
    ) async {
      final app = await pumpAt(tester, '/transactions');
      expect(
        find.descendant(
          of: row('Jollibee'),
          matching: find.byIcon(Symbols.attach_file_rounded),
        ),
        findsNothing,
      );
      await tap(tester, row('Jollibee'));
      expect(find.text('Files'), findsOneWidget);
      picker.next = (name: 'receipt.pdf', bytes: pdf);
      await tap(tester, attachButton());
      expect(find.text('File attached'), findsOneWidget);
      expect(find.text('receipt.pdf'), findsOneWidget);
      expect(find.text('PDF · 2 KB'), findsOneWidget);
      expect(find.text('Files (1)'), findsOneWidget);

      final files = await filesOf(app, app.transactionIds['t01']!);
      expect(files.single.fileName, 'receipt.pdf');
      expect(files.single.mimeType, AttachmentType.pdf.mimeType);

      // Close the sheet: the list row now carries a paperclip.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: row('Jollibee'),
          matching: find.byIcon(Symbols.attach_file_rounded),
        ),
        findsOneWidget,
      );
    });

    testWidgets('cancelling the dialog attaches nothing', (tester) async {
      final app = await pumpAt(tester, '/transactions');
      await tap(tester, row('Jollibee'));
      await tap(tester, attachButton());
      expect(find.text('File attached'), findsNothing);
      expect(await filesOf(app, app.transactionIds['t01']!), isEmpty);
    });

    testWidgets('a file that is not a photo or PDF is refused with a reason', (
      tester,
    ) async {
      final app = await pumpAt(tester, '/transactions');
      await tap(tester, row('Jollibee'));
      picker.next = (
        name: 'notes.pdf',
        bytes: Uint8List.fromList(utf8.encode('just text')),
      );
      await tap(tester, attachButton());
      expect(
        find.text(attachmentProblem(AttachmentViolation.unsupportedType)),
        findsOneWidget,
      );
      expect(
        tester.widget<ToastCard>(find.byType(ToastCard)).tone,
        ToastTone.problem,
      );
      expect(await filesOf(app, app.transactionIds['t01']!), isEmpty);
    });

    testWidgets('a file over 10 MB is refused with a reason', (tester) async {
      await pumpAt(tester, '/transactions');
      await tap(tester, row('Jollibee'));
      picker.error = const AttachmentException(AttachmentViolation.tooLarge);
      await tap(tester, attachButton());
      expect(
        find.text(attachmentProblem(AttachmentViolation.tooLarge)),
        findsOneWidget,
      );
    });

    testWidgets('a file that cannot be read is reported, nothing attached', (
      tester,
    ) async {
      await pumpAt(tester, '/transactions');
      await tap(tester, row('Jollibee'));
      picker.error = Exception('provider went away');
      await tap(tester, attachButton());
      expect(
        find.text("Couldn't open that file. Nothing was attached."),
        findsOneWidget,
      );
    });

    testWidgets('ten files: Attach is turned off', (tester) async {
      await pumpAt(
        tester,
        '/transactions',
        before: (app) async {
          for (var i = 0; i < AttachmentRepository.maxPerTransaction; i++) {
            await keep(app, 't01', 'page $i.pdf');
          }
        },
      );
      await tap(tester, row('Jollibee'));
      final full = find.widgetWithText(TextButton, 'Up to 10 files');
      expect(full, findsOneWidget);
      expect(tester.widget<TextButton>(full).onPressed, isNull);
    });

    testWidgets('rename from the menu', (tester) async {
      final app = await pumpAt(
        tester,
        '/transactions',
        before: (app) => keep(app, 't01', 'scan.pdf'),
      );
      await tap(tester, row('Jollibee'));
      await tap(tester, find.byTooltip('More for scan.pdf'));
      await tap(tester, find.text('Rename'));
      await tester.enterText(
        find.widgetWithText(TextField, 'scan.pdf'),
        '  Jollibee receipt.pdf ',
      );
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.text('Jollibee receipt.pdf'), findsOneWidget);
      final files = await filesOf(app, app.transactionIds['t01']!);
      expect(files.single.fileName, 'Jollibee receipt.pdf');
    });

    testWidgets('a blank name is not saved', (tester) async {
      await pumpAt(
        tester,
        '/transactions',
        before: (app) => keep(app, 't01', 'scan.pdf'),
      );
      await tap(tester, row('Jollibee'));
      await tap(tester, find.byTooltip('More for scan.pdf'));
      await tap(tester, find.text('Rename'));
      await tester.enterText(find.widgetWithText(TextField, 'scan.pdf'), '  ');
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.text('Give the file a name.'), findsOneWidget);
      expect(find.text('Rename file'), findsOneWidget);
    });

    testWidgets('remove asks first; Cancel keeps it, Remove deletes it', (
      tester,
    ) async {
      final app = await pumpAt(
        tester,
        '/transactions',
        before: (app) => keep(app, 't01', 'scan.pdf'),
      );
      await tap(tester, row('Jollibee'));
      await tap(tester, find.byTooltip('More for scan.pdf'));
      await tap(tester, find.text('Remove'));
      expect(find.text('Remove this file?'), findsOneWidget);
      await tap(tester, find.widgetWithText(TextButton, 'Cancel'));
      expect(find.text('scan.pdf'), findsOneWidget);

      await tap(tester, find.byTooltip('More for scan.pdf'));
      await tap(tester, find.text('Remove'));
      await tap(tester, find.widgetWithText(FilledButton, 'Remove'));
      expect(find.text('File removed'), findsOneWidget);
      expect(find.text('scan.pdf'), findsNothing);
      expect(await filesOf(app, app.transactionIds['t01']!), isEmpty);
    });

    testWidgets('save a copy: the exact bytes, under a name with extension', (
      tester,
    ) async {
      await pumpAt(
        tester,
        '/transactions',
        before: (app) => keep(app, 't01', 'Jollibee'),
      );
      await tap(tester, row('Jollibee'));
      await tap(tester, find.byTooltip('More for Jollibee'));
      await tap(tester, find.text('Save a copy'));
      expect(find.text('Copy saved'), findsOneWidget);
      final saved = dialogs.saved.single;
      expect(saved.name, 'Jollibee.pdf');
      expect(saved.mimeType, 'application/pdf');
      expect(saved.bytes, pdf);
    });

    testWidgets('a cancelled save says nothing', (tester) async {
      await pumpAt(
        tester,
        '/transactions',
        before: (app) => keep(app, 't01', 'scan.pdf'),
      );
      dialogs.confirmSave = false;
      await tap(tester, row('Jollibee'));
      await tap(tester, find.byTooltip('More for scan.pdf'));
      await tap(tester, find.text('Save a copy'));
      expect(find.text('Copy saved'), findsNothing);
      expect(dialogs.saved, isEmpty);
    });
  });

  group('viewer', () {
    testWidgets('a PDF: what it is, and Save a copy', (tester) async {
      await pumpAt(
        tester,
        '/transactions',
        before: (app) => keep(app, 't01', 'statement.pdf'),
      );
      await tap(tester, row('Jollibee'));
      await tap(tester, find.text('statement.pdf'));
      expect(find.widgetWithText(AppBar, 'statement.pdf'), findsOneWidget);
      expect(find.text('PDF · 2 KB'), findsOneWidget);
      await tap(tester, find.widgetWithText(FilledButton, 'Save a copy'));
      expect(dialogs.saved.single.bytes, pdf);
    });

    testWidgets('a photo is shown', (tester) async {
      // A 1×1 PNG.
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk'
        'YAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
      );
      await pumpAt(
        tester,
        '/transactions',
        before: (app) => repoOf(app).add(
          app.profileId,
          app.transactionIds['t01']!,
          fileName: 'dot.png',
          bytes: png,
        ),
      );
      await tap(tester, row('Jollibee'));
      expect(
        find.textContaining(RegExp(r'^Photo · \d+ bytes$')),
        findsOneWidget,
      );
      await tap(tester, find.text('dot.png'));
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(find.bySemanticsLabel('dot.png'), findsWidgets);
    });

    testWidgets('renamed in the viewer: the title follows', (tester) async {
      await pumpAt(
        tester,
        '/transactions',
        before: (app) => keep(app, 't01', 'scan.pdf'),
      );
      await tap(tester, row('Jollibee'));
      await tap(tester, find.text('scan.pdf'));
      await tap(tester, find.byTooltip('More for scan.pdf'));
      await tap(tester, find.text('Rename'));
      await tester.enterText(
        find.widgetWithText(TextField, 'scan.pdf'),
        'Lunch.pdf',
      );
      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.widgetWithText(AppBar, 'Lunch.pdf'), findsOneWidget);
    });

    testWidgets('removed in the viewer: it closes', (tester) async {
      final app = await pumpAt(
        tester,
        '/transactions',
        before: (app) => keep(app, 't01', 'scan.pdf'),
      );
      await tap(tester, row('Jollibee'));
      await tap(tester, find.text('scan.pdf'));
      await tap(tester, find.byTooltip('More for scan.pdf'));
      await tap(tester, find.text('Remove'));
      await tap(tester, find.widgetWithText(FilledButton, 'Remove'));
      expect(find.byType(AttachmentViewer), findsNothing);
      expect(await filesOf(app, app.transactionIds['t01']!), isEmpty);
    });

    testWidgets('damaged bytes: says so, nothing else breaks', (tester) async {
      await pumpAt(
        tester,
        '/transactions',
        before: (app) async {
          final id = await keep(app, 't01', 'scan.pdf');
          // Same size, other bytes: the SHA-256 no longer matches. (The
          // bytes can't be updated in place, so they are replaced.)
          final other = Uint8List.fromList(pdf)..[pdf.length - 1] = 0x79;
          await app.db.customStatement(
            'DELETE FROM attachment_contents WHERE attachment_id = ?',
            [id],
          );
          await app.db.customInsert(
            'INSERT INTO attachment_contents (attachment_id, bytes) '
            'VALUES (?, ?)',
            variables: [Variable.withString(id), Variable.withBlob(other)],
          );
        },
      );
      await tap(tester, row('Jollibee'));
      await tap(tester, find.text('scan.pdf'));
      expect(find.text("Couldn't open this file"), findsOneWidget);
      expect(
        find.text(attachmentProblem(AttachmentViolation.damaged)),
        findsOneWidget,
      );
    });
  });

  group('editor', () {
    testWidgets('a new expense: picked files are attached once it is saved', (
      tester,
    ) async {
      final app = await pumpAt(tester, '/add');
      await tester.enterText(find.byType(TextField).first, '150');
      await tap(tester, find.widgetWithText(CategoryTile, 'Food').first);
      picker.next = (name: r'C:\Users\me\Scans\receipt.pdf', bytes: pdf);
      await tap(tester, attachButton());
      expect(find.text('receipt.pdf'), findsOneWidget);
      picker.next = (name: 'second.pdf', bytes: pdf);
      await tap(tester, attachButton());
      // Changed their mind about one.
      await tap(tester, find.byTooltip('Remove second.pdf'));
      expect(find.text('second.pdf'), findsNothing);
      expect(await app.db.select(app.db.attachmentTable).get(), isEmpty);

      await tap(tester, find.widgetWithText(FilledButton, 'Save'));
      expect(find.text('Expense saved'), findsOneWidget);
      final rows = await app.db.select(app.db.attachmentTable).get();
      expect(rows.single.fileName, 'receipt.pdf');
      final tx = await (app.db.select(
        app.db.transactionTable,
      )..where((t) => t.id.equals(rows.single.transactionId))).getSingle();
      expect(tx.occurredOn, sampleToday.toIso());
    });

    testWidgets('editing: the files section saves at once', (tester) async {
      final app = await pumpAt(
        tester,
        '/transactions/{t01}/edit',
        before: (app) => keep(app, 't01', 'scan.pdf'),
      );
      expect(find.text('Files (1)'), findsOneWidget);
      expect(find.text('scan.pdf'), findsOneWidget);
      picker.next = (name: 'more.pdf', bytes: pdf);
      await tap(tester, attachButton());
      expect(find.text('more.pdf'), findsOneWidget);
      expect(await filesOf(app, app.transactionIds['t01']!), hasLength(2));
    });
  });

  testWidgets('at start, files of transactions deleted over 30 days ago '
      'are removed; recent ones are kept for undo', (tester) async {
    late String oldTx;
    late String recentTx;
    final app = await pumpAt(
      tester,
      '/',
      before: (app) async {
        oldTx = app.transactionIds['t01']!;
        recentTx = app.transactionIds['t02']!;
        await keep(app, 't01', 'old.pdf');
        await keep(app, 't02', 'recent.pdf');
        LedgerService at(DateTime when) {
          final clock = FixedClock(when.millisecondsSinceEpoch);
          return LedgerService(
            LedgerRepository(
              app.db,
              clock: clock,
              ids: UuidV7Generator(clock: clock),
            ),
          );
        }

        await at(DateTime(2026, 10, 1)).delete(app.profileId, oldTx);
        await at(DateTime(2026, 11, 20)).delete(app.profileId, recentTx);
      },
    );
    await tester.pumpAndSettle();
    final rows = await app.db.select(app.db.attachmentTable).get();
    final byTx = {for (final r in rows) r.transactionId: r};
    expect(byTx[oldTx]!.deletedAt, isNotNull);
    expect(byTx[recentTx]!.deletedAt, isNull);
    expect(
      await app.db.select(app.db.attachmentContentTable).get(),
      hasLength(1),
    );
  });
}
