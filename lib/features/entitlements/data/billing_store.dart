import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart'
    show ReplacementMode;
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../entitlement_service.dart';

/// What Centsy sells in the store (M6.3, ADR-057). The server keeps the
/// same list and decides what each gives; these ids only find products.
enum StoreItem {
  proMonthly('centsy_pro_monthly', Tier.pro),
  proYearly('centsy_pro_yearly', Tier.pro),
  lifetime('centsy_lifetime', Tier.lifetime);

  const StoreItem(this.productId, this.tier);
  final String productId;
  final Tier tier;

  /// A Pro subscription (monthly or yearly), as opposed to lifetime.
  bool get isSubscription => tier == Tier.pro;

  static StoreItem? byId(String id) {
    for (final item in values) {
      if (item.productId == id) return item;
    }
    return null;
  }
}

/// A product as the store offers it, with its price in the user's
/// currency as the store writes it.
final class StoreProduct {
  const StoreProduct({required this.item, required this.price, this.handle});
  final StoreItem item;
  final String price;

  /// The store's own object, for buying.
  final Object? handle;
}

enum StorePurchaseStatus { pending, purchased, restored, canceled, error }

/// A purchase the store reported.
final class StorePurchase {
  const StorePurchase({
    required this.productId,
    required this.token,
    required this.status,
    this.needsFinishing = false,
    this.accountRef,
    this.handle,
  });
  final String productId;

  /// What the server verifies the purchase with (Play's purchase token).
  final String token;
  final StorePurchaseStatus status;

  /// The Centsy account reference it was bought for (accountRef of the
  /// user id); null when the store doesn't say.
  final String? accountRef;

  /// Not acknowledged yet: Play refunds it after three days unless it is.
  final bool needsFinishing;

  /// The store's own object, for finishing.
  final Object? handle;
}

/// The device's app store (Google Play on Android). Windows has none; Pro
/// reaches it through the account (ADR-060).
abstract interface class BillingStore {
  /// Whether the store can sell now (Play installed and signed in).
  Future<bool> isAvailable();

  /// What [StoreItem] the store has, with prices; missing ones left out.
  Future<List<StoreProduct>> products();

  /// Purchases as they change (bought, pending, canceled, failed). Restored
  /// purchases come from [restore] instead.
  Stream<List<StorePurchase>> get purchases;

  /// Starts buying [product] for the account whose reference is
  /// [accountRef]; the result arrives on [purchases]. False when the store
  /// would not start.
  Future<bool> buy(StoreProduct product, {required String accountRef});

  /// Starts replacing the subscription [from] with [product] (M6.5,
  /// ADR-061): [now] replaces it at once and charges the new plan's full
  /// price today, the unused time of [from] added on (monthly to yearly);
  /// otherwise [product] starts when [from]'s paid period ends and is
  /// charged then (yearly to monthly). The result arrives on [purchases].
  Future<bool> switchPlan(
    StoreProduct product, {
    required StorePurchase from,
    required String accountRef,
    required bool now,
  });

  /// The purchases the store account owns now.
  Future<List<StorePurchase>> restore();

  /// Tells the store the purchase was delivered (acknowledges it).
  Future<void> finish(StorePurchase purchase);
}

/// [BillingStore] with Google Play through `in_app_purchase`. Only built on
/// Android; the plugin calls themselves are covered by the live checklist,
/// not unit tests (docs/TESTING_STRATEGY.md).
///
/// Connects to Google Play only when first used. Reading
/// `InAppPurchase.instance` opens the billing connection at once, and while
/// connected the Play Billing library sends Google its own usage logs
/// (`firebaselogging.googleapis.com`, found in N5). [PurchaseController]
/// uses the store only when signed in with a backend, so a signed-out
/// launch, or opening Settings, makes no Play connection.
final class PlayBillingStore implements BillingStore {
  PlayBillingStore([InAppPurchase Function()? connect])
    : _connect = connect ?? (() => InAppPurchase.instance);

  final InAppPurchase Function() _connect;
  late final InAppPurchase _iap = _connect();

  @override
  Future<bool> isAvailable() => _iap.isAvailable();

  @override
  Future<List<StoreProduct>> products() async {
    final response = await _iap.queryProductDetails({
      for (final item in StoreItem.values) item.productId,
    });
    final products = <StoreProduct>[];
    for (final item in StoreItem.values) {
      // A subscription comes once per offer; the first is its base plan.
      final details = response.productDetails
          .where((d) => d.id == item.productId)
          .firstOrNull;
      if (details != null) {
        products.add(
          StoreProduct(item: item, price: details.price, handle: details),
        );
      }
    }
    return products;
  }

  @override
  Stream<List<StorePurchase>> get purchases =>
      _iap.purchaseStream.map((list) => list.map(_wrap).toList());

  @override
  Future<bool> buy(StoreProduct product, {required String accountRef}) =>
      // Subscriptions and lifetime are both bought once, never consumed.
      _iap.buyNonConsumable(
        purchaseParam: PurchaseParam(
          productDetails: product.handle! as ProductDetails,
          applicationUserName: accountRef,
        ),
      );

  @override
  Future<bool> switchPlan(
    StoreProduct product, {
    required StorePurchase from,
    required String accountRef,
    required bool now,
  }) => _iap.buyNonConsumable(
    purchaseParam: GooglePlayPurchaseParam(
      productDetails: product.handle! as ProductDetails,
      applicationUserName: accountRef,
      changeSubscriptionParam: ChangeSubscriptionParam(
        oldPurchaseDetails: from.handle! as GooglePlayPurchaseDetails,
        replacementMode: now
            ? ReplacementMode.chargeFullPrice
            : ReplacementMode.deferred,
      ),
    ),
  );

  @override
  Future<List<StorePurchase>> restore() async {
    // Play answers restored purchases on the purchase stream, before
    // restorePurchases returns.
    final next = _iap.purchaseStream.first;
    await _iap.restorePurchases();
    final list = await next.timeout(const Duration(seconds: 10));
    return [
      for (final p in list)
        if (p.status == PurchaseStatus.restored) _wrap(p),
    ];
  }

  @override
  Future<void> finish(StorePurchase purchase) =>
      _iap.completePurchase(purchase.handle! as PurchaseDetails);

  static StorePurchase _wrap(PurchaseDetails p) => StorePurchase(
    productId: p.productID,
    token: p.verificationData.serverVerificationData,
    status: switch (p.status) {
      PurchaseStatus.pending => StorePurchaseStatus.pending,
      PurchaseStatus.purchased => StorePurchaseStatus.purchased,
      PurchaseStatus.restored => StorePurchaseStatus.restored,
      PurchaseStatus.canceled => StorePurchaseStatus.canceled,
      PurchaseStatus.error => StorePurchaseStatus.error,
    },
    needsFinishing: p.pendingCompletePurchase,
    accountRef: p is GooglePlayPurchaseDetails
        ? p.billingClientPurchase.obfuscatedAccountId
        : null,
    handle: p,
  );
}
