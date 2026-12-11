import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart' show Clock, SystemClock;
import 'package:path/path.dart' as p;

import '../../../core/database/centsy_database.dart';
import '../../../core/logging/problem_log.dart';
import '../../backup/application/backup_service.dart';
import '../../backup/data/backup_format.dart';
import '../../entitlements/entitlement_service.dart';
import '../data/cloud_backup_api.dart';
import '../data/cloud_backup_key_store.dart';
import '../data/cloud_backup_retention.dart';

/// A backup that reached the account, and how many old ones were removed
/// (before the upload to make room, and after it).
typedef CloudBackupResult = ({CloudBackupEntry entry, int pruned});

/// Cloud backup (M5.6, ADR-051, CLOUD_SYNC_ARCHITECTURE §9): the same
/// checked, passphrase-encrypted `.centsy` file as a local backup
/// (ADR-033), kept in the signed-in account.
///
/// * [turnOn] keeps the passphrase on this device so backups can run by
///   themselves; [turnOff] forgets it (the backups stay in the account).
/// * [backUp] makes a backup, deletes old ones that would leave no room
///   for it on the server (never the newest), uploads it, confirms the
///   server has it, then deletes what [CloudBackupRetention] does not keep.
/// * [stageRestore] downloads one and stages it like a local restore:
///   the caller commits it with [BackupService.commit] and reopens.
///
/// Nothing leaves the device unencrypted: there is no cloud backup
/// without a passphrase. Separate from sync (which is not needed for it).
class CloudBackupService {
  CloudBackupService({
    required this._backups,
    required this._api,
    required this._keys,
    required this._currentUserId,
    required this._databaseFile,
    this._clock = const SystemClock(),
    this.entitlements = const EntitlementService(),
  });

  /// Whether the plan includes making cloud backups (Feature.cloudBackup,
  /// M6.1): [turnOn] and [backUp] need it; listing and restoring the
  /// account's backups never do, as they are the user's own data.
  final EntitlementService entitlements;

  final BackupService _backups;
  final CloudBackupApi _api;
  final CloudBackupKeyStore _keys;
  final String? Function() _currentUserId;
  final File _databaseFile;
  final Clock _clock;

  Directory get _workDir =>
      Directory(p.join(_databaseFile.parent.path, 'cloud-backup-work'));

  String _user() {
    final user = _currentUserId();
    if (user == null) {
      throw const CloudBackupFailure(CloudBackupProblem.signedOut);
    }
    return user;
  }

  void _checkPlan() {
    if (!entitlements.allows(Feature.cloudBackup)) {
      throw const CloudBackupFailure(CloudBackupProblem.notIncluded);
    }
  }

  /// The passphrase kept for the signed-in account, or null (signed out,
  /// cloud backup off, or it was turned on with another account).
  Future<String?> _passphrase() async {
    final user = _currentUserId();
    final key = await _keys.read();
    if (user == null || key == null || key.userId != user) return null;
    return key.passphrase;
  }

  /// Whether cloud backup is on on this device for the signed-in account.
  Future<bool> isOn() async => await _passphrase() != null;

  /// Turns cloud backup on for the signed-in account with [passphrase]
  /// (at least [BackupService.minPassphraseLength] characters), kept in
  /// this device's secure storage. Makes no backup by itself. Refuses with
  /// [CloudBackupProblem.notIncluded] when the plan has no cloud backup.
  Future<void> turnOn(String passphrase) async {
    _checkPlan();
    if (passphrase.length < BackupService.minPassphraseLength) {
      throw ArgumentError.value('(hidden)', 'passphrase', 'too short');
    }
    await _keys.write((userId: _user(), passphrase: passphrase));
  }

  /// Forgets the passphrase: no more backups from this device. The ones in
  /// the account stay and can still be restored with the passphrase.
  Future<void> turnOff() => _keys.clear();

  /// The account's backups, newest first.
  Future<List<CloudBackupEntry>> list() {
    _user();
    return _api.list();
  }

  /// Backs up [db] to the account: the full data check (problems stop it
  /// with [BackupLedgerIssuesException] unless [allowLedgerIssues]), a
  /// local backup encrypted with the kept passphrase and read back, old
  /// backups deleted when the account has no room for it
  /// ([CloudBackupRetention.toMakeRoom]), the upload, a listing that shows
  /// it arrived whole, then old backups are deleted. Deleting after the
  /// upload is best effort: the new backup is already safe.
  ///
  /// Throws [CloudBackupFailure] (with [CloudBackupProblem.notSetUp] when
  /// cloud backup is off), [CloudBackupProblem.notIncluded] when the plan
  /// has no cloud backup or a [BackupException].
  Future<CloudBackupResult> backUp(
    CentsyDatabase db, {
    bool allowLedgerIssues = false,
  }) async {
    _checkPlan();
    _user();
    final passphrase = await _passphrase();
    if (passphrase == null) {
      throw const CloudBackupFailure(CloudBackupProblem.notSetUp);
    }
    final now = DateTime.fromMillisecondsSinceEpoch(
      _clock.nowMillis(),
      isUtc: true,
    );
    final name = CloudBackupNames.forTime(now);
    final work = _fresh(_workDir);
    try {
      final file = File(p.join(work.path, name));
      await _backups.create(
        db,
        file,
        passphrase: passphrase,
        allowLedgerIssues: allowLedgerIssues,
      );
      final bytes = await file.length();
      if (bytes > CloudBackupApi.maxBytes) {
        throw const CloudBackupFailure(CloudBackupProblem.tooLarge);
      }
      var pruned = 0;
      final crowding = CloudBackupRetention.toMakeRoom(
        await _api.list(),
        bytes,
      );
      if (crowding.isNotEmpty) {
        await _api.delete(crowding);
        pruned = crowding.length;
      }
      await _api.upload(name, file);

      final listed = await _api.list();
      final entry = listed.where((e) => e.name == name).firstOrNull;
      if (entry == null || entry.bytes != bytes) {
        throw const CloudBackupFailure(
          CloudBackupProblem.server,
          'uploaded backup not listed whole',
        );
      }
      final old = CloudBackupRetention.toDelete(listed)..remove(name);
      if (old.isNotEmpty) {
        try {
          await _api.delete(old);
          pruned += old.length;
        } on CloudBackupFailure catch (e) {
          // Tried again after the next backup.
          logProblem('Cloud backup: old backups not deleted', e);
        }
      }
      return (entry: entry, pruned: pruned);
    } finally {
      _remove(work);
    }
  }

  /// Downloads [entry] and stages it like a local restore (every check of
  /// [BackupService.stage]; the current database is not touched). Without
  /// a [passphrase] the kept one is tried, so a wrong or missing one
  /// throws [BackupWrongPassphraseException] or
  /// [BackupPassphraseRequiredException]: ask the user and call again.
  Future<StagedRestore> stageRestore(
    CloudBackupEntry entry, {
    String? passphrase,
  }) async {
    _user();
    final secret = passphrase ?? await _passphrase();
    final work = _fresh(_workDir);
    try {
      final file = File(p.join(work.path, entry.name));
      await _api.download(
        entry.name,
        file,
        maxBytes: BackupFormat.maxBackupBytes < CloudBackupApi.maxBytes
            ? BackupFormat.maxBackupBytes
            : CloudBackupApi.maxBytes,
      );
      return await _backups.stage(file, passphrase: secret);
    } finally {
      _remove(work);
    }
  }

  static Directory _fresh(Directory dir) {
    _remove(dir);
    return dir..createSync(recursive: true);
  }

  static void _remove(Directory dir) {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  }
}
