import 'dart:async';

import 'package:centsy_finance_tracker/features/entitlements/data/billing_api.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/billing_store.dart';

/// A store selling all of [StoreItem] (M6.3): records buys and finishes;
/// tests answer purchases with [emit] and set what [restore] finds.
final class FakeBillingStore implements BillingStore {
  FakeBillingStore({this.available = true});

  bool available;
  List<StoreProduct> offered = [
    const StoreProduct(item: StoreItem.proMonthly, price: '₱59.00'),
    const StoreProduct(item: StoreItem.proYearly, price: '₱499.00'),
    const StoreProduct(item: StoreItem.lifetime, price: '₱999.00'),
  ];
  List<StorePurchase> owned = [];
  Object? restoreError;
  Object? buyError;
  bool buyStarts = true;
  final buys = <({StoreItem item, String accountRef})>[];
  final switches =
      <({StoreItem item, String from, String accountRef, bool now})>[];
  final finished = <String>[];
  var restores = 0;

  /// Calls to [isAvailable] and [purchases], the first things a controller
  /// uses (a real store would connect to Google Play).
  var calls = 0;
  final _updates = StreamController<List<StorePurchase>>.broadcast();

  void emit(List<StorePurchase> list) => _updates.add(list);

  @override
  Future<bool> isAvailable() async {
    calls++;
    return available;
  }

  @override
  Future<List<StoreProduct>> products() async => offered;

  @override
  Stream<List<StorePurchase>> get purchases {
    calls++;
    return _updates.stream;
  }

  @override
  Future<bool> buy(StoreProduct product, {required String accountRef}) async {
    if (buyError case final e?) throw e;
    buys.add((item: product.item, accountRef: accountRef));
    return buyStarts;
  }

  @override
  Future<bool> switchPlan(
    StoreProduct product, {
    required StorePurchase from,
    required String accountRef,
    required bool now,
  }) async {
    if (buyError case final e?) throw e;
    switches.add((
      item: product.item,
      from: from.token,
      accountRef: accountRef,
      now: now,
    ));
    return buyStarts;
  }

  @override
  Future<List<StorePurchase>> restore() async {
    restores++;
    if (restoreError case final e?) throw e;
    return owned;
  }

  @override
  Future<void> finish(StorePurchase purchase) async =>
      finished.add(purchase.token);
}

/// A purchase as the store reports it.
StorePurchase storePurchase(
  String token, {
  StoreItem item = StoreItem.proMonthly,
  StorePurchaseStatus status = StorePurchaseStatus.purchased,
  bool needsFinishing = true,
  String? accountRef,
}) => StorePurchase(
  productId: item.productId,
  token: token,
  status: status,
  needsFinishing: needsFinishing,
  accountRef: accountRef,
);

/// The verification server: records by default; [answers] by token give
/// a [PurchaseVerdict] or a [BillingProblem]. [onRecorded] runs when one
/// is recorded (to make the plan token show it).
final class FakeBillingApi implements BillingApi {
  final answers = <String, Object>{};
  final verified = <String>[];
  void Function(String productId)? onRecorded;

  @override
  Future<PurchaseVerdict> verifyPlay(
    String productId,
    String purchaseToken,
  ) async {
    verified.add(purchaseToken);
    final answer = answers[purchaseToken] ?? PurchaseVerdict.recorded;
    if (answer is BillingProblem) throw BillingFailure(answer);
    if (answer == PurchaseVerdict.recorded) onRecorded?.call(productId);
    return answer as PurchaseVerdict;
  }
}
