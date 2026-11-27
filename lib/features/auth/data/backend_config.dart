import 'package:flutter/foundation.dart';

/// Where the optional cloud backend is (Phase 5, ADR-011 Supabase, ADR-043).
///
/// It comes from build settings, never from the code or git:
///
/// ```text
/// flutter run --dart-define=CENTSY_SUPABASE_URL=http://127.0.0.1:54321 \
///             --dart-define=CENTSY_SUPABASE_ANON_KEY=<anon key>
/// ```
///
/// Without them [fromEnvironment] is null and the app has no account
/// features at all: it never makes a network call (guest mode,
/// ACCOUNT_AND_AUTHENTICATION §1).
///
/// The anon key is public by design (RLS protects the data, CLOUD_SYNC
/// §7); the service-role key never goes into the app.
@immutable
final class BackendConfig {
  const BackendConfig._(this.url, this.anonKey);

  /// The project's base address, without a trailing slash.
  final Uri url;
  final String anonKey;

  /// Supabase Auth (GoTrue) under [url].
  String get authUrl => '$url/auth/v1';

  /// The build's backend, or null when none was set or it is not valid.
  static BackendConfig? fromEnvironment() => parse(
    url: const String.fromEnvironment('CENTSY_SUPABASE_URL'),
    anonKey: const String.fromEnvironment('CENTSY_SUPABASE_ANON_KEY'),
    allowLocalHttp: !kReleaseMode,
  );

  /// [url] and [anonKey] as a config, or null when either is missing or
  /// [url] is not an `https` address. Plain `http` is accepted only for
  /// this computer or the Android emulator's view of it (a local Supabase
  /// in Docker) and only when [allowLocalHttp]: a release build never
  /// signs in over an unencrypted connection.
  static BackendConfig? parse({
    required String url,
    required String anonKey,
    bool allowLocalHttp = false,
  }) {
    final key = anonKey.trim();
    final uri = Uri.tryParse(url.trim());
    if (key.isEmpty || uri == null || uri.host.isEmpty) return null;
    if (uri.hasQuery || uri.hasFragment || uri.userInfo.isNotEmpty) {
      return null;
    }
    final secure = uri.scheme == 'https';
    final local =
        uri.scheme == 'http' &&
        allowLocalHttp &&
        _localHosts.contains(uri.host);
    if (!secure && !local) return null;
    final text = uri.toString();
    final base = text.endsWith('/') ? text.substring(0, text.length - 1) : text;
    return BackendConfig._(Uri.parse(base), key);
  }

  /// This computer, and the host as the Android emulator sees it.
  static const _localHosts = {'localhost', '127.0.0.1', '10.0.2.2'};

  @override
  bool operator ==(Object other) =>
      other is BackendConfig && other.url == url && other.anonKey == anonKey;

  @override
  int get hashCode => Object.hash(url, anonKey);

  /// Never prints the key.
  @override
  String toString() => 'BackendConfig($url)';
}
