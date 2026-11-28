import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_providers.dart';
import '../../auth/application/auth_service.dart';
import '../data/billing_api.dart';
import '../data/billing_store.dart';
import 'plan_providers.dart';

/// The device's store: Google Play on Android, none elsewhere (Windows
/// buys through the account from M6.4). Tests override it with a fake.
final billingStoreProvider = Provider<BillingStore?>(
  (ref) => !kIsWeb && Platform.isAndroid ? PlayBillingStore() : null,
);

/// The purchase verification server, or null when the build has no
/// backend (ADR-043). Tests override it with a fake.
final billingApiProvider = Provider<BillingApi?>((ref) {
  final config = ref.watch(backendConfigProvider);
  final auth = ref.watch(authServiceProvider);
  if (config == null || auth == null) return null;
  final api = SupabaseBillingApi(config, () => billingToken(auth));
  ref.onDispose(api.close);
  return api;
});

/// [auth]'s access token, its failures as billing problems.
Future<String> billingToken(AuthService auth) async {
  try {
    return await auth.accessToken();
  } on AuthFailure catch (e) {
    throw BillingFailure(switch (e.problem) {
      AuthProblem.offline => BillingProblem.offline,
      AuthProblem.sessionEnded => BillingProblem.signedOut,
      _ => BillingProblem.server,
    }, 'token: ${e.problem.name}');
  }
}

/// What the Plan card says about buying or restoring.
enum PurchaseNotice {
  /// Checking a purchase with the server.
  confirming,

  /// The store is waiting for the payment; Pro starts once it is paid.
  pending,

  /// Bought and recorded; the plan was checked again.
  bought,

  /// Restore found purchases and recorded them.
  restored,

  /// The store account owns nothing Centsy sells.
  nothingToRestore,

  /// The purchase belongs to another Centsy account.
  otherAccount,

  /// The server could not be reached; the purchase is kept and confirmed
  /// later (at the next start, or Restore purchases).
  offline,

  /// The server failed; as [offline].
  failed,

  /// Play does not know the purchase.
  invalid,

  /// Signed out while confirming.
  signedOut,

  /// The user stopped the purchase.
  canceled,

  /// The store failed or refused.
  storeError,
}

@immutable
final class PurchaseState {
  const PurchaseState({
    this.available = false,
    this.products = const [],
    this.busy = false,
    this.notice,
  });

  /// The store can sell to the signed-in account.
  final bool available;

  /// What the store offers, in [StoreItem] order.
  final List<StoreProduct> products;

  /// Buying, confirming or restoring now.
  final bool busy;
  final PurchaseNotice? notice;

  PurchaseState copyWith({
    bool? busy,
    PurchaseNotice? notice,
    bool clearNotice = false,
  }) => PurchaseState(
    available: available,
    products: products,
    busy: busy ?? this.busy,
    notice: clearNotice ? null : notice ?? this.notice,
  );
}

/// Buying Pro and lifetime in the store and confirming purchases with the
/// server (M6.3, ADR-057). Only for a signed-in account (decision of
/// 2026-11-28): a purchase is made for the account's reference and
/// recorded for that account, so it follows the account.
///
/// A purchase counts only once the server has read it from the store and
/// recorded it; the plan then comes from a new signed token, as always
/// (ADR-056). The store is told the purchase was delivered only after
/// that, so one the server never confirms is refunded by Play.
///
/// At start (signed in, store available) purchases the store has not
/// finished are confirmed quietly: paid after being pending, or not
/// confirmed earlier because the server could not be reached.
class PurchaseController extends Notifier<PurchaseState> {
  final _confirming = <String>{};

  @override
  PurchaseState build() {
    final store = ref.watch(billingStoreProvider);
    final api = ref.watch(billingApiProvider);
    final user = ref.watch(
      signedInAccountProvider.select((a) => a.value?.userId),
    );
    if (store == null || api == null || user == null) {
      return const PurchaseState();
    }
    final updates = store.purchases.listen(
      (list) => list.forEach(_onUpdate),
      onError: (Object e) => debugPrint('Store updates failed: $e'),
    );
    ref.onDispose(updates.cancel);
    unawaited(_load(store));
    return const PurchaseState();
  }

  Future<void> _load(BillingStore store) async {
    final List<StoreProduct> products;
    try {
      if (!await store.isAvailable()) return;
      products = await store.products();
    } on Object catch (e) {
      debugPrint('Store unavailable: $e');
      return;
    }
    if (!ref.mounted) return;
    state = PurchaseState(available: true, products: products);
    final List<StorePurchase> owned;
    try {
      owned = await store.restore();
    } on Object catch (e) {
      debugPrint('Store purchases unreadable: $e');
      return;
    }
    for (final p in owned.where((p) => p.needsFinishing)) {
      if (!ref.mounted) return;
      final outcome = await _settle(p);
      if (outcome == PurchaseVerdict.recorded && ref.mounted) {
        state = state.copyWith(notice: PurchaseNotice.bought);
      }
    }
  }

  /// Starts buying [product] for the signed-in account. The store shows
  /// its own sheet; the outcome arrives as a store update.
  Future<void> buy(StoreProduct product) async {
    final store = ref.read(billingStoreProvider);
    final user = ref.read(signedInAccountProvider).value?.userId;
    if (store == null || user == null || state.busy) return;
    state = state.copyWith(busy: true, clearNotice: true);
    try {
      final started = await store.buy(product, accountRef: accountRef(user));
      if (!started && ref.mounted) {
        state = state.copyWith(busy: false, notice: PurchaseNotice.storeError);
      }
    } on Object catch (e) {
      debugPrint('Store purchase failed to start: $e');
      if (ref.mounted) {
        state = state.copyWith(busy: false, notice: PurchaseNotice.storeError);
      }
    }
  }

  void _onUpdate(StorePurchase p) {
    switch (p.status) {
      case StorePurchaseStatus.pending:
        state = state.copyWith(busy: false, notice: PurchaseNotice.pending);
      case StorePurchaseStatus.canceled || StorePurchaseStatus.error:
        state = state.copyWith(
          busy: false,
          notice: p.status == StorePurchaseStatus.canceled
              ? PurchaseNotice.canceled
              : PurchaseNotice.storeError,
        );
        if (p.needsFinishing) unawaited(_finish(p));
      case StorePurchaseStatus.purchased:
        unawaited(_confirm(p));
      case StorePurchaseStatus.restored:
        break; // Restore handles its own (restore()).
    }
  }

  Future<void> _confirm(StorePurchase p) async {
    state = state.copyWith(busy: true, notice: PurchaseNotice.confirming);
    final outcome = await _settle(p);
    if (!ref.mounted) return;
    state = state.copyWith(busy: false, notice: _notice(outcome, bought: true));
  }

  /// Asks the store for what the account owns and confirms each with the
  /// server (Restore purchases).
  Future<void> restore() async {
    final store = ref.read(billingStoreProvider);
    if (store == null || state.busy) return;
    state = state.copyWith(busy: true, notice: PurchaseNotice.confirming);
    List<StorePurchase> owned;
    try {
      owned = await store.restore();
    } on Object catch (e) {
      debugPrint('Restore failed: $e');
      if (ref.mounted) {
        state = state.copyWith(busy: false, notice: PurchaseNotice.storeError);
      }
      return;
    }
    final outcomes = <Object?>[];
    for (final p in owned) {
      if (!ref.mounted) return;
      outcomes.add(await _settle(p));
    }
    if (!ref.mounted) return;
    // The most useful thing to say: something worked, else why not.
    final best = outcomes.contains(PurchaseVerdict.recorded)
        ? PurchaseVerdict.recorded
        : outcomes.firstWhere(
            (o) => o is BillingProblem,
            orElse: () => outcomes.contains(PurchaseVerdict.pending)
                ? PurchaseVerdict.pending
                : null,
          );
    state = state.copyWith(
      busy: false,
      notice: best == null
          ? PurchaseNotice.nothingToRestore
          : _notice(best, bought: false),
    );
  }

  /// Confirms [p] with the server: a [PurchaseVerdict] or the
  /// [BillingProblem]. Recorded (or never paid) purchases are finished with
  /// the store, and a recorded one checks the plan again.
  Future<Object?> _settle(StorePurchase p) async {
    final api = ref.read(billingApiProvider);
    if (api == null) return BillingProblem.signedOut;
    if (!_confirming.add(p.token)) return null; // Already being confirmed.
    try {
      final verdict = await api.verifyPlay(p.productId, p.token);
      if (verdict != PurchaseVerdict.pending && p.needsFinishing) {
        await _finish(p);
      }
      if (verdict == PurchaseVerdict.recorded && ref.mounted) {
        await ref.read(planControllerProvider.notifier).check();
      }
      return verdict;
    } on BillingFailure catch (e) {
      debugPrint('Purchase not confirmed: $e');
      return e.problem;
    } finally {
      _confirming.remove(p.token);
    }
  }

  Future<void> _finish(StorePurchase p) async {
    try {
      await ref.read(billingStoreProvider)?.finish(p);
    } on Object catch (e) {
      // The server acknowledged it already, or the next start tries again.
      debugPrint('Store finish failed: $e');
    }
  }

  static PurchaseNotice? _notice(Object? outcome, {required bool bought}) =>
      switch (outcome) {
        PurchaseVerdict.recorded =>
          bought ? PurchaseNotice.bought : PurchaseNotice.restored,
        PurchaseVerdict.pending => PurchaseNotice.pending,
        PurchaseVerdict.canceled => PurchaseNotice.canceled,
        BillingProblem.offline => PurchaseNotice.offline,
        BillingProblem.signedOut => PurchaseNotice.signedOut,
        BillingProblem.otherAccount => PurchaseNotice.otherAccount,
        BillingProblem.invalid => PurchaseNotice.invalid,
        BillingProblem.server => PurchaseNotice.failed,
        _ => null,
      };
}

final purchaseControllerProvider =
    NotifierProvider<PurchaseController, PurchaseState>(PurchaseController.new);
