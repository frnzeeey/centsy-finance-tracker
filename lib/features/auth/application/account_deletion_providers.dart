import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../cloud_backup/application/cloud_backup_providers.dart';
import '../../sync/application/sync_providers.dart';
import '../data/account_deletion_api.dart';
import 'account_deletion_service.dart';
import 'auth_providers.dart';
import 'auth_service.dart';

/// The server's side of deleting the account, or null when the build has
/// no backend (ADR-043). Tests override it with a fake.
final accountDeletionApiProvider = Provider<AccountDeletionApi?>((ref) {
  final config = ref.watch(backendConfigProvider);
  final auth = ref.watch(authServiceProvider);
  if (config == null || auth == null) return null;
  final api = SupabaseAccountDeletionApi(
    config,
    () => accountDeletionToken(auth),
  );
  ref.onDispose(api.close);
  return api;
});

/// [auth]'s access token, its failures as account deletion problems: a
/// refresh that could not reach the server is offline, not a sign-out.
Future<String> accountDeletionToken(AuthService auth) async {
  try {
    return await auth.accessToken();
  } on AuthFailure catch (e) {
    throw AccountDeletionFailure(switch (e.problem) {
      AuthProblem.offline => AccountDeletionProblem.offline,
      AuthProblem.sessionEnded => AccountDeletionProblem.signedOut,
      _ => AccountDeletionProblem.server,
    }, 'token: ${e.problem.name}');
  }
}

/// Deleting the account, or null when the build has no backend. Only read
/// below the startup gate.
final accountDeletionServiceProvider = Provider<AccountDeletionService?>((ref) {
  final auth = ref.watch(authServiceProvider);
  final api = ref.watch(accountDeletionApiProvider);
  final backups = ref.watch(cloudBackupApiProvider);
  final sync = ref.watch(syncServiceProvider);
  if (auth == null || api == null || backups == null || sync == null) {
    return null;
  }
  return AccountDeletionService(
    auth: auth,
    api: api,
    backups: backups,
    sync: sync,
    keys: ref.watch(cloudBackupKeyStoreProvider),
  );
});
