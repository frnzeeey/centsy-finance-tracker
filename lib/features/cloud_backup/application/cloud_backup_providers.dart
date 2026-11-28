import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/application/auth_service.dart';
import '../../settings/data/settings_repository.dart';
import '../data/cloud_backup_api.dart';
import '../data/cloud_backup_key_store.dart';
import 'cloud_backup_controller.dart';
import 'cloud_backup_service.dart';

/// Where the cloud backup passphrase is kept. Tests override it with
/// [MemoryCloudBackupKeyStore].
final cloudBackupKeyStoreProvider = Provider<CloudBackupKeyStore>(
  (ref) => const SecureCloudBackupKeyStore(),
);

/// The account's backups on the server, or null when the build has no
/// backend (ADR-043). Tests override it with a fake.
final cloudBackupApiProvider = Provider<CloudBackupApi?>((ref) {
  final config = ref.watch(backendConfigProvider);
  final auth = ref.watch(authServiceProvider);
  if (config == null || auth == null) return null;
  final api = SupabaseCloudBackupApi(
    config,
    () => cloudBackupToken(auth),
    () => auth.account?.userId,
  );
  ref.onDispose(api.close);
  return api;
});

/// [auth]'s access token, its failures as cloud backup problems: a refresh
/// that could not reach the server is offline, not a sign-out.
Future<String> cloudBackupToken(AuthService auth) async {
  try {
    return await auth.accessToken();
  } on AuthFailure catch (e) {
    throw CloudBackupFailure(switch (e.problem) {
      AuthProblem.offline => CloudBackupProblem.offline,
      AuthProblem.sessionEnded => CloudBackupProblem.signedOut,
      _ => CloudBackupProblem.server,
    }, 'token: ${e.problem.name}');
  }
}

/// Cloud backup, or null when the build has no backend. Only read below
/// the startup gate.
final cloudBackupServiceProvider = Provider<CloudBackupService?>((ref) {
  final api = ref.watch(cloudBackupApiProvider);
  final auth = ref.watch(authServiceProvider);
  if (api == null || auth == null) return null;
  return CloudBackupService(
    backups: ref.watch(backupServiceProvider),
    api: api,
    keys: ref.watch(cloudBackupKeyStoreProvider),
    currentUserId: () => auth.account?.userId,
    databaseFile: ref.watch(databaseFileProvider).requireValue,
    clock: ref.watch(clockProvider),
    entitlements: ref.watch(entitlementServiceProvider),
  );
});

/// Cloud backup on this device for the signed-in account: whether it is
/// on and when this device last backed up to that account (Unix ms).
typedef CloudBackupStatus = ({bool on, int? lastAt});

/// [CloudBackupStatus] (local, never online), or null without a backend.
final cloudBackupStatusProvider = FutureProvider<CloudBackupStatus?>((
  ref,
) async {
  final service = ref.watch(cloudBackupServiceProvider);
  final user = ref.watch(
    signedInAccountProvider.select((a) => a.value?.userId),
  );
  if (service == null) return null;
  final last = parseCloudBackupLast(
    await SettingsRepository(
      ref.watch(dbProvider),
      clock: ref.watch(clockProvider),
    ).read(SettingKeys.cloudBackupLast),
  );
  return (
    on: await service.isOn(),
    lastAt: last != null && last.userId == user ? last.at : null,
  );
});

/// The signed-in account's backups, newest first (online). Fetched again
/// whenever Settings → Account opens.
final cloudBackupListProvider =
    FutureProvider.autoDispose<List<CloudBackupEntry>>((ref) async {
      final service = ref.watch(cloudBackupServiceProvider);
      ref.watch(signedInAccountProvider.select((a) => a.value?.userId));
      if (service == null) return const [];
      return service.list();
    });

/// Back up now, the daily backup, turning on and off.
final cloudBackupControllerProvider =
    NotifierProvider<CloudBackupController, CloudBackupActivity>(
      CloudBackupController.new,
    );
