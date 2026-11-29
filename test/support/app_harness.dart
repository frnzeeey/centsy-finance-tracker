import 'package:centsy_engine/centsy_engine.dart';
import 'package:centsy_finance_tracker/app/data_providers.dart';
import 'package:centsy_finance_tracker/app/router.dart';
import 'package:centsy_finance_tracker/core/database/centsy_database.dart';
import 'package:centsy_finance_tracker/core/database/encrypted_database.dart';
import 'package:centsy_finance_tracker/features/accounts/application/account_service.dart';
import 'package:centsy_finance_tracker/features/accounts/data/account_repository.dart';
import 'package:centsy_finance_tracker/features/app_lock/application/app_lock.dart';
import 'package:centsy_finance_tracker/features/app_lock/data/app_lock_store.dart';
import 'package:centsy_finance_tracker/features/app_lock/data/device_auth.dart';
import 'package:centsy_finance_tracker/features/app_lock/data/window_privacy.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_providers.dart';
import 'package:centsy_finance_tracker/features/auth/application/auth_service.dart';
import 'package:centsy_finance_tracker/features/budgets/data/budget_repository.dart';
import 'package:centsy_finance_tracker/features/categories/data/category_repository.dart';
import 'package:centsy_finance_tracker/features/entitlements/application/plan_providers.dart';
import 'package:centsy_finance_tracker/features/entitlements/application/purchase_providers.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/billing_api.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/billing_store.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_api.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_store.dart';
import 'package:centsy_finance_tracker/features/entitlements/data/entitlement_token.dart';
import 'package:centsy_finance_tracker/features/ledger/application/ledger_service.dart';
import 'package:centsy_finance_tracker/features/ledger/data/ledger_repository.dart';
import 'package:centsy_finance_tracker/features/profile/data/profile_repository.dart';
import 'package:centsy_finance_tracker/features/settings/data/settings_repository.dart';
import 'package:centsy_finance_tracker/features/shared/presentation/view_models.dart';
import 'package:centsy_finance_tracker/features/sync/application/sync_providers.dart';
import 'package:centsy_finance_tracker/features/sync/data/sync_api.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show AppBar, Scrollable;

import 'fake_app_lock.dart';
import 'fake_reminder_scheduler.dart';
import 'sample_data.dart';

/// Scrolls [f] into the middle of its list, then settles. A pinned header
/// (GlassHeader, redesign v2 D5) covers the top edge of a list, which is
/// where `ensureVisible` would leave it, so a tap there hits the header.
Future<void> reveal(WidgetTester tester, Finder f) async {
  await Scrollable.ensureVisible(tester.element(f), alignment: 0.5);
  await tester.pumpAndSettle();
}

/// Each AppBar showing [title], once. (`find.widgetWithText` finds a
/// GlassHeader's AppBar twice: it holds the title large and collapsed.)
Finder titledAppBar(String title) => find.byElementPredicate(
  (e) =>
      e.widget is AppBar &&
      find
          .descendant(
            of: find.byElementPredicate((x) => identical(x, e)),
            matching: find.text(title),
          )
          .evaluate()
          .isNotEmpty,
  description: 'AppBar titled "$title"',
);

/// The fixed "today" of the sample data (golden images stay stable).
final sampleToday = SampleData.today;

/// A clock stopped at 8:00 local time on [sampleToday].
final sampleClock = FixedClock(
  DateTime(
    sampleToday.year,
    sampleToday.month,
    sampleToday.day,
    8,
  ).millisecondsSinceEpoch,
);

/// A fresh in-memory database (no profile: onboarding runs). Streams close
/// synchronously: by default Drift closes them on a zero-length timer,
/// which widget tests report as pending after the tree is disposed.
CentsyDatabase emptyDatabase() => CentsyDatabase(
  DatabaseConnection(
    NativeDatabase.memory(setup: configureConnection),
    closeStreamsSynchronously: true,
  ),
);

/// Sample transfers name their destination only in the title.
const _transferTargets = {'t04': 'gcash', 't11': 'bdo-card'};

/// A database holding the sample dataset ("Mika", SampleData), written
/// through the real services, with onboarding complete. Account opening
/// balances are chosen so every final balance equals the sample figure.
final class SeededApp {
  SeededApp._(this.db, this.profileId, this.accountIds, this.transactionIds);

  final CentsyDatabase db;
  final String profileId;

  /// Sample account id ("bdo-card") → database id.
  final Map<String, String> accountIds;

  /// Sample transaction id ("t03") → database id.
  final Map<String, String> transactionIds;

  /// Replaces `{sample-id}` placeholders in a route with database ids,
  /// e.g. `/accounts/{bdo-card}`.
  String location(String template) => template.replaceAllMapped(
    RegExp(r'\{([a-z0-9-]+)\}'),
    (m) => accountIds[m[1]] ?? transactionIds[m[1]]!,
  );

  /// On [into] when given (e.g. an encrypted file), else in memory.
  static Future<SeededApp> create({CentsyDatabase? into}) async {
    final db = into ?? emptyDatabase();
    final clock = FixedClock(1763700000000);
    final ids = UuidV7Generator(clock: clock);
    final ledgerRepo = LedgerRepository(db, clock: clock, ids: ids);
    final ledger = LedgerService(ledgerRepo);
    final accounts = AccountService(
      AccountRepository(db, clock: clock, ids: ids),
      ledger,
      ledgerRepo,
    );
    final profile = await ProfileRepository(
      db,
      clock: clock,
      ids: ids,
    ).createProfile();
    await CategoryRepository(db, clock: clock, ids: ids).seedDefaults(profile);
    final categoryIds = {
      for (final c in await db.select(db.categoryTable).get()) c.name: c.id,
    };

    Money effect(TransactionListItem t, AccountSummary a) {
      final out = a.isLiability ? t.amount : -t.amount; // money leaving
      if (t.kind == TxKind.transfer && _transferTargets[t.id] == a.id) {
        return -out;
      }
      if (t.account != a.name) return Money.zero(Currencies.php);
      return switch (t.kind) {
        TxKind.expense || TxKind.transfer => out,
        TxKind.income || TxKind.refund || TxKind.balance => -out,
      };
    }

    final accountIds = <String, String>{};
    for (final a in SampleData.accounts) {
      final opening = SampleData.transactions.fold(
        a.balance,
        (balance, t) => balance - effect(t, a),
      );
      accountIds[a.id] = await accounts.create(
        profileId: profile,
        name: a.name,
        kind: a.kind,
        currency: Currencies.php,
        openedOn: CalendarDate(2026, 11, 1),
        openingBalance: opening,
        institution: a.institution,
        creditLimit: a.creditLimit,
        dueDay: a.dueOn?.day,
      );
    }
    String accountNamed(String name) =>
        accountIds[SampleData.accounts.singleWhere((a) => a.name == name).id]!;

    final txIds = <String, String>{};
    for (final t in SampleData.transactions.reversed) {
      final account = accountNamed(t.account);
      final lines = [CategoryLine(categoryIds[t.category] ?? '', t.amount)];
      txIds[t.id] = await ledger.record(profile, switch (t.kind) {
        TxKind.expense => ExpenseDraft(
          accountId: account,
          lines: lines,
          occurredOn: t.date,
          payee: t.title,
          memo: t.note,
        ),
        TxKind.income => IncomeDraft(
          accountId: account,
          lines: lines,
          occurredOn: t.date,
          payee: t.title,
          memo: t.note,
        ),
        TxKind.refund => RefundDraft(
          accountId: account,
          lines: lines,
          occurredOn: t.date,
          payee: t.title,
          memo: t.note,
        ),
        TxKind.transfer => TransferDraft(
          fromAccountId: account,
          toAccountId: accountIds[_transferTargets[t.id]]!,
          amount: t.amount,
          occurredOn: t.date,
          payee: t.title,
          memo: t.note,
        ),
        TxKind.balance => throw UnsupportedError('no sample balance entries'),
      });
    }
    // The sample month's budget (SampleData.budgets limits).
    final budgets = BudgetRepository(db, clock: clock, ids: ids);
    for (final b in SampleData.budgets) {
      await budgets.setLimit(
        profileId: profile,
        categoryId: categoryIds[b.category]!,
        limit: b.limit,
        today: SampleData.today,
      );
    }
    await SettingsRepository(
      db,
      clock: clock,
    ).write(SettingKeys.onboardingComplete, 'true');
    return SeededApp._(db, profile, accountIds, txIds);
  }
}

/// Provider overrides running the app on [db] with the sample "today"
/// (at 8:00 local time, before reminders go out), optionally starting at
/// [location]. Reminders go to [reminders] (a fresh fake by default),
/// never to the operating system. The app lock is off unless [lockStore] holds
/// a PIN; it, the system user check and the window never touch the
/// platform either.
List<Override> appOverrides(
  CentsyDatabase db, {
  String? location,
  FakeReminderScheduler? reminders,
  AppLockStore? lockStore,
  DeviceAuthenticator? deviceAuth,
  WindowPrivacy? windowPrivacy,
  FakeUptime? uptime,
  Clock? clock,
  AuthService? auth,
  SyncApi? syncApi,
  EntitlementApi? entitlementApi,
  EntitlementKeys? entitlementKeys,
  EntitlementStore? entitlementStore,
  BillingStore? billingStore,
  BillingApi? billingApi,
}) => [
  databaseProvider.overrideWith((ref) async => db),
  todayProvider.overrideWithValue(sampleToday),
  clockProvider.overrideWithValue(clock ?? sampleClock),
  reminderSchedulerProvider.overrideWithValue(
    reminders ?? FakeReminderScheduler(),
  ),
  appLockStoreProvider.overrideWithValue(lockStore ?? MemoryAppLockStore()),
  deviceAuthenticatorProvider.overrideWithValue(
    deviceAuth ?? FakeDeviceAuthenticator(),
  ),
  windowPrivacyProvider.overrideWithValue(windowPrivacy ?? FakeWindowPrivacy()),
  uptimeProvider.overrideWithValue((uptime ?? FakeUptime()).call),
  // A PIN hashes in microseconds (the real cost is tested in pin_hash_test).
  pinIterationsProvider.overrideWithValue(1),
  // Builds have no backend unless a test gives one (ADR-043).
  if (auth != null) authServiceProvider.overrideWithValue(auth),
  if (syncApi != null) syncApiProvider.overrideWithValue(syncApi),
  // The plan's token is kept in memory, never in platform storage, and
  // no build key is trusted unless a test gives one (ADR-056).
  entitlementStoreProvider.overrideWithValue(
    entitlementStore ?? MemoryEntitlementStore(),
  ),
  entitlementKeysProvider.overrideWithValue(
    entitlementKeys ?? EntitlementKeys.none,
  ),
  if (entitlementApi != null)
    entitlementApiProvider.overrideWithValue(entitlementApi),
  // No store unless a test gives one, so the store plugin is never called
  // (M6.3).
  billingStoreProvider.overrideWithValue(billingStore),
  billingApiProvider.overrideWithValue(billingApi),
  if (location != null)
    routerProvider.overrideWithValue(buildRouter(initialLocation: location)),
];
