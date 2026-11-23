/// Features whose use differs between Free and Pro (FREEMIUM_STRATEGY §1).
/// The only place tiers are mapped to limits; nothing else checks "is Pro".
enum Feature {
  /// Active (not achieved or archived) savings goals.
  activeGoals,

  /// Active (not paused or ended) recurring templates.
  activeRecurring,

  /// Reports beyond the monthly one: year over year and custom periods
  /// (M4.5). Pro only, not a count.
  advancedReports,
}

enum Tier { free, pro }

/// Answers what the current tier allows (FREEMIUM_STRATEGY §6).
///
/// **Stub until Phase 6:** always Free, and limits are reported but not
/// enforced ([enforcesLimits] is false), because nothing can be bought
/// yet: blocking would be a dead end. Screens show the counter; use cases
/// already ask [canCreate] and [allows], so switching enforcement on is one
/// change here.
class EntitlementService {
  const EntitlementService({
    this.tier = Tier.free,
    this.enforcesLimits = false,
  });

  final Tier tier;
  final bool enforcesLimits;

  static const _freeLimits = {
    Feature.activeGoals: 3,
    Feature.activeRecurring: 3,
  };

  /// Features Free doesn't include at all.
  static const _proOnly = {Feature.advancedReports};

  /// How many [feature] items the tier includes; null when unlimited.
  int? limit(Feature feature) => tier == Tier.pro ? null : _freeLimits[feature];

  /// Whether one more item can be created when [activeCount] exist.
  bool canCreate(Feature feature, int activeCount) {
    final max = limit(feature);
    return !enforcesLimits || max == null || activeCount < max;
  }

  /// Whether the tier includes [feature] (always, while limits are not
  /// enforced).
  bool allows(Feature feature) =>
      !enforcesLimits || tier == Tier.pro || !_proOnly.contains(feature);

  /// Whether [feature] is part of Pro (for a "Pro" label), enforced or not.
  bool isPro(Feature feature) => _proOnly.contains(feature);
}
