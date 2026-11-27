import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// What is kept between starts for a signed-in account: who it is (shown
/// without going online) and the refresh token. The access token is
/// never stored: it lives in memory only (ACCOUNT_AND_AUTHENTICATION §2).
typedef StoredSession = ({String userId, String email, String refreshToken});

/// Where the sign-in is kept. Belongs to this device, like the app lock
/// (ADR-036): never in the database, so a backup never carries a session
/// to another device and a restore never signs anyone in or out.
abstract interface class SessionStore {
  /// The kept session, or null when signed out (or only part of it is
  /// there).
  Future<StoredSession?> read();
  Future<void> write(StoredSession session);
  Future<void> clear();
}

/// Keys of the stored values.
abstract final class SessionKeys {
  static const userId = 'centsy.auth.user_id';
  static const email = 'centsy.auth.email';
  static const refreshToken = 'centsy.auth.refresh_token';

  static const all = [userId, email, refreshToken];
}

/// [SessionStore] in platform secure storage: Android Keystore-backed
/// encryption, Windows Credential Manager (DPAPI).
final class SecureSessionStore implements SessionStore {
  const SecureSessionStore([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<StoredSession?> read() async {
    final userId = await _storage.read(key: SessionKeys.userId);
    final email = await _storage.read(key: SessionKeys.email);
    final token = await _storage.read(key: SessionKeys.refreshToken);
    if (userId == null || email == null || token == null || token.isEmpty) {
      return null;
    }
    return (userId: userId, email: email, refreshToken: token);
  }

  @override
  Future<void> write(StoredSession session) async {
    // The token last: a half-written session reads as signed out.
    await _storage.write(key: SessionKeys.userId, value: session.userId);
    await _storage.write(key: SessionKeys.email, value: session.email);
    await _storage.write(
      key: SessionKeys.refreshToken,
      value: session.refreshToken,
    );
  }

  @override
  Future<void> clear() async {
    // The token first, for the same reason.
    await _storage.delete(key: SessionKeys.refreshToken);
    await _storage.delete(key: SessionKeys.userId);
    await _storage.delete(key: SessionKeys.email);
  }
}

/// [SessionStore] in memory, for tests and previews.
final class MemorySessionStore implements SessionStore {
  MemorySessionStore([this.session]);

  StoredSession? session;

  @override
  Future<StoredSession?> read() async => session;

  @override
  Future<void> write(StoredSession session) async => this.session = session;

  @override
  Future<void> clear() async => session = null;
}
