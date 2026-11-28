import 'package:centsy_engine/centsy_engine.dart' show AccountKind;
import 'package:centsy_finance_tracker/features/entitlements/entitlement_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// The feature table (FREEMIUM_STRATEGY §2, §5; M6.1).
void main() {
  const counted = [
    Feature.activeAccounts,
    Feature.activeGoals,
    Feature.activeRecurring,
  ];
  const included = [
    Feature.advancedReports,
    Feature.cloudSync,
    Feature.cloudBackup,
  ];

  test('every feature is either counted or included', () {
    expect({...counted, ...included}, Feature.values.toSet());
    for (final f in counted) {
      expect(f.counted, isTrue, reason: '$f');
    }
    for (final f in included) {
      expect(f.counted, isFalse, reason: '$f');
    }
  });

  group('Free', () {
    const free = EntitlementService(enforcesLimits: true);

    test('5 accounts, 3 goals, 3 recurring templates', () {
      expect(free.limit(Feature.activeAccounts), 5);
      expect(free.limit(Feature.activeGoals), 3);
      expect(free.limit(Feature.activeRecurring), 3);
    });

    test('creating stops at the limit', () {
      for (final f in counted) {
        final max = free.limit(f)!;
        expect(free.canCreate(f, max - 1), isTrue, reason: '$f');
        expect(free.canCreate(f, max), isFalse, reason: '$f');
        expect(free.canCreate(f, max + 4), isFalse, reason: '$f');
      }
    });

    test('no advanced reports, sync or cloud backup', () {
      for (final f in included) {
        expect(free.allows(f), isFalse, reason: '$f');
        expect(free.isPro(f), isTrue, reason: '$f');
      }
      for (final f in counted) {
        expect(free.isPro(f), isFalse, reason: '$f');
      }
    });
  });

  test('lifetime: everything on the device, no cloud (D-3)', () {
    const lifetime = EntitlementService(
      tier: Tier.lifetime,
      enforcesLimits: true,
    );
    for (final f in counted) {
      expect(lifetime.limit(f), isNull, reason: '$f');
      expect(lifetime.canCreate(f, 1000), isTrue, reason: '$f');
    }
    expect(lifetime.allows(Feature.advancedReports), isTrue);
    expect(lifetime.allows(Feature.cloudSync), isFalse);
    expect(lifetime.allows(Feature.cloudBackup), isFalse);
  });

  test('Pro subscription: everything', () {
    const pro = EntitlementService(tier: Tier.pro, enforcesLimits: true);
    for (final f in counted) {
      expect(pro.limit(f), isNull, reason: '$f');
      expect(pro.canCreate(f, 1000), isTrue, reason: '$f');
    }
    for (final f in included) {
      expect(pro.allows(f), isTrue, reason: '$f');
      // Still labelled: Free lacks it.
      expect(pro.isPro(f), isTrue, reason: '$f');
    }
  });

  test('not enforced (the app until Pro can be bought): limits are '
      'reported, nothing is refused', () {
    const stub = EntitlementService();
    expect(stub.enforcesLimits, isFalse);
    expect(stub.limit(Feature.activeAccounts), 5);
    for (final f in counted) {
      expect(stub.canCreate(f, 1000), isTrue, reason: '$f');
    }
    for (final f in included) {
      expect(stub.allows(f), isTrue, reason: '$f');
    }
  });

  test('includes: what the plan itself has, enforced or not (M6.2)', () {
    for (final f in included) {
      expect(const EntitlementService().includes(f), isFalse, reason: '$f');
      expect(
        const EntitlementService(tier: Tier.pro).includes(f),
        isTrue,
        reason: '$f',
      );
    }
    const lifetime = EntitlementService(tier: Tier.lifetime);
    expect(lifetime.includes(Feature.advancedReports), isTrue);
    expect(lifetime.includes(Feature.cloudSync), isFalse);
    expect(
      () => lifetime.includes(Feature.activeGoals),
      throwsA(isA<AssertionError>()),
    );
  });

  test('the app is not enforced unless built with CENTSY_ENFORCE_LIMITS', () {
    expect(EntitlementService.enforcedInApp, isFalse);
  });

  test('asking a counted feature whether it is included, or the reverse, '
      'is a mistake', () {
    const free = EntitlementService();
    expect(
      () => free.allows(Feature.activeGoals),
      throwsA(isA<AssertionError>()),
    );
    expect(() => free.limit(Feature.cloudSync), throwsA(isA<AssertionError>()));
  });

  test('only asset accounts one spends or saves from count (D-1)', () {
    expect(EntitlementService.countedAccountKinds, {
      AccountKind.cash,
      AccountKind.bank,
      AccountKind.ewallet,
      AccountKind.savings,
      AccountKind.investment,
      AccountKind.otherAsset,
    });
    for (final k in [
      AccountKind.creditCard,
      AccountKind.loan,
      AccountKind.otherLiability,
      AccountKind.receivable,
    ]) {
      expect(EntitlementService.countedAccountKinds, isNot(contains(k)));
    }
  });

  test('usage for the "3 of 5" counters', () {
    const free = EntitlementService();
    final some = free.usage(Feature.activeAccounts, 3);
    expect((some.count, some.limit, some.limited), (3, 5, true));
    expect((some.full, some.over), (false, false));
    final full = free.usage(Feature.activeAccounts, 5);
    expect((full.full, full.over), (true, false));
    final over = free.usage(Feature.activeAccounts, 7);
    expect((over.full, over.over), (true, true));
    final pro = const EntitlementService(
      tier: Tier.pro,
    ).usage(Feature.activeAccounts, 40);
    expect((pro.limited, pro.full, pro.over), (false, false, false));
  });
}
