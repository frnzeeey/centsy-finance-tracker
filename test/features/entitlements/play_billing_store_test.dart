import 'package:centsy_finance_tracker/features/entitlements/data/billing_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Found in N5: reading `InAppPurchase.instance` connects to Google Play at
/// once, and Play Billing then sends Google its own usage logs. The store
/// must connect only when first used, never when it is created (the app
/// creates it at launch, signed in or not).
void main() {
  test('creating the store does not connect to Google Play; the first '
      'use does', () async {
    var connects = 0;
    final store = PlayBillingStore(() {
      connects++;
      // Stands in for the plugin; the test only counts the connection.
      throw const _Connected();
    });
    expect(connects, 0);

    expect(store.isAvailable, throwsA(isA<_Connected>()));
    expect(connects, 1);
  });
}

final class _Connected implements Exception {
  const _Connected();
}
