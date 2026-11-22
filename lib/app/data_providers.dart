import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/database/centsy_database.dart';
import '../core/database/database_key_store.dart';
import '../features/accounts/application/account_service.dart';
import '../features/accounts/data/account_repository.dart';
import '../features/analytics/application/report_service.dart';
import '../features/backup/application/backup_service.dart';
import '../features/backup/application/csv_export_service.dart';
import '../features/budgets/application/budget_progress_service.dart';
import '../features/budgets/data/budget_repository.dart';
import '../features/categories/data/category_repository.dart';
import '../features/entitlements/entitlement_service.dart';
import '../features/goals/data/goal_repository.dart';
import '../features/ledger/application/financial_summary_service.dart';
import '../features/ledger/application/ledger_integrity_service.dart';
import '../features/ledger/application/ledger_service.dart';
import '../features/ledger/data/activity_query_repository.dart';
import '../features/ledger/data/ledger_query_repository.dart';
import '../features/ledger/data/ledger_repository.dart';
import '../features/onboarding/application/onboarding_service.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/recurring/application/recurring_service.dart';
import '../features/recurring/application/reminders.dart';
import '../features/recurring/data/notification_reminder_scheduler.dart';
import '../features/recurring/data/recurring_repository.dart';
import '../features/settings/data/settings_repository.dart';

/// App-wide data wiring (ADR-023: Riverpod without code generation).
/// Tests override [databaseProvider] with an in-memory database and
/// [todayProvider] with a fixed date.

final clockProvider = Provider<Clock>((ref) => const SystemClock());

final idGeneratorProvider = Provider<IdGenerator>(
  (ref) => UuidV7Generator(clock: ref.watch(clockProvider)),
);

/// The user's local calendar date (financial dates are local dates).
final todayProvider = Provider<CalendarDate>((ref) => CalendarDate.today());

/// Where the database lives: `centsy.db` in the app support folder.
final databaseFileProvider = FutureProvider<File>((ref) async {
  final dir = await getApplicationSupportDirectory();
  return File(p.join(dir.path, 'centsy.db'));
});

/// Platform secure storage for the database key.
final databaseKeyStoreProvider = Provider<DatabaseKeyStore>(
  (ref) => SecureStorageDatabaseKeyStore(),
);

/// The encrypted local database, opened once at startup. Open failures
/// (missing key, newer version, corruption) surface as errors and never
/// delete or recreate the file (DatabaseOpenException). A restored backup
/// waiting to replace it is swapped in first (BackupService).
final databaseProvider = FutureProvider<CentsyDatabase>(
  (ref) async {
    final file = await ref.watch(databaseFileProvider.future);
    BackupService.applyPendingRestore(file);
    final db = await CentsyDatabase.open(
      file,
      ref.watch(databaseKeyStoreProvider),
    );
    ref.onDispose(db.close);
    return db;
  },
  // No automatic retries: these failures (missing key, newer version,
  // corruption) do not fix themselves; the user retries from the
  // error screen.
  retry: _noRetry,
);

Duration? _noRetry(int retryCount, Object error) => null;

/// The open database. Only read below the startup gate (CentsyApp), where
/// [databaseProvider] has a value.
final dbProvider = Provider<CentsyDatabase>(
  (ref) => ref.watch(databaseProvider).requireValue,
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(
    ref.watch(dbProvider),
    clock: ref.watch(clockProvider),
  ),
);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(
    ref.watch(dbProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);

final categoryRepositoryProvider = Provider<CategoryRepository>(
  (ref) => CategoryRepository(
    ref.watch(dbProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);

final accountRepositoryProvider = Provider<AccountRepository>(
  (ref) => AccountRepository(
    ref.watch(dbProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);

final ledgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => LedgerRepository(
    ref.watch(dbProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);

final ledgerServiceProvider = Provider<LedgerService>(
  (ref) => LedgerService(ref.watch(ledgerRepositoryProvider)),
);

final accountServiceProvider = Provider<AccountService>(
  (ref) => AccountService(
    ref.watch(accountRepositoryProvider),
    ref.watch(ledgerServiceProvider),
    ref.watch(ledgerRepositoryProvider),
  ),
);

final activityQueryProvider = Provider<ActivityQueryRepository>(
  (ref) => ActivityQueryRepository(ref.watch(dbProvider)),
);

final financialSummaryProvider = Provider<FinancialSummaryService>(
  (ref) =>
      FinancialSummaryService(LedgerQueryRepository(ref.watch(dbProvider))),
);

/// The monthly report (Analytics), from the same cash flow as the
/// dashboard.
final reportServiceProvider = Provider<ReportService>(
  (ref) => ReportService(ref.watch(financialSummaryProvider)),
);

/// Local backup and restore. Only read once the database file is known
/// (below the startup gate, or on the start-up error screen).
final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(
    databaseFile: ref.watch(databaseFileProvider).requireValue,
    keyStore: ref.watch(databaseKeyStoreProvider),
    clock: ref.watch(clockProvider),
  ),
);

/// CSV export of transactions.
final csvExportServiceProvider = Provider<CsvExportService>(
  (ref) => CsvExportService(ref.watch(dbProvider)),
);

final budgetRepositoryProvider = Provider<BudgetRepository>(
  (ref) => BudgetRepository(
    ref.watch(dbProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);

final budgetProgressServiceProvider = Provider<BudgetProgressService>(
  (ref) => BudgetProgressService(
    LedgerQueryRepository(ref.watch(dbProvider)),
    ref.watch(budgetRepositoryProvider),
  ),
);

/// What the plan allows. A Free stub until billing (Phase 6).
final entitlementServiceProvider = Provider<EntitlementService>(
  (ref) => const EntitlementService(),
);

final goalRepositoryProvider = Provider<GoalRepository>(
  (ref) => GoalRepository(
    ref.watch(dbProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
    entitlements: ref.watch(entitlementServiceProvider),
  ),
);

final recurringRepositoryProvider = Provider<RecurringRepository>(
  (ref) => RecurringRepository(
    ref.watch(dbProvider),
    ref.watch(ledgerRepositoryProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
    entitlements: ref.watch(entitlementServiceProvider),
  ),
);

final recurringServiceProvider = Provider<RecurringService>(
  (ref) => RecurringService(
    ref.watch(recurringRepositoryProvider),
    ref.watch(ledgerServiceProvider),
    ref.watch(ledgerRepositoryProvider),
  ),
);

/// Delivers recurring reminders: local notifications on Android and Windows,
/// nothing elsewhere. Tests override it with a fake.
final reminderSchedulerProvider = Provider<ReminderScheduler>(
  (ref) => !kIsWeb && (Platform.isAndroid || Platform.isWindows)
      ? NotificationReminderScheduler()
      : const NoReminderScheduler(),
);

final onboardingServiceProvider = Provider<OnboardingService>(
  (ref) => OnboardingService(
    profiles: ref.watch(profileRepositoryProvider),
    categories: ref.watch(categoryRepositoryProvider),
    accounts: ref.watch(accountServiceProvider),
    settings: ref.watch(settingsRepositoryProvider),
    ledger: ref.watch(ledgerRepositoryProvider),
  ),
);

/// Who is using the app on this device and whether setup is done.
final class Session {
  const Session({required this.profileId, required this.onboarded});

  /// Null until onboarding creates the profile.
  final String? profileId;
  final bool onboarded;
}

class SessionNotifier extends AsyncNotifier<Session> {
  @override
  Future<Session> build() async {
    await ref.watch(databaseProvider.future);
    final id = await ref.read(profileRepositoryProvider).primaryProfileId();
    final done =
        await ref
            .read(settingsRepositoryProvider)
            .read(SettingKeys.onboardingComplete) ==
        'true';
    return Session(profileId: id, onboarded: id != null && done);
  }

  /// Writes the onboarding choices and enters the app.
  Future<void> completeOnboarding(OnboardingChoices choices) async {
    final id = await ref
        .read(onboardingServiceProvider)
        .complete(choices, today: ref.read(todayProvider));
    state = AsyncData(Session(profileId: id, onboarded: true));
  }
}

final sessionProvider = AsyncNotifierProvider<SessionNotifier, Session>(
  SessionNotifier.new,
  retry: _noRetry,
);

/// The active profile. Only read below the startup gate, after onboarding.
final profileIdProvider = Provider<String>(
  (ref) => ref.watch(sessionProvider).requireValue.profileId!,
);

final integrityServiceProvider = Provider<LedgerIntegrityService>(
  (ref) => LedgerIntegrityService(ref.watch(dbProvider)),
);

/// The ledger check run once per app start, in the background (it never
/// blocks the UI and never repairs anything). A failure is shown as a
/// banner with details; the app stays usable (product decision,
/// 2026-11-21) because every new write is validated on its own.
final startupIntegrityProvider = FutureProvider<IntegrityReport>(
  (ref) => ref
      .watch(integrityServiceProvider)
      .check(depth: IntegrityCheckDepth.ledgerOnly),
  retry: _noRetry,
);
