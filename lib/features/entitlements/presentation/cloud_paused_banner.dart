import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../../design_system/design_system.dart';
import '../../backup/presentation/your_data_screen.dart' show yourDataPath;
import '../../cloud_backup/application/cloud_backup_providers.dart';
import '../../sync/application/sync_providers.dart';
import '../entitlement_service.dart';
import 'upgrade_sheet.dart';

/// What the cloud-paused banner says, by what is paused (M6.5).
({String title, String body}) cloudPausedText({
  required bool sync,
  required bool backup,
}) {
  final what = sync && backup
      ? 'sync and cloud backup'
      : sync
      ? 'sync'
      : 'cloud backup';
  return (
    title: sync && backup
        ? 'Sync and cloud backup are paused'
        : sync
        ? 'Sync is paused'
        : 'Cloud backup is paused',
    body:
        'Your plan no longer includes $what. Everything on this device '
        'keeps working and nothing is lost. Back up to a file to keep a '
        'copy.',
  );
}

/// Closed for this run of the app.
final cloudPausedDismissedProvider = NotifierProvider<_Dismissed, bool>(
  _Dismissed.new,
);

class _Dismissed extends Notifier<bool> {
  @override
  bool build() => false;

  void dismiss() => state = true;
}

/// On Home after a plan with the cloud ends while sync or cloud backup is
/// on (M6.5, FREEMIUM §3): sync stops sending and receiving and backups
/// stop, everything on the device keeps working, and the banner says so
/// with a way to back up to a file and to see Centsy Pro. Nothing shows
/// while the plan includes them (or limits aren't enforced). It can be
/// closed for the rest of the run; turning sync and cloud backup off, or
/// renewing, removes it for good.
class CloudPausedBanner extends ConsumerWidget {
  const CloudPausedBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(entitlementServiceProvider);
    final noSync = !plan.allows(Feature.cloudSync);
    final noBackup = !plan.allows(Feature.cloudBackup);
    // The usual case reads nothing more.
    if (!noSync && !noBackup) return const SizedBox.shrink();
    if (ref.watch(cloudPausedDismissedProvider)) return const SizedBox.shrink();
    final sync = noSync && (ref.watch(syncStatusProvider).value?.on ?? false);
    final backup =
        noBackup && (ref.watch(cloudBackupStatusProvider).value?.on ?? false);
    if (!sync && !backup) return const SizedBox.shrink();
    final text = cloudPausedText(sync: sync, backup: backup);
    final c = context.centsy;
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.lg),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            Space.lg,
            Space.md,
            Space.xs,
            Space.sm,
          ),
          decoration: BoxDecoration(
            color: tintContainer(c, c.warning),
            borderRadius: Radii.mdAll,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: Space.xs),
                child: Icon(Symbols.cloud_off_rounded, color: c.warning),
              ),
              const SizedBox(width: Space.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      text.title,
                      style: t.titleSmall?.copyWith(color: c.textPrimary),
                    ),
                    const SizedBox(height: Space.xs),
                    Text(
                      text.body,
                      style: t.bodyMedium?.copyWith(color: c.textPrimary),
                    ),
                    Wrap(
                      spacing: Space.xs,
                      children: [
                        TextButton(
                          onPressed: () => context.go(yourDataPath),
                          child: const Text('Back up to a file'),
                        ),
                        TextButton(
                          onPressed: () =>
                              showUpgradeSheet(context, reason: text.body),
                          child: const Text('See Centsy Pro'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () =>
                    ref.read(cloudPausedDismissedProvider.notifier).dismiss(),
                icon: const Icon(Symbols.close_rounded),
                tooltip: 'Close',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
