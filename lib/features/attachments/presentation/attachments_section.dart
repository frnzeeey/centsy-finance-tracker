import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../data/attachment_file_picker.dart';
import '../data/attachment_repository.dart';
import '../data/attachment_type.dart';

/// The live files of a transaction, oldest first (M4.6b). Never holds the
/// bytes.
final attachmentsForProvider = StreamProvider.family<List<Attachment>, String>(
  (ref, transactionId) => ref
      .watch(attachmentRepositoryProvider)
      .watchFor(ref.watch(profileIdProvider), transactionId),
);

/// How many files each transaction keeps (those without any are left out),
/// for the mark on list rows.
final attachmentCountsProvider = StreamProvider<Map<String, int>>(
  (ref) => ref
      .watch(attachmentRepositoryProvider)
      .watchCounts(ref.watch(profileIdProvider)),
);

/// What to tell the user when [v] stopped an attachment action.
String attachmentProblem(AttachmentViolation v) => switch (v) {
  AttachmentViolation.empty => 'That file is empty.',
  AttachmentViolation.tooLarge =>
    'That file is over 10 MB. Try a smaller photo or PDF.',
  AttachmentViolation.unsupportedType =>
    'Only photos (JPEG, PNG, WebP, GIF, HEIC) and PDFs can be attached.',
  AttachmentViolation.tooMany =>
    'A transaction can keep up to '
        '${AttachmentRepository.maxPerTransaction} files.',
  AttachmentViolation.invalidName => 'Give the file a name.',
  AttachmentViolation.notFound => 'That file is no longer here.',
  AttachmentViolation.damaged =>
    "This file is damaged and can't be opened. Your other records are "
        'not affected.',
};

/// [bytes] as people read file sizes: "820 bytes", "340 KB", "2.4 MB".
String fileSizeLabel(int bytes) {
  if (bytes < 1024) return bytes == 1 ? '1 byte' : '$bytes bytes';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  // One decimal, rounded half up, without floating-point surprises.
  final tenths = (bytes * 10 + 512 * 1024) ~/ (1024 * 1024);
  return '${tenths ~/ 10}.${tenths % 10} MB';
}

/// The name a saved copy of [a] gets: its own, with the usual extension
/// added when the name lacks one that fits its kind.
String copyNameFor(Attachment a) {
  final lower = a.fileName.toLowerCase();
  final fits = [
    a.type.extension,
    if (a.type == AttachmentType.jpeg) 'jpeg',
    if (a.type == AttachmentType.heic) 'heif',
  ].any((e) => lower.endsWith('.$e'));
  return fits ? a.fileName : '${a.fileName}.${a.type.extension}';
}

IconData _iconFor(AttachmentType type) =>
    type.isImage ? Symbols.image_rounded : Symbols.picture_as_pdf_rounded;

String _kindLabel(AttachmentType type) => type.isImage ? 'Photo' : 'PDF';

/// Asks for a photo or PDF and checks it with the same rules the
/// repository applies. Null when the user cancelled or the file cannot be
/// attached (the reason is shown).
Future<PickedAttachment?> pickAttachment(
  BuildContext context,
  WidgetRef ref,
) async {
  final messenger = ScaffoldMessenger.of(context);
  void problem(String message) =>
      showToastWith(messenger, message, tone: ToastTone.problem);
  try {
    final picked = await ref
        .read(guardedAttachmentPickerProvider)
        .pick(dialogTitle: 'Attach a photo or PDF');
    if (picked == null) return null;
    final violation = AttachmentRepository.checkFile(picked.bytes);
    if (violation != null) {
      problem(attachmentProblem(violation));
      return null;
    }
    // A name that cleans to nothing (only control characters) gets one.
    final type = AttachmentType.sniff(picked.bytes)!;
    final name =
        cleanAttachmentName(picked.name) ?? 'Attachment.${type.extension}';
    return (name: name, bytes: picked.bytes);
  } on AttachmentException catch (e) {
    problem(attachmentProblem(e.violation));
  } on Exception {
    problem("Couldn't open that file. Nothing was attached.");
  }
  return null;
}

/// Asks for a new name for [a] and saves it.
Future<void> renameAttachment(
  BuildContext context,
  WidgetRef ref,
  Attachment a,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final profile = ref.read(profileIdProvider);
  final repo = ref.read(attachmentRepositoryProvider);
  final name = await showGlassDialog<String>(
    context: context,
    builder: (_) => _RenameDialog(initial: a.fileName),
  );
  if (name == null) return;
  try {
    await repo.rename(profile, a.id, name);
  } on AttachmentException catch (e) {
    showToastWith(
      messenger,
      attachmentProblem(e.violation),
      tone: ToastTone.problem,
    );
  }
}

/// Asks, then removes [a] for good. True when it was removed.
Future<bool> removeAttachment(
  BuildContext context,
  WidgetRef ref,
  Attachment a,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final profile = ref.read(profileIdProvider);
  final repo = ref.read(attachmentRepositoryProvider);
  final confirmed = await showGlassDialog<bool>(
    context: context,
    builder: (d) => GlassDialog(
      title: 'Remove this file?',
      message:
          '"${a.fileName}" will be deleted from Centsy. This can\'t be '
          'undone. Copies you saved elsewhere are not affected.',
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(d, true),
          child: const Text('Remove'),
        ),
      ],
    ),
  );
  if (confirmed != true) return false;
  try {
    await repo.remove(profile, a.id);
    showToastWith(messenger, 'File removed', tone: ToastTone.success);
    return true;
  } on AttachmentException catch (e) {
    showToastWith(
      messenger,
      attachmentProblem(e.violation),
      tone: ToastTone.problem,
    );
    return false;
  }
}

/// Saves a copy of [a] where the user chooses (the system's save dialog).
/// The copy is outside Centsy and not encrypted; the user picks where.
Future<void> saveAttachmentCopy(
  BuildContext context,
  WidgetRef ref,
  Attachment a,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final bytes = await ref
        .read(attachmentRepositoryProvider)
        .read(ref.read(profileIdProvider), a.id);
    final saved = await ref
        .read(guardedFileDialogsProvider)
        .save(
          fileName: copyNameFor(a),
          bytes: bytes,
          mimeType: a.type.mimeType,
          dialogTitle: 'Save a copy',
        );
    if (saved) {
      showToastWith(messenger, 'Copy saved', tone: ToastTone.success);
    }
  } on AttachmentException catch (e) {
    showToastWith(
      messenger,
      attachmentProblem(e.violation),
      tone: ToastTone.problem,
    );
  } on Exception {
    showToastWith(
      messenger,
      "Couldn't save the copy. The file in Centsy is unchanged.",
      tone: ToastTone.problem,
    );
  }
}

/// Opens [a] full screen: photos are shown, PDFs offer a saved copy.
void openAttachment(BuildContext context, Attachment a) => unawaited(
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => AttachmentViewer(attachment: a),
    ),
  ),
);

/// The files kept with a saved transaction, with Attach (M4.6b). Changes
/// are saved at once: files are not part of the transaction's own fields.
class AttachmentsSection extends ConsumerStatefulWidget {
  const AttachmentsSection({required this.transactionId, super.key});

  final String transactionId;

  @override
  ConsumerState<AttachmentsSection> createState() => _AttachmentsSectionState();
}

class _AttachmentsSectionState extends ConsumerState<AttachmentsSection> {
  var _busy = false;

  Future<void> _attach() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final picked = await pickAttachment(context, ref);
      if (picked == null) return;
      await ref
          .read(attachmentRepositoryProvider)
          .add(
            ref.read(profileIdProvider),
            widget.transactionId,
            fileName: picked.name,
            bytes: picked.bytes,
          );
      showToastWith(messenger, 'File attached', tone: ToastTone.success);
    } on AttachmentException catch (e) {
      showToastWith(
        messenger,
        attachmentProblem(e.violation),
        tone: ToastTone.problem,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final files =
        ref.watch(attachmentsForProvider(widget.transactionId)).value ??
        const <Attachment>[];
    final full = files.length >= AttachmentRepository.maxPerTransaction;
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            files.isEmpty ? 'Files' : 'Files (${files.length})',
            style: t.titleSmall,
          ),
        ),
        const SizedBox(height: Space.xs),
        for (final a in files) AttachmentTile(attachment: a),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: _busy || full ? null : _attach,
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Symbols.attach_file_rounded),
            label: Text(
              full
                  ? 'Up to ${AttachmentRepository.maxPerTransaction} files'
                  : 'Attach a photo or PDF',
            ),
          ),
        ),
      ],
    );
  }
}

/// One kept file: its kind, name and size. Tap opens it; the menu renames,
/// saves a copy or removes it.
class AttachmentTile extends ConsumerWidget {
  const AttachmentTile({required this.attachment, super.key});

  final Attachment attachment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = attachment;
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: Radii.mdAll,
      onTap: () => openAttachment(context, a),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: TouchTarget.min),
        child: Row(
          children: [
            const SizedBox(width: Space.xs),
            Icon(_iconFor(a.type), color: c.textSecondary),
            const SizedBox(width: Space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    a.fileName,
                    style: t.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${_kindLabel(a.type)} · ${fileSizeLabel(a.sizeBytes)}',
                    style: t.bodySmall,
                  ),
                ],
              ),
            ),
            AttachmentMenu(attachment: a),
          ],
        ),
      ),
    );
  }
}

enum _MenuAction { rename, save, remove }

/// Rename, Save a copy, Remove. [onRemoved] runs after a removal (the
/// viewer closes).
class AttachmentMenu extends ConsumerWidget {
  const AttachmentMenu({required this.attachment, this.onRemoved, super.key});

  final Attachment attachment;
  final VoidCallback? onRemoved;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      PopupMenuButton<_MenuAction>(
        tooltip: 'More for ${attachment.fileName}',
        icon: const Icon(Symbols.more_vert_rounded),
        onSelected: (action) async {
          switch (action) {
            case _MenuAction.rename:
              await renameAttachment(context, ref, attachment);
            case _MenuAction.save:
              await saveAttachmentCopy(context, ref, attachment);
            case _MenuAction.remove:
              if (await removeAttachment(context, ref, attachment)) {
                onRemoved?.call();
              }
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: _MenuAction.rename, child: Text('Rename')),
          PopupMenuItem(value: _MenuAction.save, child: Text('Save a copy')),
          PopupMenuItem(value: _MenuAction.remove, child: Text('Remove')),
        ],
      );
}

/// A file full screen: a photo, zoomable, or for a PDF what it is and a
/// way to save a copy (Centsy does not render PDFs, and never writes a
/// file anywhere the user did not choose). The bytes are read once, on
/// open, and checked against their SHA-256.
class AttachmentViewer extends ConsumerStatefulWidget {
  const AttachmentViewer({required this.attachment, super.key});

  final Attachment attachment;

  @override
  ConsumerState<AttachmentViewer> createState() => _AttachmentViewerState();
}

class _AttachmentViewerState extends ConsumerState<AttachmentViewer> {
  late Future<Uint8List> _bytes = _load();

  Future<Uint8List> _load() => ref
      .read(attachmentRepositoryProvider)
      .read(ref.read(profileIdProvider), widget.attachment.id);

  @override
  Widget build(BuildContext context) {
    // The latest name (renamed here) or nothing (removed elsewhere).
    final files = ref
        .watch(attachmentsForProvider(widget.attachment.transactionId))
        .value;
    final a =
        files?.where((f) => f.id == widget.attachment.id).firstOrNull ??
        widget.attachment;
    void close() => Navigator.of(context).maybePop();
    return Scaffold(
      appBar: AppBar(
        title: Text(a.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Save a copy',
            onPressed: () => saveAttachmentCopy(context, ref, a),
            icon: const Icon(Symbols.download_rounded),
          ),
          AttachmentMenu(attachment: a, onRemoved: close),
        ],
      ),
      body: FutureBuilder<Uint8List>(
        future: _bytes,
        builder: (context, snap) {
          if (snap.hasError) {
            final e = snap.error;
            return Center(
              child: ErrorState(
                title: "Couldn't open this file",
                message: e is AttachmentException
                    ? attachmentProblem(e.violation)
                    : 'Your data is safe. Try again.',
                onRetry: () => setState(() => _bytes = _load()),
              ),
            );
          }
          final bytes = snap.data;
          if (bytes == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!a.type.isImage) return _NotShown(attachment: a, pdf: true);
          return InteractiveViewer(
            maxScale: 6,
            child: Center(
              child: Image.memory(
                bytes,
                semanticLabel: a.fileName,
                gaplessPlayback: true,
                // HEIC needs the system's decoder, which not every device
                // has (Windows without the HEIF extension).
                errorBuilder: (_, _, _) => _NotShown(attachment: a),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A file Centsy keeps but does not show: a PDF, or a photo this device
/// cannot decode.
class _NotShown extends ConsumerWidget {
  const _NotShown({required this.attachment, this.pdf = false});

  final Attachment attachment;
  final bool pdf;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: EmptyState(
      icon: _iconFor(attachment.type),
      title: pdf
          ? 'PDF · ${fileSizeLabel(attachment.sizeBytes)}'
          : "This photo can't be shown here",
      message: pdf
          ? 'Centsy keeps it safely with the transaction. To read it, save '
                'a copy and open it in another app.'
          : 'This device has no viewer for this kind of photo. Save a copy '
                'to open it in another app.',
      action: FilledButton.icon(
        onPressed: () => saveAttachmentCopy(context, ref, attachment),
        icon: const Icon(Symbols.download_rounded),
        label: const Text('Save a copy'),
      ),
    ),
  );
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});
  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _name = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _submit() {
    final cleaned = cleanAttachmentName(_name.text);
    if (cleaned == null) {
      setState(
        () => _error = attachmentProblem(AttachmentViolation.invalidName),
      );
      return;
    }
    Navigator.pop(context, cleaned);
  }

  @override
  Widget build(BuildContext context) => GlassDialog(
    title: 'Rename file',
    content: TextField(
      controller: _name,
      autofocus: true,
      maxLength: AttachmentRepository.maxNameLength,
      decoration: InputDecoration(labelText: 'Name', errorText: _error),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Save')),
    ],
  );
}

/// Files picked for a transaction that is not saved yet (the Add screen):
/// kept in memory and attached once it is saved.
class PendingAttachments extends StatelessWidget {
  const PendingAttachments({
    required this.files,
    required this.onAttach,
    required this.onRemove,
    this.busy = false,
    super.key,
  });

  final List<PickedAttachment> files;
  final VoidCallback onAttach;
  final ValueChanged<int> onRemove;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    final full = files.length >= AttachmentRepository.maxPerTransaction;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, f) in files.indexed)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: TouchTarget.min),
            child: Row(
              children: [
                const SizedBox(width: Space.xs),
                Icon(
                  _iconFor(AttachmentType.sniff(f.bytes)!),
                  color: c.textSecondary,
                ),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        f.name,
                        style: t.bodyMedium,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(fileSizeLabel(f.bytes.length), style: t.bodySmall),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove ${f.name}',
                  onPressed: () => onRemove(i),
                  icon: const Icon(Symbols.close_rounded),
                ),
              ],
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: busy || full ? null : onAttach,
            icon: const Icon(Symbols.attach_file_rounded),
            label: Text(
              full
                  ? 'Up to ${AttachmentRepository.maxPerTransaction} files'
                  : 'Attach a photo or PDF',
            ),
          ),
        ),
      ],
    );
  }
}
