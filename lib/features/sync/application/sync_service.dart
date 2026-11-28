import '../../../core/database/centsy_database.dart';
import '../../entitlements/entitlement_service.dart';
import '../data/sync_api.dart';
import '../data/sync_digest.dart';
import '../data/sync_store.dart';

/// What one sync did.
final class SyncReport {
  const SyncReport({
    this.pushed = const PushReport(),
    this.pulled = const ApplyReport(applied: 0, skipped: 0, failed: 0),
    this.resync,
    this.integrity,
  });

  final PushReport pushed;
  final ApplyReport pulled;

  /// Set when this sync made a full resync (ADR-054).
  final ResyncReport? resync;

  /// Set when this sync checked this device's data against the server's
  /// (CLOUD_SYNC_ARCHITECTURE §8); null when no check ran or it could not
  /// mean anything (another device synced meanwhile, or too much waits to
  /// be sent).
  final IntegrityResult? integrity;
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
///
/// Since M5.8b (ADR-054): when the server says this device must resync in
/// full, the sync pulls everything and sets it against this device's data
/// (SyncStore.resync) instead of stopping. After the first sync, weekly,
/// after a full resync and on demand ([checkNow]), it compares this
/// device's integrity digest with the server's. A difference is pulled
/// again for the differing kinds; one that stays makes a full resync.
class SyncService {
  SyncService(
    this._store,
    this._api, {
    required this.currentUserId,
    this.pageSize = 500,
    this.entitlements = const EntitlementService(),
  });

  final SyncStore _store;
  final SyncApi _api;

  /// Whether the plan includes sync (Feature.cloudSync, M6.1): checked
  /// before anything is sent, by [turnOn] and by every sync.
  final EntitlementService entitlements;

  /// The signed-in account's id, or null when signed out.
  final String? Function() currentUserId;
  final int pageSize;

  static const _maxPushRounds = 50;
  static const _maxPages = 1000;

  Future<SyncReport>? _running;

  /// Turns sync on for [profileId] with the signed-in account, then syncs.
  /// Refuses an account that already holds another profile's data (the
  /// merge choices are M5.5), or a profile linked to another account.
  /// Refuses with [SyncProblem.notIncluded] when the plan has no sync.
  Future<SyncReport> turnOn(String profileId) async {
    _checkPlan();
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

  void _checkPlan() {
    if (!entitlements.allows(Feature.cloudSync)) {
      throw const SyncFailure(SyncProblem.notIncluded);
    }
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

  Future<SyncReport> syncNow() => _start(check: false);

  /// Syncs and checks this device's data against the server's whether or
  /// not the check is due (Settings → Account → Sync, "Check now"). Waits
  /// for a sync already running.
  Future<SyncReport> checkNow() async {
    await _settled();
    return _start(check: true);
  }

  Future<SyncReport> _start({required bool check}) =>
      _running ??= _sync(check: check).whenComplete(() {
        _running = null;
      });

  /// Waits until no sync is running (their failures are their own).
  Future<void> _settled() async {
    for (var running = _running; running != null; running = _running) {
      try {
        await running;
      } on Object {
        // The sync's own failure.
      }
    }
  }

  /// Forgets the account this device syncs with (SyncStore.unlink) once
  /// a running sync has finished, so its answers cannot land afterwards.
  /// A sync asked for later finds sync off. With [onlyFrom], only when
  /// this device syncs with that account; returns whether it unlinked.
  Future<bool> unlink({String? onlyFrom}) async {
    await _settled();
    final linked = await _store.linkedUser();
    if (linked == null || (onlyFrom != null && linked != onlyFrom)) {
      return false;
    }
    await _store.unlink();
    return true;
  }

  Future<SyncReport> _sync({required bool check}) async {
    _checkPlan();
    final user = currentUserId();
    if (user == null) throw const SyncFailure(SyncProblem.signedOut);
    final linked = await _store.linkedUser();
    if (linked == null) throw StateError('Sync is not on');
    if (linked != user) throw const SyncFailure(SyncProblem.otherAccount);

    ResyncReport? resync;
    // Before pushing: a change to a record deleted elsewhere is then held
    // as such, not sent against a record the server no longer has.
    if (await _store.resyncRequired()) resync = await _fullResync();
    var pushed = await _push();
    var pulled = const ApplyReport(applied: 0, skipped: 0, failed: 0);
    if (await _pull() case final p?) {
      pulled = p;
    } else {
      resync = await _fullResync();
    }
    IntegrityResult? integrity;
    if (resync != null || check || await _store.integrityCheckDue()) {
      integrity = await _verify(afterFullResync: resync != null);
      if (integrity == IntegrityResult.mismatch && resync == null) {
        // The check made a full resync required: made now, then checked.
        resync = await _fullResync();
        integrity = await _verify(afterFullResync: true);
      }
    }
    pushed += await _push();
    await _store.markSuccess();
    return SyncReport(
      pushed: pushed,
      pulled: pulled,
      resync: resync,
      integrity: integrity,
    );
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

  /// Pulls every page since the cursor and writes them; null (and the
  /// resync remembered as required) when the server says this device must
  /// resync in full.
  Future<ApplyReport?> _pull() async {
    var since = await _store.pullCursor();
    final records = <RemoteRecord>[];
    for (var page = 0; page < _maxPages; page++) {
      final p = await _api.pull(since: since, pageSize: pageSize);
      if (p.resyncRequired) {
        await _store.markResyncRequired();
        return null;
      }
      records.addAll(p.records);
      since = p.nextCursor;
      if (!p.hasMore) break;
    }
    // All pages in one transaction: a record can point at one that comes
    // on a later page (it was edited later), and order is by entity.
    return _store.applyPulled(records, nextCursor: since);
  }

  /// Everything the server holds, from version 0: the records, the cursor
  /// after them, and the newest tombstone the server has dropped (from the
  /// last page, read after the others: a tombstone dropped while paging
  /// is then known as dropped).
  Future<(List<RemoteRecord>, int, int)> _pullAll() async {
    var since = 0;
    var pruned = 0;
    final records = <RemoteRecord>[];
    for (var page = 0; page < _maxPages; page++) {
      final p = await _api.pull(since: since, pageSize: pageSize);
      if (p.resyncRequired) {
        // A pull from the start never needs a resync on a sound server.
        throw const SyncFailure(SyncProblem.server, 'resync from 0');
      }
      records.addAll(p.records);
      since = p.nextCursor;
      pruned = p.prunedThrough;
      if (!p.hasMore) break;
    }
    return (records, since, pruned);
  }

  /// The full resync (CLOUD_SYNC_ARCHITECTURE §6, ADR-054). The resync
  /// stays required until it has been written, so an interrupted one is
  /// made again by the next sync.
  Future<ResyncReport> _fullResync() async {
    final (records, cursor, pruned) = await _pullAll();
    return _store.resync(records, cursor: cursor, prunedThrough: pruned);
  }

  /// Compares this device's integrity digest with the server's (§8). A
  /// difference is pulled again for the differing kinds (transactions for
  /// a balance) and compared again. One that stays is logged as a
  /// mismatch and, unless a full resync has just run, makes one required.
  /// Null when the comparison could not mean anything.
  Future<IntegrityResult?> _verify({required bool afterFullResync}) async {
    final first = await _compare();
    if (first == null) return null;
    if (first.none) {
      await _store.recordIntegrity(IntegrityResult.ok);
      return IntegrityResult.ok;
    }
    final kinds = {
      for (final k in first.entities) SyncEntity.byWire(k)!,
      if (first.balances > 0) SyncEntity.transaction,
    };
    final (records, cursor, pruned) = await _pullAll();
    await _store.resync(
      records,
      cursor: cursor,
      prunedThrough: pruned,
      only: kinds,
    );
    final second = await _compare();
    if (second == null) return null;
    final names = {for (final k in kinds) k.wire};
    if (second.none) {
      await _store.recordIntegrity(IntegrityResult.repaired, entities: names);
      return IntegrityResult.repaired;
    }
    await _store.recordIntegrity(
      IntegrityResult.mismatch,
      entities: {...names, ...second.entities},
    );
    if (!afterFullResync) await _store.markResyncRequired();
    return IntegrityResult.mismatch;
  }

  /// Where this device's digest and the server's differ; null when they
  /// cannot be compared: too many records wait to be sent or for the user,
  /// or the server has versions this device has not pulled (another device
  /// synced meanwhile; the next check compares again).
  Future<DigestDifference?> _compare() async {
    final local = await _store.localDigest();
    if (local.exclude.length > SyncApi.maxExcluded) return null;
    final server = await _api.digest(exclude: local.exclude);
    if (server.feedVersion > local.cursor) return null;
    return compareDigests(
      local.digest,
      server,
      kinds: [for (final e in SyncEntity.values) e.wire],
    );
  }
}
