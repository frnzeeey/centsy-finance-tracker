import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/data_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/application/auth_service.dart';
import '../application/sync_providers.dart';

/// Syncs by itself while the app is open (CLOUD_SYNC_ARCHITECTURE §3):
/// when it starts, when it comes back to the foreground, when the user
/// signs in, every [period], and [debounce] after the last edit. Only
/// when the build has a backend, the user is signed in and sync is on for
/// the profile (SyncController checks); no OS background jobs.
///
/// Never blocks or breaks the app: a failed sync is shown in Settings →
/// Account and tried again on the next of these.
class SyncRunner extends ConsumerStatefulWidget {
  const SyncRunner({
    required this.child,
    this.period = const Duration(minutes: 5),
    this.debounce = const Duration(seconds: 5),
    super.key,
  });

  final Widget child;
  final Duration period;
  final Duration debounce;

  @override
  ConsumerState<SyncRunner> createState() => _SyncRunnerState();
}

class _SyncRunnerState extends ConsumerState<SyncRunner> {
  AppLifecycleListener? _lifecycle;
  Timer? _periodic;
  Timer? _afterEdit;
  StreamSubscription<Object?>? _writes;

  @override
  void initState() {
    super.initState();
    // Guest builds have no sync at all (ADR-043).
    if (ref.read(syncServiceProvider) == null) return;
    _lifecycle = AppLifecycleListener(onResume: _sync);
    _periodic = Timer.periodic(widget.period, (_) => _sync());
    _writes = ref.read(dbProvider).tableUpdates().listen((_) => _onWrite());
    ref.listenManual<SignedInAccount?>(
      signedInAccountProvider.select((a) => a.value),
      (previous, next) {
        if (next != null && next != previous) _sync();
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    _periodic?.cancel();
    _afterEdit?.cancel();
    unawaited(_writes?.cancel());
    super.dispose();
  }

  /// Any write: sync once writes have paused for [SyncRunner.debounce], if
  /// there is a change to send. A sync's own writes leave nothing to send,
  /// so they do not start another.
  void _onWrite() {
    if (ref.read(syncControllerProvider).running) return;
    _afterEdit?.cancel();
    _afterEdit = Timer(widget.debounce, () async {
      if (!mounted) return;
      if (await ref.read(syncStoreProvider).hasChangesToPush()) _sync();
    });
  }

  void _sync() {
    if (!mounted) return;
    if (ref.read(authServiceProvider)?.account == null) return;
    unawaited(ref.read(syncControllerProvider.notifier).syncNow());
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
