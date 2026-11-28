import '../data/entitlement_api.dart';
import '../data/entitlement_store.dart';
import '../data/entitlement_token.dart';

/// The signed-in account's plan, from the verification server (ADR-056):
/// the kept token, verified again on every read, and asking for a new one.
///
/// A token counts only for the account it was made for, and only when it
/// carries a valid signature from a key the build trusts. The plan never
/// comes from anything else, so an edited cache or a patched answer gets
/// Free at best.
final class PlanService {
  PlanService({
    required this._store,
    required this._keys,
    required this._currentUserId,
    this._api,
  });

  final EntitlementStore _store;
  final EntitlementKeys _keys;
  final String? Function() _currentUserId;
  final EntitlementApi? _api;

  /// Whether the plan can be asked for (the build has a backend).
  bool get canCheck => _api != null;

  /// The kept token's plan for the signed-in account, or null: signed out,
  /// nothing kept, kept for another account, or no longer trusted (a key
  /// this build dropped). Never goes online.
  Future<EntitlementGrant?> cached() async {
    final user = _currentUserId();
    if (user == null) return null;
    final CachedEntitlement? kept;
    try {
      kept = await _store.read();
    } on Object {
      return null; // Unreadable storage counts as nothing kept.
    }
    if (kept == null || kept.userId != user) return null;
    try {
      return await verifyEntitlementToken(kept.token, _keys, userId: user);
    } on TokenRejected {
      return null;
    }
  }

  /// Asks the server for the signed-in account's plan, verifies the answer
  /// and keeps it. Throws [EntitlementFailure]; nothing kept changes then.
  Future<EntitlementGrant> check() async {
    final api = _api;
    final user = _currentUserId();
    if (api == null || user == null) {
      throw const EntitlementFailure(EntitlementProblem.signedOut);
    }
    final token = await api.fetchToken();
    final EntitlementGrant grant;
    try {
      grant = await verifyEntitlementToken(token, _keys, userId: user);
    } on TokenRejected catch (e) {
      throw EntitlementFailure(EntitlementProblem.untrusted, e.problem.name);
    }
    // Signed out or switched accounts while asking: not this account's.
    if (_currentUserId() != user) {
      throw const EntitlementFailure(EntitlementProblem.signedOut, 'changed');
    }
    await _store.write((userId: user, token: token));
    return grant;
  }
}
