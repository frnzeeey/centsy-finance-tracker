import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../auth/application/auth_providers.dart';
import '../../auth/application/auth_service.dart';
import '../application/cloud_backup_providers.dart';

/// The daily cloud backup (M5.6b, CLOUD_SYNC_ARCHITECTURE §9): checks
/// when the app starts, when it comes back to the foreground, when the
/// user signs in and every [period]; CloudBackupController.runDaily backs
/// up if cloud backup is on and this device has not backed up today. Only
/// while the app is open, no OS background jobs, like SyncRunner.
///
/// Never blocks or breaks the app: a backup that was not made is shown in
/// Settings → Account and tried again later.
class CloudBackupRunner extends ConsumerStatefulWidget {
  const CloudBackupRunner({
    required this.child,
    this.period = const Duration(hours: 1),
    super.key,
  });

  final Widget child;
  final Duration period;

  @override
  ConsumerState<CloudBackupRunner> createState() => _CloudBackupRunnerState();
}

class _CloudBackupRunnerState extends ConsumerState<CloudBackupRunner> {
  AppLifecycleListener? _lifecycle;
  Timer? _periodic;

  @override
  void initState() {
    super.initState();
    // Guest builds have no cloud backup at all (ADR-043).
    if (ref.read(cloudBackupServiceProvider) == null) return;
    _lifecycle = AppLifecycleListener(onResume: _check);
    _periodic = Timer.periodic(widget.period, (_) => _check());
    ref.listenManual<SignedInAccount?>(
      signedInAccountProvider.select((a) => a.value),
      (previous, next) {
        if (next != null && next != previous) _check();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _periodic?.cancel();
    super.dispose();
  }

  void _check() {
    if (!mounted) return;
    unawaited(ref.read(cloudBackupControllerProvider.notifier).runDaily());
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
