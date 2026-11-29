import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show TableUpdate;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../core/database/centsy_database.dart' show SyncConflictRow;
import '../../../core/logging/problem_log.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/application/auth_service.dart';
import '../data/sync_api.dart';
import '../data/sync_store.dart';
import 'guest_migration_service.dart';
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
    entitlements: ref.watch(entitlementServiceProvider),
  );
});

/// Joining an account that holds another device's data (M5.5, ADR-050),
/// or null when the build has no backend.
final guestMigrationServiceProvider = Provider<GuestMigrationService?>((ref) {
  final api = ref.watch(syncApiProvider);
  final auth = ref.watch(authServiceProvider);
  if (api == null || auth == null) return null;
  return GuestMigrationService(
    db: ref.watch(dbProvider),
    api: api,
    currentUserId: () => auth.account?.userId,
    databaseFile: ref.watch(databaseFileProvider).requireValue,
    keyStore: ref.watch(databaseKeyStoreProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
    entitlements: ref.watch(entitlementServiceProvider),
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

  /// Syncs and checks this device's data against the server's (M5.8b,
  /// CLOUD_SYNC §8). Returns the problem, or null and what the check found
  /// (null when it could not compare: another device synced meanwhile).
  Future<(SyncProblem?, IntegrityResult?)> checkNow() async {
    final service = ref.read(syncServiceProvider);
    if (service == null) return (SyncProblem.signedOut, null);
    IntegrityResult? result;
    final problem = await _run(() async {
      final report = await service.checkNow();
      result = report.integrity;
      return report;
    });
    return (problem, result);
  }

  /// Turns sync off for the active profile. The data stays here and in
  /// the account; turning on again with the same account carries on.
  Future<void> turnOff() async {
    await ref.read(syncStoreProvider).disable(ref.read(profileIdProvider));
    _changed();
    if (ref.mounted) state = const SyncActivity();
  }

  /// Stops syncing with the account this device's data is linked to (it
  /// was deleted, or the user moves to another account): SyncService.unlink.
  /// The data stays here, and sync can then be turned on with the
  /// signed-in account. Throws only if the database write fails.
  Future<void> unlink() async {
    final service = ref.read(syncServiceProvider);
    if (service == null) return;
    await service.unlink();
    _changed();
    if (ref.mounted) state = const SyncActivity();
  }

  /// Applies the user's [choice] for the held item [issueId], then starts
  /// a sync in the background so it reaches the server (its problems show
  /// on the Sync card). Returns the copy's id with [SyncChoice.keepBoth].
  Future<(SyncChoiceOutcome, String?)> resolve(
    String issueId,
    SyncChoice choice,
  ) async {
    final store = ref.read(syncStoreProvider);
    final String? copyId;
    try {
      copyId = await store.resolve(issueId, choice);
    } on StateError {
      return (SyncChoiceOutcome.gone, null);
    } on SyncFailure {
      return (SyncChoiceOutcome.refused, null);
    }
    unawaited(syncNow());
    return (SyncChoiceOutcome.done, copyId);
  }

  Future<SyncProblem?> _run(Future<Object?> Function() sync) async {
    if (ref.mounted) {
      state = SyncActivity(running: true, problem: state.problem);
    }
    SyncProblem? problem;
    try {
      final report = await sync();
      if (report is SyncReport &&
          report.integrity == IntegrityResult.mismatch) {
        // Logged without financial values: the kinds of record only.
        final status = await ref.read(syncStoreProvider).integrityStatus();
        logProblem(
          'Sync: the data check still differs from the server in '
          '${status?.entities.join(', ')}',
        );
      }
    } on SyncFailure catch (e) {
      problem = e.problem;
      if (problem != SyncProblem.offline) logProblem('Sync failed', e);
    } on Object catch (e, s) {
      // A bug or a local rule the server's data broke: shown as a
      // server problem, details only in the log (no financial data).
      problem = SyncProblem.server;
      logProblem('Sync failed', e, s);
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

/// A held item with this device's record as it is now (M5.4b).
@immutable
final class SyncIssue {
  const SyncIssue({required this.row, required this.mine});

  final SyncConflictRow row;

  /// This device's record now (what keeping it sends); null when it is not
  /// here.
  final Map<String, Object?>? mine;

  SyncEntity get entity => SyncEntity.byWire(row.entity)!;

  /// The server's or other device's version; null when deleted or unknown.
  Map<String, Object?>? get theirs => row.remotePayload == null
      ? null
      : (jsonDecode(row.remotePayload!) as Map).cast<String, Object?>();

  Set<SyncChoice> get choices => SyncStore.choicesFor(row);
}

/// What the review page shows: the items waiting for the user, what
/// settled by itself in the last [logDays] days, and the names both
/// refer to.
@immutable
final class SyncReview {
  const SyncReview({
    required this.issues,
    required this.settled,
    required this.names,
  });

  /// How far back the log goes: settled items are kept 30 days.
  static const logDays = 30;

  final List<SyncIssue> issues;

  /// Newest first.
  final List<SyncConflictRow> settled;
  final SyncNames names;
}

/// [SyncReview], read again after every write to the database.
final syncReviewProvider = StreamProvider<SyncReview>((ref) async* {
  final db = ref.watch(dbProvider);
  final store = ref.watch(syncStoreProvider);
  final clock = ref.watch(clockProvider);
  Future<SyncReview> read() async {
    final issues = await store.openIssues();
    final since =
        clock.nowMillis() - SyncReview.logDays * Duration.millisecondsPerDay;
    return SyncReview(
      issues: [
        for (final row in issues)
          if (SyncEntity.byWire(row.entity) != null)
            SyncIssue(row: row, mine: await store.currentLocal(row)),
      ],
      settled: await store.settledAutomatically(since),
      names: await store.names(),
    );
  }

  yield await read();
  await for (final _ in db.tableUpdates()) {
    yield await read();
  }
});

/// How a choice on a held item went.
enum SyncChoiceOutcome {
  /// Done; uploading it has started.
  done,

  /// The item was settled meanwhile (by a sync, or on another screen).
  gone,

  /// A rule on this device refuses the server's version: nothing changed.
  refused,
}
