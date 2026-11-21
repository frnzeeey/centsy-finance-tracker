import 'package:centsy_engine/centsy_engine.dart';

import '../../accounts/application/account_service.dart';
import '../../categories/data/category_repository.dart';
import '../../ledger/data/ledger_repository.dart';
import '../../profile/data/profile_repository.dart';
import '../../settings/data/settings_repository.dart';

/// The first account chosen in onboarding.
final class FirstAccount {
  const FirstAccount({
    required this.name,
    required this.kind,
    this.openingBalance,
  });

  final String name;
  final AccountKind kind;

  /// Money held, or amount owed for a credit card.
  final Money? openingBalance;
}

/// Everything onboarding asks (DESIGN_SYSTEM §6: currency → first account
/// → starter categories → done). Every step is skippable; skipped steps
/// take these defaults.
final class OnboardingChoices {
  const OnboardingChoices({
    this.currency = Currencies.defaultBase,
    this.firstAccount,
    this.categoryKeys,
  });

  final Currency currency;

  /// Null when the account step was skipped: a "Cash" wallet with no
  /// opening balance is created so a first expense can be recorded at once
  /// (it can be renamed or deleted while unused).
  final FirstAccount? firstAccount;

  /// Starter categories to create; null keeps all of them.
  final Set<String>? categoryKeys;

  static const skippedAccount = FirstAccount(
    name: 'Cash',
    kind: AccountKind.cash,
  );
}

/// Writes onboarding's choices in one database transaction: if the app
/// stops half-way, nothing is written and onboarding simply starts again.
class OnboardingService {
  OnboardingService({
    required this._profiles,
    required this._categories,
    required this._accounts,
    required this._settings,
    required this._ledger,
  });

  final ProfileRepository _profiles;
  final CategoryRepository _categories;
  final AccountService _accounts;
  final SettingsRepository _settings;
  final LedgerRepository _ledger;

  /// Returns the profile id.
  Future<String> complete(
    OnboardingChoices choices, {
    required CalendarDate today,
  }) => _ledger.transaction(() async {
    final profileId =
        await _profiles.primaryProfileId() ??
        await _profiles.createProfile(baseCurrency: choices.currency);
    await _categories.seedDefaults(profileId, keys: choices.categoryKeys);
    final first = choices.firstAccount ?? OnboardingChoices.skippedAccount;
    await _accounts.create(
      profileId: profileId,
      name: first.name,
      kind: first.kind,
      currency: choices.currency,
      openedOn: today,
      openingBalance: first.openingBalance,
    );
    await _settings.write(SettingKeys.onboardingComplete, 'true');
    return profileId;
  });
}
