import '../../../core/database/centsy_database.dart';
import '../data/sync_api.dart';
import '../data/sync_store.dart';

/// What one sync did.
final class SyncReport {
  const SyncReport({
    this.pushed = const PushReport(),
    this.pulled = const ApplyReport(applied: 0, skipped: 0, failed: 0),
  });

  final PushReport pushed;
  final ApplyReport pulled;
}

/// Runs a sync (CLOUD_SYNC_ARCHITECTURE §3, ADR-045): push the queue in
/// batches of up to 200, pull every page since the cursor and write it in
/// one transaction, then push again whatever changed meanwhile. One sync
/// at a time: a call during a sync gets that sync's result. Throws
/// [SyncFailure]; whatever finished before stays done (the queue and
/// cursor only move on answers), so the next sync carries on.
///
/// Conflicts settle by themselves where their rule allows (ADR-047); the
/// rest are held, both sides kept, for SyncStore.resolve.
class SyncService {
  SyncService(
    this._store,
    this._api, {
    required this.currentUserId,
    this.pageSize = 500,
  });

  final SyncStore _store;
  final SyncApi _api;

  /// The signed-in account's id, or null when signed out.
  final String? Function() currentUserId;
  final int pageSize;

  static const _maxPushRounds = 50;
  static const _maxPages = 1000;

  Future<SyncReport>? _running;

  /// Turns sync on for [profileId] with the signed-in account, then syncs.
  /// Refuses an account that already holds another profile's data (the
  /// merge choices are M5.5), or a profile linked to another account.
  Future<SyncReport> turnOn(String profileId) async {
    final user = currentUserId();
    if (user == null) throw const SyncFailure(SyncProblem.signedOut);
    final linked = await _store.linkedUser();
    if (linked != null && linked != user) {
      throw const SyncFailure(SyncProblem.otherAccount);
    }
    await _ensureCloudIsOurs(profileId);
    await _store.enable(profileId, user);
    return syncNow();
  }

  /// Looks through what the account holds for a profile record that is
  /// not [profileId].
  Future<void> _ensureCloudIsOurs(String profileId) async {
    var since = 0;
    for (var page = 0; page < _maxPages; page++) {
      final p = await _api.pull(since: since, pageSize: 1000);
      for (final r in p.records) {
        if (r.entity == SyncEntity.profile.wire && r.id != profileId) {
          throw const SyncFailure(SyncProblem.cloudHasOtherData);
        }
      }
      if (!p.hasMore) return;
      since = p.nextCursor;
    }
  }

  Future<SyncReport> syncNow() => _running ??= _sync().whenComplete(() {
    _running = null;
  });

  /// Forgets the account this device syncs with (SyncStore.unlink) once
  /// a running sync has finished, so its answers cannot land afterwards.
  /// A sync asked for later finds sync off. With [onlyFrom], only when
  /// this device syncs with that account; returns whether it unlinked.
  Future<bool> unlink({String? onlyFrom}) async {
    for (var running = _running; running != null; running = _running) {
      try {
        await running;
      } on Object {
        // Its failure is the sync's own; unlinking goes ahead.
      }
    }
    final linked = await _store.linkedUser();
    if (linked == null || (onlyFrom != null && linked != onlyFrom)) {
      return false;
    }
    await _store.unlink();
    return true;
  }

  Future<SyncReport> _sync() async {
    final user = currentUserId();
    if (user == null) throw const SyncFailure(SyncProblem.signedOut);
    final linked = await _store.linkedUser();
    if (linked == null) throw StateError('Sync is not on');
    if (linked != user) throw const SyncFailure(SyncProblem.otherAccount);
    if (await _store.resyncRequired()) {
      throw const SyncFailure(SyncProblem.resyncRequired);
    }

    var pushed = await _push();
    final pulled = await _pull();
    pushed += await _push();
    await _store.markSuccess();
    return SyncReport(pushed: pushed, pulled: pulled);
  }

  Future<PushReport> _push() async {
    var report = const PushReport();
    final device = await _store.deviceId();
    for (var round = 0; round < _maxPushRounds; round++) {
      final changes = await _store.nextChanges();
      if (changes.isEmpty) break;
      final results = await _api.push(
        deviceId: device,
        schemaVersion: CentsyDatabase.latestSchemaVersion,
        changes: changes,
      );
      final r = await _store.recordResults(results);
      report += r;
      // Unanswered changes stay sent; resending now would loop.
      if (r.unanswered == changes.length) break;
    }
    return report;
  }

  Future<ApplyReport> _pull() async {
    var since = await _store.pullCursor();
    final records = <RemoteRecord>[];
    for (var page = 0; page < _maxPages; page++) {
      final p = await _api.pull(since: since, pageSize: pageSize);
      if (p.resyncRequired) {
        await _store.markResyncRequired();
        throw const SyncFailure(SyncProblem.resyncRequired);
      }
      records.addAll(p.records);
      since = p.nextCursor;
      if (!p.hasMore) break;
    }
    // All pages in one transaction: a record can point at one that comes
    // on a later page (it was edited later), and order is by entity.
    return _store.applyPulled(records, nextCursor: since);
  }
}
