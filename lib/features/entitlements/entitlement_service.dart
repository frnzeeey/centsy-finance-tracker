import 'package:centsy_engine/centsy_engine.dart' show AccountKind;

/// Features whose use differs between plans (FREEMIUM_STRATEGY §2).
///
/// A feature is either **counted** (a plan includes up to so many active
/// items) or **included** (a plan has it or not). [EntitlementService]
/// holds the one table mapping plans to features; nothing else checks
/// which plan is active.
enum Feature {
  /// Active (not archived) asset accounts. Cards, loans, other
  /// liabilities and receivables don't count (decision D-1, see
  /// [EntitlementService.countedAccountKinds]).
  activeAccounts(counted: true),

  /// Active (not achieved or archived) savings goals.
  activeGoals(counted: true),

  /// Active (not paused or ended) recurring templates.
  activeRecurring(counted: true),

  /// Reports beyond the monthly one: year over year and custom periods
  /// (M4.5).
  advancedReports(counted: false),

  /// Multi-device sync (M5.3). Needs an account and a subscription:
  /// lifetime Pro is local only (FREEMIUM_STRATEGY §5).
  cloudSync(counted: false),

  /// Making cloud backups (M5.6). Listing and restoring the account's
  /// existing backups is always allowed: it is the user's own data.
  cloudBackup(counted: false);

  const Feature({required this.counted});

  /// Whether plans include up to so many items rather than all or none.
  final bool counted;
}

/// The plans (FREEMIUM_STRATEGY §2, §5).
enum Tier {
  free,

  /// Lifetime Pro: everything on the device, no cloud (decision D-3).
  lifetime,

  /// Pro subscription: everything, cloud included.
  pro,
}

/// How many [Feature] items exist against the plan's limit, for the
/// "3 of 5" counters (DESIGN_SYSTEM: a limit is visible before it is hit).
final class LimitUsage {
  const LimitUsage(this.count, this.limit);

  final int count;

  /// Null when the plan has no limit.
  final int? limit;

  bool get limited => limit != null;

  /// No more can be created (when limits are enforced).
  bool get full => limit != null && count >= limit!;

  /// More exist than the plan includes (after a downgrade, or made while
  /// limits were not enforced). They all keep working (FREEMIUM §3).
  bool get over => limit != null && count > limit!;
}

/// Answers what the current plan allows (FREEMIUM_STRATEGY §6). Gates are
/// enforced in the use cases (repositories and services) through
/// [canCreate] and [allows]; screens read the same answers only to show
/// counters, labels and messages.
///
/// Only **creating** beyond a limit is refused: whatever exists stays
/// visible, editable, usable and exportable, and data that arrives from
/// sync or a restored backup is never refused (FREEMIUM §3).
///
/// Since M6.1 the gates are real, but [enforcesLimits] stays false in the
/// app until Pro can be bought (M6.3): refusing with no way to upgrade
/// would only take features away. Build with
/// `--dart-define=CENTSY_ENFORCE_LIMITS=true` to try the enforced app.
/// The plan comes from the signed-in account's verified, signed
/// entitlement token (M6.2, ADR-056, planTierProvider); Free otherwise.
class EntitlementService {
  const EntitlementService({
    this.tier = Tier.free,
    this.enforcesLimits = false,
  });

  /// Whether the app enforces limits ([entitlementServiceProvider]).
  static const enforcedInApp = bool.fromEnvironment('CENTSY_ENFORCE_LIMITS');

  final Tier tier;
  final bool enforcesLimits;

  /// The plans' features: null is unlimited (or included), 0 is not
  /// included, n is up to n active items.
  static const _table = <Feature, ({int? free, int? lifetime, int? pro})>{
    Feature.activeAccounts: (free: 5, lifetime: null, pro: null),
    Feature.activeGoals: (free: 3, lifetime: null, pro: null),
    Feature.activeRecurring: (free: 3, lifetime: null, pro: null),
    Feature.advancedReports: (free: 0, lifetime: null, pro: null),
    Feature.cloudSync: (free: 0, lifetime: 0, pro: null),
    Feature.cloudBackup: (free: 0, lifetime: 0, pro: null),
  };

  /// The account kinds [Feature.activeAccounts] counts (decision D-1):
  /// the asset accounts one spends and saves from. Credit cards, loans,
  /// other liabilities and receivables (debts owed to you) are free, so
  /// tracking debt is never limited.
  static const countedAccountKinds = {
    AccountKind.cash,
    AccountKind.bank,
    AccountKind.ewallet,
    AccountKind.savings,
    AccountKind.investment,
    AccountKind.otherAsset,
  };

  static int? _of(Feature feature, Tier tier) {
    final row = _table[feature]!;
    return switch (tier) {
      Tier.free => row.free,
      Tier.lifetime => row.lifetime,
      Tier.pro => row.pro,
    };
  }

  /// How many active [feature] items the plan includes; null when
  /// unlimited. Only for counted features.
  int? limit(Feature feature) {
    assert(feature.counted, '$feature is not counted');
    return _of(feature, tier);
  }

  /// [count] active [feature] items against the plan's limit.
  LimitUsage usage(Feature feature, int count) =>
      LimitUsage(count, limit(feature));

  /// Whether one more [feature] item can be created when [activeCount]
  /// exist (always, while limits are not enforced).
  bool canCreate(Feature feature, int activeCount) {
    if (!enforcesLimits) return true;
    final max = limit(feature);
    return max == null || activeCount < max;
  }

  /// Whether the plan includes [feature] (always, while limits are not
  /// enforced). Only for features that are not counted.
  bool allows(Feature feature) {
    assert(!feature.counted, '$feature is counted: use canCreate');
    return !enforcesLimits || _of(feature, tier) != 0;
  }

  /// Whether the plan itself includes [feature], enforced or not (for
  /// saying so: a Pro feature is open to Free only while limits are not
  /// enforced). Only for features that are not counted.
  bool includes(Feature feature) {
    assert(!feature.counted, '$feature is counted: use limit');
    return _of(feature, tier) != 0;
  }

  /// Whether Free lacks [feature] entirely (for a "Pro" label), enforced
  /// or not.
  bool isPro(Feature feature) => _of(feature, Tier.free) == 0;
}
