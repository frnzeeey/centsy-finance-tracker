import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The last entitlement token this device received, with the account it
/// was asked for.
typedef CachedEntitlement = ({String userId, String token});

/// Where the last token is kept so the plan holds offline and at start-up
/// (ADR-056): platform secure storage, like the sign-in. Not in the
/// database, so a backup never carries it to another account's device.
/// It is only a cache: every read is verified again before it counts.
abstract interface class EntitlementStore {
  Future<CachedEntitlement?> read();
  Future<void> write(CachedEntitlement entitlement);
  Future<void> clear();
}

/// Keys of the stored values.
abstract final class EntitlementStoreKeys {
  static const userId = 'centsy.entitlement.user_id';
  static const token = 'centsy.entitlement.token';
}

/// [EntitlementStore] in platform secure storage.
final class SecureEntitlementStore implements EntitlementStore {
  const SecureEntitlementStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<CachedEntitlement?> read() async {
    final userId = await _storage.read(key: EntitlementStoreKeys.userId);
    final token = await _storage.read(key: EntitlementStoreKeys.token);
    if (userId == null || token == null || token.isEmpty) return null;
    return (userId: userId, token: token);
  }

  @override
  Future<void> write(CachedEntitlement entitlement) async {
    // The token last: a half-written entry reads as none.
    await _storage.delete(key: EntitlementStoreKeys.token);
    await _storage.write(
      key: EntitlementStoreKeys.userId,
      value: entitlement.userId,
    );
    await _storage.write(
      key: EntitlementStoreKeys.token,
      value: entitlement.token,
    );
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: EntitlementStoreKeys.token);
    await _storage.delete(key: EntitlementStoreKeys.userId);
  }
}

/// [EntitlementStore] in memory, for tests and previews.
final class MemoryEntitlementStore implements EntitlementStore {
  MemoryEntitlementStore([this.entitlement]);

  CachedEntitlement? entitlement;

  @override
  Future<CachedEntitlement?> read() async => entitlement;

  @override
  Future<void> write(CachedEntitlement entitlement) async =>
      this.entitlement = entitlement;

  @override
  Future<void> clear() async => entitlement = null;
}
