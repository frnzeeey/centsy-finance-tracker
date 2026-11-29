import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/data_providers.dart';
import '../../../core/logging/problem_log.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/application/auth_service.dart';
import '../data/entitlement_api.dart';
import '../data/entitlement_store.dart';
import '../data/entitlement_token.dart';
import '../entitlement_service.dart';
import 'plan_service.dart';

/// The public keys this build trusts tokens from (ADR-056). Tests
/// override it with their own key.
final entitlementKeysProvider = Provider<EntitlementKeys>(
  (ref) => EntitlementKeys.fromEnvironment(),
);

/// Where the last token is kept. Tests override it with
/// [MemoryEntitlementStore].
final entitlementStoreProvider = Provider<EntitlementStore>(
  (ref) => const SecureEntitlementStore(),
);

/// The verification server, or null when the build has no backend
/// (ADR-043). Tests override it with a fake.
final entitlementApiProvider = Provider<EntitlementApi?>((ref) {
  final config = ref.watch(backendConfigProvider);
  final auth = ref.watch(authServiceProvider);
  if (config == null || auth == null) return null;
  final api = SupabaseEntitlementApi(config, () => entitlementToken(auth));
  ref.onDispose(api.close);
  return api;
});

/// [auth]'s access token, its failures as plan problems: a refresh that
/// could not reach the server is offline, not a sign-out.
Future<String> entitlementToken(AuthService auth) async {
  try {
    return await auth.accessToken();
  } on AuthFailure catch (e) {
    throw EntitlementFailure(switch (e.problem) {
      AuthProblem.offline => EntitlementProblem.offline,
      AuthProblem.sessionEnded => EntitlementProblem.signedOut,
      _ => EntitlementProblem.server,
    }, 'token: ${e.problem.name}');
  }
}

final planServiceProvider = Provider<PlanService>((ref) {
  final auth = ref.watch(authServiceProvider);
  return PlanService(
    store: ref.watch(entitlementStoreProvider),
    keys: ref.watch(entitlementKeysProvider),
    currentUserId: () => auth?.account?.userId,
    api: ref.watch(entitlementApiProvider),
  );
});

/// The signed-in account's plan as this device knows it.
@immutable
final class PlanState {
  const PlanState({this.grant, this.checking = false, this.problem});

  /// The last verified token for the signed-in account; null when signed
  /// out or never checked.
  final EntitlementGrant? grant;

  /// Asking the server now.
  final bool checking;

  /// Why the last check failed (cleared by the next one). The plan stays
  /// as it was.
  final EntitlementProblem? problem;

  Tier tierAt(DateTime now) => grant?.tierAt(now) ?? Tier.free;
}

/// Keeps [PlanState] for the signed-in account (ADR-056).
///
/// It reads the kept token when someone is signed in (at start and after
/// signing in), without going online. It asks the server by itself only
/// when nothing is kept for the account yet, or when a paid plan's token
/// is due again (a day after it was made), so a signed-in Free app that
/// isn't syncing still makes no regular network calls (ADR-043). [check]
/// asks on demand (the Plan card), and [checkIfStale] when the Account
/// screen opens (M6.4, ADR-060), so a plan bought on another device
/// arrives without a tap.
class PlanController extends Notifier<PlanState> {
  /// How old the last check may be before opening Account asks again,
  /// unless this device already has Pro (ADR-060).
  static const staleAfter = Duration(hours: 1);

  Future<void>? _checking;
  Future<void>? _loading;
  DateTime? _lastAsked;

  @override
  PlanState build() {
    final user = ref.watch(
      signedInAccountProvider.select((a) => a.value?.userId),
    );
    final service = ref.watch(planServiceProvider);
    _checking = null;
    _loading = null;
    _lastAsked = null;
    if (user == null) return const PlanState();
    unawaited(_loading = _load(service));
    return const PlanState();
  }

  DateTime get _now => DateTime.fromMillisecondsSinceEpoch(
    ref.read(clockProvider).nowMillis(),
    isUtc: true,
  );

  Future<void> _load(PlanService service) async {
    final grant = await service.cached();
    if (!ref.mounted) return;
    if (grant != null) state = PlanState(grant: grant);
    final due = grant == null || (grant.paid && grant.refreshDue(_now));
    if (service.canCheck && due) await check();
  }

  /// Asks the server for the plan. Never throws: a failure is kept in
  /// [PlanState.problem] and the plan stays as it was.
  Future<void> check() => _checking ??= _check().whenComplete(() {
    _checking = null;
  });

  /// The Account screen opened (M6.4, ADR-060): asks the server when the
  /// last check, answered or not, is [staleAfter] old and this device
  /// doesn't already have Pro, or when a paid plan is due again. This is
  /// how Pro bought on Android reaches Windows (no store there) without a
  /// tap. It goes online only because the person opened the screen, so an
  /// idle app still makes no calls (ADR-043). Never throws.
  Future<void> checkIfStale() async {
    final loading = _loading;
    if (loading == null) return; // Signed out.
    await loading;
    if (!ref.mounted || !identical(loading, _loading)) return;
    if (!ref.read(planServiceProvider).canCheck) return;
    final now = _now;
    final grant = state.grant;
    final asked = [
      ?grant?.issuedAt,
      ?_lastAsked,
    ].fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    final stale =
        asked == null ||
        (state.tierAt(now) != Tier.pro && !now.isBefore(asked.add(staleAfter)));
    final due = grant != null && grant.paid && grant.refreshDue(now);
    if (stale || due) await check();
  }

  Future<void> _check() async {
    final service = ref.read(planServiceProvider);
    _lastAsked = _now;
    state = PlanState(grant: state.grant, checking: true);
    try {
      final grant = await service.check();
      if (ref.mounted) state = PlanState(grant: grant);
    } on EntitlementFailure catch (e) {
      logProblem('Plan check failed', e);
      if (ref.mounted) {
        state = PlanState(grant: state.grant, problem: e.problem);
      }
    }
  }
}

final planControllerProvider = NotifierProvider<PlanController, PlanState>(
  PlanController.new,
);

/// The plan in effect now: the verified token's best plan still trusted,
/// Free otherwise. Read again when the plan state changes.
final planTierProvider = Provider<Tier>((ref) {
  final state = ref.watch(planControllerProvider);
  return state.tierAt(
    DateTime.fromMillisecondsSinceEpoch(
      ref.watch(clockProvider).nowMillis(),
      isUtc: true,
    ),
  );
});
