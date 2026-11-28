import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:path/path.dart' as p;

import '../../../core/database/centsy_database.dart';
import '../../../core/database/database_key_store.dart';
import '../../backup/application/backup_service.dart';
import '../../entitlements/entitlement_service.dart';
import '../../ledger/application/ledger_integrity_service.dart';
import '../data/migration_builder.dart';
import '../data/sync_api.dart';
import '../data/sync_store.dart';

/// This device's data failed the full data check, so it is not merged
/// into the account (ACCOUNT_AND_AUTHENTICATION §3 step 3). Nothing
/// changed; [report] says what was found.
final class MigrationBlockedException implements Exception {
  const MigrationBlockedException(this.report);
  final IntegrityReport report;
  @override
  String toString() => 'MigrationBlockedException($report)';
}

/// A new database built and checked beside the current one, waiting to
/// replace it ([GuestMigrationService.commit]) or be thrown away.
final class StagedMigration {
  const StagedMigration._(this.file, this.merge, this.pulled);

  final File file;

  /// What "Merge both" copied; null for "Use cloud data on this device".
  final MergeSummary? merge;

  /// How the account's records were written.
  final ApplyReport pulled;
}

/// Joining an account that already holds another device's data
/// (ACCOUNT_AND_AUTHENTICATION §3–4, M5.5, ADR-050). The user chooses;
/// nothing is silent:
///
/// * **Merge both** ([stageMerge]): this device's records move into the
///   account's profile beside the account's; the matches of [plan] the
///   user ticked (and the automatic ones) are combined.
/// * **Use cloud data on this device** ([stageCloudCopy]): this device
///   continues with the account's data only.
/// * **Keep this device local only**: nothing is called; sync stays off.
///
/// Both build a new database beside the current one, which is only read,
/// and check it (balances, counts, the full data check). [commit] then
/// marks it ready like a restore: the next open swaps it in and keeps the
/// replaced database under `backups/` (BackupService.applyPendingRestore).
/// A failure at any step leaves this device as it was.
class GuestMigrationService {
  GuestMigrationService({
    required this._db,
    required this._api,
    required this.currentUserId,
    required this.databaseFile,
    required this._keyStore,
    required this._clock,
    required this._ids,
    this.entitlements = const EntitlementService(),
    Future<CentsyDatabase> Function(File, DatabaseKeyStore)? open,
  }) : _open = open ?? CentsyDatabase.open;

  /// Joining an account is turning sync on: the plan must include it
  /// (Feature.cloudSync, M6.1), checked before anything is read.
  final EntitlementService entitlements;

  final CentsyDatabase _db;
  final SyncApi _api;
  final DatabaseKeyStore _keyStore;
  final Clock _clock;
  final IdGenerator _ids;
  final Future<CentsyDatabase> Function(File, DatabaseKeyStore) _open;

  /// The signed-in account's id, or null when signed out.
  final String? Function() currentUserId;

  /// This device's database file (`centsy.db`).
  final File databaseFile;

  static const _maxPages = 1000;

  Directory get _workDir =>
      Directory(p.join(databaseFile.parent.path, 'migration-work'));

  /// Reads everything the account holds (step 4). Refuses with
  /// [SyncProblem.notIncluded] when the plan has no sync.
  Future<CloudLook> look() async {
    if (!entitlements.allows(Feature.cloudSync)) {
      throw const SyncFailure(SyncProblem.notIncluded);
    }
    _requireUser();
    final records = <RemoteRecord>[];
    var since = 0;
    for (var page = 0; page < _maxPages; page++) {
      final pulled = await _api.pull(since: since, pageSize: 1000);
      records.addAll(pulled.records);
      since = pulled.nextCursor;
      if (!pulled.hasMore) break;
    }
    final profiles = {
      for (final r in records)
        if (r.entity == SyncEntity.profile.wire && !r.deleted) r.id,
    };
    if (profiles.length > 1) {
      throw const SyncFailure(SyncProblem.server, 'several profiles');
    }
    return CloudLook(
      records: records,
      cursor: since,
      profileId: profiles.firstOrNull,
    );
  }

  /// What "Merge both" can combine between [localProfileId] and [look].
  Future<MergePlan> plan(CloudLook look, String localProfileId) =>
      MigrationBuilder.plan(_db, look, localProfileId);

  /// Builds "Merge both": the account's data with this device's added.
  /// Runs the full data check here first ([MigrationBlockedException]).
  Future<StagedMigration> stageMerge(
    CloudLook look,
    MergePlan plan, {
    Set<String> chosen = const {},
  }) async {
    final report = await LedgerIntegrityService(_db).check();
    if (!report.isHealthy) throw MigrationBlockedException(report);
    return _stage(look, (b) => b.addLocal(plan, chosen: chosen));
  }

  /// Builds "Use cloud data on this device": the account's data only,
  /// with this device's device settings.
  Future<StagedMigration> stageCloudCopy(CloudLook look) => _stage(look, null);

  Future<StagedMigration> _stage(
    CloudLook look,
    Future<MergeSummary> Function(MigrationBuilder)? add,
  ) async {
    final user = _requireUser();
    final linked = await SyncStore(_db, clock: _clock, ids: _ids).linkedUser();
    if (linked != null && linked != user) {
      throw const SyncFailure(SyncProblem.otherAccount);
    }
    if (look.profileId == null) throw StateError('The account has no profile');
    final key = await _keyStore.readKey();
    if (key == null) throw StateError('No database key');

    final dir = _fresh(_workDir);
    try {
      final file = File(p.join(dir.path, 'centsy.db'));
      final target = await _open(file, _FixedKeyStore(key));
      final ApplyReport pulled;
      MergeSummary? merge;
      try {
        final builder = MigrationBuilder(
          source: _db,
          target: target,
          clock: _clock,
          ids: _ids,
        );
        pulled = await builder.fillFromCloud(look, user);
        if (add != null) {
          merge = await add(builder);
        } else {
          await MigrationBuilder.requireHealthy(target);
        }
      } finally {
        await target.close();
      }
      return StagedMigration._(file, merge, pulled);
    } catch (_) {
      _remove(dir);
      rethrow;
    }
  }

  /// Marks [staged] ready: the next open swaps it in and keeps this
  /// device's current database under `backups/`. Reopen the database
  /// right after (DatabaseReopening.reopen).
  Future<void> commit(StagedMigration staged) async {
    await staged.file.rename(
      BackupService.pendingRestoreFile(databaseFile).path,
    );
    _remove(_workDir);
  }

  /// Throws away a staged database the user did not confirm.
  void discard() => _remove(_workDir);

  String _requireUser() {
    final user = currentUserId();
    if (user == null) throw const SyncFailure(SyncProblem.signedOut);
    return user;
  }

  static Directory _fresh(Directory dir) {
    _remove(dir);
    return dir..createSync(recursive: true);
  }

  static void _remove(Directory dir) {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}

class _FixedKeyStore implements DatabaseKeyStore {
  _FixedKeyStore(this._key);
  final String _key;
  @override
  Future<String?> readKey() async => _key;
  @override
  Future<void> writeKey(String hexKey) =>
      throw StateError('the staged key is fixed');
}
