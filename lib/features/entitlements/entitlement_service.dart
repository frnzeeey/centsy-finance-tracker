/// Features whose use differs between Free and Pro (FREEMIUM_STRATEGY §1).
/// The only place tiers are mapped to limits; nothing else checks "is Pro".
enum Feature {
  /// Active (not achieved or archived) savings goals.
  activeGoals,

  /// Active (not paused or ended) recurring templates.
  activeRecurring,
}

enum Tier { free, pro }

/// Answers what the current tier allows (FREEMIUM_STRATEGY §6).
///
/// **Stub until Phase 6:** always Free, and limits are reported but not
/// enforced ([enforcesLimits] is false), because nothing can be bought
/// yet: blocking would be a dead end. Screens show the counter; use cases
/// already ask [canCreate], so switching enforcement on is one change here.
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

  /// How many [feature] items the tier includes; null when unlimited.
  int? limit(Feature feature) => tier == Tier.pro ? null : _freeLimits[feature];

  /// Whether one more item can be created when [activeCount] exist.
  bool canCreate(Feature feature, int activeCount) {
    final max = limit(feature);
    return !enforcesLimits || max == null || activeCount < max;
  }
}
