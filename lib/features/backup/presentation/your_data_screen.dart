import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../shared/presentation/widgets.dart' show PageBody;
import '../data/backup_exceptions.dart';
import 'backup_dialogs.dart';
import 'restore_flow.dart';

/// Where Settings → Your data lives.
const yourDataPath = '/settings/data';

/// Settings → Your data: back up, restore and export (PRD §5: free, at
/// any time, no account). Files go only where the user saves them.
class YourDataScreen extends ConsumerStatefulWidget {
  const YourDataScreen({super.key});

  @override
  ConsumerState<YourDataScreen> createState() => _YourDataScreenState();
}

class _YourDataScreenState extends ConsumerState<YourDataScreen> {
  Future<void> _backUp() async {
    final choice = await showBackupOptionsSheet(context);
    if (choice == null || !mounted) return;
    final transfer = ref.read(dataTransferServiceProvider);
    final db = ref.read(dbProvider);
    var allowIssues = false;
    while (true) {
      if (!mounted) return;
      try {
        final backup = await runWithProgress(
          context,
          'Making your backup…',
          () => transfer.prepareBackup(
            db,
            passphrase: choice.passphrase,
            allowLedgerIssues: allowIssues,
          ),
        );
        if (await transfer.saveBackup(backup) && mounted) {
          showToast(context, 'Backup saved', tone: ToastTone.success);
        }
        return;
      } on BackupLedgerIssuesException catch (e) {
        if (!mounted) return;
        switch (await askBackUpDespiteIssues(context, e.report)) {
          case LedgerIssuesChoice.backUpAnyway:
            allowIssues = true;
          case LedgerIssuesChoice.showDetails:
            if (mounted) context.push<void>('/data-check').ignore();
            return;
          case null:
            return;
        }
      } on Object catch (e) {
        if (mounted) await showBackupFailure(context, e);
        return;
      }
    }
  }

  Future<void> _export() async {
    final today = ref.read(todayProvider);
    final period = await showCentsySheet<ExportPeriod>(
      context: context,
      glass: true,
      isScrollControlled: true,
      useRootNavigator: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.lg,
                  0,
                  Space.lg,
                  Space.sm,
                ),
                child: Semantics(
                  header: true,
                  child: Text(
                    'Export transactions',
                    style: Theme.of(sheetContext).textTheme.titleMedium,
                  ),
                ),
              ),
              for (final p in ExportPeriod.values)
                ListTile(
                  title: Text(p.label),
                  onTap: () => Navigator.of(sheetContext).pop(p),
                ),
            ],
          ),
        ),
      ),
    );
    if (period == null || !mounted) return;
    final (from, to) = period.range(today);
    try {
      final rows = await ref
          .read(dataTransferServiceProvider)
          .exportTransactions(
            ref.read(csvExportServiceProvider),
            ref.read(profileIdProvider),
            from: from,
            to: to,
          );
      if (!mounted || rows == null) return;
      showToast(
        context,
        rows == 0
            ? 'No transactions in that period, so nothing was exported.'
            : 'Exported ${rows == 1 ? '1 row' : '$rows rows'}',
        tone: rows == 0 ? ToastTone.info : ToastTone.success,
      );
    } on Object catch (e) {
      if (mounted) await showBackupFailure(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    Widget body(String text) =>
        Text(text, style: t.bodyMedium?.copyWith(color: c.textSecondary));
    return Scaffold(
      appBar: AppBar(title: const Text('Your data')),
      body: PageBody(
        maxWidth: 720,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionCard(
              title: 'Back up',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  body(
                    'Save a copy of all your data as one file. Keep it '
                    'somewhere other than this device, like a USB drive or '
                    'a folder that is backed up.',
                  ),
                  const SizedBox(height: Space.lg),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.icon(
                      onPressed: _backUp,
                      icon: const Icon(Symbols.save_rounded),
                      label: const Text('Back up now'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.lg),
            SectionCard(
              title: 'Restore',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  body(
                    'Replace the data on this device with a backup. Centsy '
                    'checks the whole backup first, and keeps a copy of '
                    'your current data on this device.',
                  ),
                  const SizedBox(height: Space.lg),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      onPressed: () => runRestoreFlow(context, ref),
                      icon: const Icon(Symbols.settings_backup_restore_rounded),
                      label: const Text('Restore from a backup'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.lg),
            SectionCard(
              title: 'Export',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  body(
                    'Your transactions as a CSV file, for a spreadsheet. '
                    'One row per account and category, so each account adds '
                    'up to its balance.',
                  ),
                  const SizedBox(height: Space.lg),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      onPressed: _export,
                      icon: const Icon(Symbols.table_view_rounded),
                      label: const Text('Export transactions'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.xl),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Symbols.lock_rounded,
                  size: IconSizes.sm,
                  color: c.textSecondary,
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  child: Text(
                    'Backups and exports are only saved where you choose. '
                    'Centsy never uploads them.',
                    style: t.bodySmall?.copyWith(color: c.textSecondary),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Which transactions to export.
enum ExportPeriod {
  all('All transactions'),
  thisMonth('This month'),
  lastMonth('Last month'),
  thisYear('This year'),
  lastYear('Last year');

  const ExportPeriod(this.label);
  final String label;

  /// First and last date (inclusive) relative to [today]; null for no
  /// limit.
  (CalendarDate?, CalendarDate?) range(CalendarDate today) {
    CalendarDate lastOf(int year, int month) =>
        CalendarDate(year, month, DateTime(year, month + 1, 0).day);
    final y = today.year;
    final m = today.month;
    final (py, pm) = m == 1 ? (y - 1, 12) : (y, m - 1);
    return switch (this) {
      ExportPeriod.all => (null, null),
      ExportPeriod.thisMonth => (CalendarDate(y, m, 1), lastOf(y, m)),
      ExportPeriod.lastMonth => (CalendarDate(py, pm, 1), lastOf(py, pm)),
      ExportPeriod.thisYear => (CalendarDate(y, 1, 1), CalendarDate(y, 12, 31)),
      ExportPeriod.lastYear => (
        CalendarDate(y - 1, 1, 1),
        CalendarDate(y - 1, 12, 31),
      ),
    };
  }
}
