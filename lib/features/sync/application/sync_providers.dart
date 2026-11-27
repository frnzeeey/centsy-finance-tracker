import 'package:drift/drift.dart' show TableUpdate;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/application/auth_service.dart';
import '../data/sync_api.dart';
import '../data/sync_store.dart';
import 'sync_service.dart';

/// The local side of sync. Only read below the startup gate.
final syncStoreProvider = Provider<SyncStore>(
  (ref) => SyncStore(
    ref.watch(dbProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);

/// The sync server, or null when the build has no backend (ADR-043).
/// Tests override it with FakeSyncServer.
final syncApiProvider = Provider<SyncApi?>((ref) {
  final config = ref.watch(backendConfigProvider);
  final auth = ref.watch(authServiceProvider);
  if (config == null || auth == null) return null;
  final api = SupabaseSyncApi(config, () => syncToken(auth));
  ref.onDispose(api.close);
  return api;
});

/// [auth]'s access token, its failures as sync problems: a refresh that
/// could not reach the server is [SyncProblem.offline], not a sign-out.
Future<String> syncToken(AuthService auth) async {
  try {
    return await auth.accessToken();
  } on AuthFailure catch (e) {
    throw SyncFailure(switch (e.problem) {
      AuthProblem.offline => SyncProblem.offline,
      AuthProblem.sessionEnded => SyncProblem.signedOut,
      _ => SyncProblem.server,
    }, 'token: ${e.problem.name}');
  }
}

/// Syncing, or null when the build has no backend.
final syncServiceProvider = Provider<SyncService?>((ref) {
  final api = ref.watch(syncApiProvider);
  final auth = ref.watch(authServiceProvider);
  if (api == null || auth == null) return null;
  return SyncService(
    ref.watch(syncStoreProvider),
    api,
    currentUserId: () => auth.account?.userId,
  );
});

/// Whether sync is on for the active profile, and its counts.
@immutable
final class SyncStatus {
  const SyncStatus({
    required this.on,
    required this.linkedUser,
    required this.counts,
  });

  /// Sync is on for the active profile (changes are being captured).
  final bool on;

  /// The account this device's data syncs with (kept after turning off).
  final String? linkedUser;
  final SyncCounts counts;
}

/// [SyncStatus], read again after every write to the database (the
/// counts are small queries on small tables).
final syncStatusProvider = StreamProvider<SyncStatus>((ref) async* {
  final db = ref.watch(dbProvider);
  final store = ref.watch(syncStoreProvider);
  final profile = ref.watch(profileIdProvider);
  Future<SyncStatus> read() async => SyncStatus(
    on: await store.syncedProfileId() == profile,
    linkedUser: await store.linkedUser(),
    counts: await store.counts(),
  );
  yield await read();
  await for (final _ in db.tableUpdates()) {
    yield await read();
  }
});

/// What syncing is doing on screen: whether a sync is running and how the
/// last one ended.
@immutable
final class SyncActivity {
  const SyncActivity({this.running = false, this.problem});

  final bool running;

  /// Why the last sync did not complete; null after one that did (or
  /// before the first).
  final SyncProblem? problem;
}

/// Turns sync on and off and runs syncs (from the screen and from
/// SyncRunner), keeping [SyncActivity] for the screen. Never throws:
/// every failure becomes [SyncActivity.problem].
final syncControllerProvider = NotifierProvider<SyncController, SyncActivity>(
  SyncController.new,
);

class SyncController extends Notifier<SyncActivity> {
  @override
  SyncActivity build() => const SyncActivity();

  /// Turns sync on for the active profile with the signed-in account and
  /// syncs. Returns the problem, or null when it worked.
  Future<SyncProblem?> turnOn() async {
    final service = ref.read(syncServiceProvider);
    if (service == null) return SyncProblem.signedOut;
    final profile = ref.read(profileIdProvider);
    return _run(() => service.turnOn(profile));
  }

  /// Syncs now if sync is on. Returns the problem, or null when it worked
  /// (or sync is off).
  Future<SyncProblem?> syncNow() async {
    final service = ref.read(syncServiceProvider);
    if (service == null) return null;
    final store = ref.read(syncStoreProvider);
    if (await store.syncedProfileId() != ref.read(profileIdProvider)) {
      return null;
    }
    return _run(service.syncNow);
  }

  /// Turns sync off for the active profile. The data stays here and in
  /// the account; turning on again with the same account carries on.
  Future<void> turnOff() async {
    await ref.read(syncStoreProvider).disable(ref.read(profileIdProvider));
    _changed();
    if (ref.mounted) state = const SyncActivity();
  }

  Future<SyncProblem?> _run(Future<void> Function() sync) async {
    if (ref.mounted) {
      state = SyncActivity(running: true, problem: state.problem);
    }
    SyncProblem? problem;
    try {
      await sync();
    } on SyncFailure catch (e) {
      problem = e.problem;
      if (problem != SyncProblem.offline) debugPrint('Sync failed: $e');
    } on Object catch (e, s) {
      // A bug or a local rule the server's data broke: shown as a
      // server problem, details only in the log (no financial data).
      problem = SyncProblem.server;
      debugPrint('Sync failed: $e\n$s');
    }
    _changed();
    if (ref.mounted) state = SyncActivity(problem: problem);
    return problem;
  }

  /// Sync state is written with plain SQL, which drift's streams do not
  /// see: announce it so the status is read again.
  void _changed() {
    if (!ref.mounted) return;
    ref.read(dbProvider).notifyUpdates({const TableUpdate('sync_state')});
  }
}
