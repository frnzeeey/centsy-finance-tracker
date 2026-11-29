import '../../../core/logging/problem_log.dart';
import '../../cloud_backup/data/cloud_backup_api.dart';
import '../../cloud_backup/data/cloud_backup_key_store.dart';
import '../../sync/application/sync_service.dart';
import '../data/account_deletion_api.dart';
import 'auth_service.dart';

/// Deleting the signed-in account (M5.7, ADR-052,
/// ACCOUNT_AND_AUTHENTICATION §6): everything the server holds for it, at
/// once, then the account is forgotten on this device. The data on this
/// device stays.
class AccountDeletionService {
  AccountDeletionService({
    required this._auth,
    required this._api,
    required this._backups,
    required this._sync,
    required this._keys,
  });

  final AuthService _auth;
  final AccountDeletionApi _api;
  final CloudBackupApi _backups;
  final SyncService _sync;

  /// Where the cloud backup passphrase is kept.
  final CloudBackupKeyStore _keys;

  /// How many times the backups are deleted and the account asked to be
  /// deleted, when a backup arrives in between (another device's daily
  /// backup).
  static const attempts = 3;

  /// Deletes the account:
  ///
  /// 1. its cloud backups, through Storage with the user's own token (the
  ///    server cannot delete them by itself);
  /// 2. the account and its sync data (`delete_account()`, which refuses
  ///    while a backup remains: then 1 and 2 are tried again);
  /// 3. on this device: sync is unlinked from it (the data stays, as if
  ///    never synced), its cloud backup passphrase is forgotten, and the
  ///    device is signed out.
  ///
  /// Throws [AccountDeletionFailure] when 1 or 2 fails; the account then
  /// still exists (some of its backups may be gone) and nothing on this
  /// device changed. Step 3 never fails: the account is already gone.
  Future<void> deleteAccount() async {
    final user = _auth.account?.userId;
    if (user == null) {
      throw const AccountDeletionFailure(AccountDeletionProblem.signedOut);
    }
    for (var attempt = 1; ; attempt++) {
      await _deleteBackups();
      try {
        await _api.deleteAccount();
        break;
      } on AccountDeletionFailure catch (e) {
        if (e.problem != AccountDeletionProblem.backupsRemain ||
            attempt == attempts) {
          rethrow;
        }
      }
    }
    await _forget(user);
  }

  Future<void> _deleteBackups() async {
    try {
      final names = [for (final e in await _backups.list()) e.name];
      await _backups.delete(names);
    } on CloudBackupFailure catch (e) {
      throw AccountDeletionFailure(switch (e.problem) {
        CloudBackupProblem.offline => AccountDeletionProblem.offline,
        CloudBackupProblem.signedOut => AccountDeletionProblem.signedOut,
        _ => AccountDeletionProblem.server,
      }, 'backups: ${e.problem.name}');
    }
  }

  /// Forgets [user] on this device. Each step on its own: one that fails
  /// (logged) does not keep the device signed in to a deleted account.
  Future<void> _forget(String user) async {
    try {
      await _sync.unlink(onlyFrom: user);
    } on Object catch (e, s) {
      // The device stays linked; Settings → Account offers to stop
      // syncing with that account.
      logProblem('Account deletion: sync not unlinked', e, s);
    }
    try {
      if ((await _keys.read())?.userId == user) await _keys.clear();
    } on Object catch (e) {
      logProblem('Account deletion: cloud backup passphrase kept', e);
    }
    await _auth.signOut();
  }
}
