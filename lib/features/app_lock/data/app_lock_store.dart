import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where the app lock keeps its settings: platform secure storage, next to
/// the database key (ADR-036). They belong to this device, so they are not
/// in the database: a backup never carries a PIN to another device, and a
/// restore never changes or removes the lock.
abstract interface class AppLockStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Keys of the app lock's stored values.
abstract final class AppLockKeys {
  /// The PIN's hash (PinHash). Present exactly when the lock is on.
  static const pin = 'centsy.lock.pin.v1';

  /// "true" to offer fingerprint, face or Windows Hello.
  static const biometrics = 'centsy.lock.biometrics';

  /// "true" when the device's own screen lock may confirm the user after
  /// a forgotten PIN (it had one when the PIN was set).
  static const deviceRecovery = 'centsy.lock.device_recovery';

  /// AutoLock name: how long the app may be away before it locks.
  static const autoLock = 'centsy.lock.auto';

  /// Wrong PINs in a row (survives restarting the app).
  static const failures = 'centsy.lock.failures';

  /// Epoch milliseconds before which no PIN is checked.
  static const waitUntil = 'centsy.lock.wait_until';

  static const all = [
    pin,
    biometrics,
    deviceRecovery,
    autoLock,
    failures,
    waitUntil,
  ];
}

/// [AppLockStore] in platform secure storage: Android Keystore-backed
/// encryption, Windows Credential Manager.
final class SecureAppLockStore implements AppLockStore {
  const SecureAppLockStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
