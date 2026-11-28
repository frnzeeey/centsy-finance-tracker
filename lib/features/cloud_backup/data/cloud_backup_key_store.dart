import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The cloud backup passphrase kept on this device, with the account it
/// belongs to.
typedef CloudBackupKey = ({String userId, String passphrase});

/// Where the cloud backup passphrase is kept so backups can run by
/// themselves (ADR-051): platform secure storage, like the database key,
/// the app lock and the sign-in (ADR-036). Never in the database, so a
/// backup never carries its own passphrase, and never sent anywhere.
abstract interface class CloudBackupKeyStore {
  /// The kept passphrase, or null when cloud backup is off on this device
  /// (or only part of it is there).
  Future<CloudBackupKey?> read();
  Future<void> write(CloudBackupKey key);
  Future<void> clear();
}

/// Keys of the stored values.
abstract final class CloudBackupKeys {
  static const userId = 'centsy.cloud_backup.user_id';
  static const passphrase = 'centsy.cloud_backup.passphrase';

  static const all = [userId, passphrase];
}

/// [CloudBackupKeyStore] in platform secure storage: Android
/// Keystore-backed encryption, Windows Credential Manager (DPAPI).
final class SecureCloudBackupKeyStore implements CloudBackupKeyStore {
  const SecureCloudBackupKeyStore([
    this._storage = const FlutterSecureStorage(),
  ]);

  final FlutterSecureStorage _storage;

  @override
  Future<CloudBackupKey?> read() async {
    final userId = await _storage.read(key: CloudBackupKeys.userId);
    final passphrase = await _storage.read(key: CloudBackupKeys.passphrase);
    if (userId == null || passphrase == null || passphrase.isEmpty) {
      return null;
    }
    return (userId: userId, passphrase: passphrase);
  }

  @override
  Future<void> write(CloudBackupKey key) async {
    // The passphrase last: a half-written key reads as off.
    await _storage.delete(key: CloudBackupKeys.passphrase);
    await _storage.write(key: CloudBackupKeys.userId, value: key.userId);
    await _storage.write(
      key: CloudBackupKeys.passphrase,
      value: key.passphrase,
    );
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: CloudBackupKeys.passphrase);
    await _storage.delete(key: CloudBackupKeys.userId);
  }
}

/// [CloudBackupKeyStore] in memory, for tests and previews.
final class MemoryCloudBackupKeyStore implements CloudBackupKeyStore {
  MemoryCloudBackupKeyStore([this.key]);

  CloudBackupKey? key;

  @override
  Future<CloudBackupKey?> read() async => key;

  @override
  Future<void> write(CloudBackupKey key) async => this.key = key;

  @override
  Future<void> clear() async => key = null;
}
