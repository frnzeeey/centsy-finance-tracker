import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../data/backend_config.dart';
import '../data/gotrue_auth_service.dart';
import '../data/session_store.dart';
import 'auth_service.dart';

/// The build's cloud backend, or null (no account features, ADR-043).
final backendConfigProvider = Provider<BackendConfig?>(
  (ref) => BackendConfig.fromEnvironment(),
);

final sessionStoreProvider = Provider<SessionStore>(
  (ref) => const SecureSessionStore(),
);

/// Signing in, or null when the build has no backend.
final authServiceProvider = Provider<AuthService?>((ref) {
  final config = ref.watch(backendConfigProvider);
  if (config == null) return null;
  final service = GoTrueAuthService(
    config,
    ref.watch(sessionStoreProvider),
    clock: ref.watch(clockProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});

/// The signed-in account (null when signed out or without a backend).
/// Loads the kept sign-in first, without going online.
final signedInAccountProvider = StreamProvider<SignedInAccount?>((ref) async* {
  final service = ref.watch(authServiceProvider);
  if (service == null) {
    yield null;
    return;
  }
  await service.restore();
  yield* service.watch();
});
