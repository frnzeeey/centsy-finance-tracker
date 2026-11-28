import 'package:centsy_finance_tracker/features/auth/data/account_deletion_api.dart';

import 'fake_cloud_backup_api.dart';
import 'fake_sync_server.dart';

/// `public.delete_account()` in memory, with the server's rules
/// (supabase/migrations/20261129000000_account_deletion.sql): refused
/// while the account's backup folder holds any file (strays included),
/// otherwise the account and its sync data go at once; asked again
/// afterwards, it answers that the account was already gone.
final class FakeAccountDeletionApi implements AccountDeletionApi {
  FakeAccountDeletionApi({
    required this.userId,
    required this.backups,
    this.sync,
  });

  final String userId;
  final FakeCloudBackupApi backups;
  final FakeSyncServer? sync;

  /// Every call fails as offline.
  bool offline = false;

  /// The account is deleted but the answer is lost: the call throws
  /// offline.
  bool loseNextAnswer = false;

  /// Runs at the start of each call (e.g. another device's backup lands).
  void Function()? beforeCall;

  bool deleted = false;
  var calls = 0;

  @override
  Future<bool> deleteAccount() async {
    calls++;
    beforeCall?.call();
    if (offline) {
      throw const AccountDeletionFailure(
        AccountDeletionProblem.offline,
        'fake',
      );
    }
    if (deleted) return false;
    if (backups.files.isNotEmpty) {
      throw const AccountDeletionFailure(
        AccountDeletionProblem.backupsRemain,
        'fake',
      );
    }
    deleted = true;
    sync?.deleteUser(userId);
    if (loseNextAnswer) {
      loseNextAnswer = false;
      throw const AccountDeletionFailure(
        AccountDeletionProblem.offline,
        'answer lost',
      );
    }
    return true;
  }
}
