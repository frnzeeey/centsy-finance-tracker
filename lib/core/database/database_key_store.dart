import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Stores the local database encryption key.
///
/// The key is 32 random bytes, hex-encoded (64 chars). It never leaves the
/// device, is never logged, and is never included in backups (backups are
/// re-encrypted with a user passphrase; see SECURITY_REQUIREMENTS.md §4).
abstract interface class DatabaseKeyStore {
  Future<String?> readKey();
  Future<void> writeKey(String hexKey);
}

/// Platform secure storage: Android Keystore-backed encryption, Windows
/// AES-GCM with the key held in Credential Manager.
final class SecureStorageDatabaseKeyStore implements DatabaseKeyStore {
  SecureStorageDatabaseKeyStore({
    FlutterSecureStorage? storage,
    this.keyName = defaultKeyName,
  }) : _storage = storage ?? const FlutterSecureStorage();

  static const defaultKeyName = 'centsy.db.key.v1';

  final FlutterSecureStorage _storage;

  /// Secure-storage entry name; overridable so tests never touch the real key.
  final String keyName;

  @override
  Future<String?> readKey() => _storage.read(key: keyName);

  @override
  Future<void> writeKey(String hexKey) =>
      _storage.write(key: keyName, value: hexKey);
}

/// Generates a 256-bit key from a cryptographically secure RNG.
String generateDatabaseKey([Random? random]) {
  final rng = random ?? Random.secure();
  final buf = StringBuffer();
  for (var i = 0; i < 32; i++) {
    buf.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buf.toString();
}

final _hexKeyPattern = RegExp(r'^[0-9a-f]{64}$');

/// Whether [key] has the expected format (64 lowercase hex chars).
bool isValidDatabaseKey(String key) => _hexKeyPattern.hasMatch(key);
