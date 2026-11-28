import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/database/centsy_database.dart';
import '../core/database/database_key_store.dart';
import '../features/accounts/application/account_service.dart';
import '../features/accounts/data/account_repository.dart';
import '../features/analytics/application/report_service.dart';
import '../features/app_lock/application/app_lock.dart';
import '../features/attachments/data/attachment_file_picker.dart';
import '../features/attachments/data/attachment_repository.dart';
import '../features/backup/application/backup_service.dart';
import '../features/backup/application/csv_export_service.dart';
import '../features/backup/application/data_transfer_service.dart';
import '../features/backup/data/data_file_dialogs.dart';
import '../features/budgets/application/budget_progress_service.dart';
import '../features/budgets/data/budget_repository.dart';
import '../features/categories/data/category_repository.dart';
import '../features/debts/application/debt_service.dart';
import '../features/debts/data/debt_repository.dart';
import '../features/entitlements/application/plan_providers.dart';
import '../features/entitlements/entitlement_service.dart';
import '../features/exchange_rates/application/currency_exchange_service.dart';
import '../features/exchange_rates/data/exchange_rate_repository.dart';
import '../features/goals/data/goal_repository.dart';
import '../features/ledger/application/financial_summary_service.dart';
import '../features/ledger/application/ledger_integrity_service.dart';
import '../features/ledger/application/ledger_service.dart';
import '../features/ledger/data/activity_query_repository.dart';
import '../features/ledger/data/ledger_query_repository.dart';
import '../features/ledger/data/ledger_repository.dart';
import '../features/onboarding/application/onboarding_service.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/reconciliation/application/reconciliation_service.dart';
import '../features/reconciliation/data/reconciliation_repository.dart';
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
    // The previous connection must be closed before its file is replaced
    // (Windows cannot rename an open file).
    final closing = ref.read(_databaseClosingProvider);
    await closing.pending;
    BackupService.applyPendingRestore(file);
    final db = await CentsyDatabase.open(
      file,
      ref.watch(databaseKeyStoreProvider),
    );
    ref.onDispose(() => closing.pending = db.close());
    return db;
  },
  // No automatic retries: these failures (missing key, newer version,
  // corruption) do not fix themselves; the user retries from the
  // error screen.
  retry: _noRetry,
);

Duration? _noRetry(int retryCount, Object error) => null;

/// The close of the last connection, awaited before the next one opens.
final class _DatabaseClosing {
  Future<void>? pending;
}

final _databaseClosingProvider = Provider<_DatabaseClosing>(
  (ref) => _DatabaseClosing(),
);

/// True while the database is closed and opened again (after a restore).
/// The app shows the splash meanwhile, so no screen reads a closed
/// connection.
final databaseReopeningProvider = NotifierProvider<DatabaseReopening, bool>(
  DatabaseReopening.new,
);

class DatabaseReopening extends Notifier<bool> {
  @override
  bool build() => false;

  /// Unmounts the app, closes the database, swaps in a restored copy if one
  /// is ready (BackupService.applyPendingRestore) and opens it again. An
  /// open failure shows the start-up error screen as usual.
  Future<void> reopen() async {
    state = true;
    try {
      // Let the splash replace the screens before the connection closes.
      await SchedulerBinding.instance.endOfFrame;
      ref.invalidate(databaseProvider);
      await ref.read(databaseProvider.future);
    } on Object {
      // Shown by the start-up gate (sessionProvider fails too).
    } finally {
      state = false;
    }
  }
}

/// A message to show once, as a toast, when the app is next on screen
/// (e.g. "Backup restored" after the app was reopened).
final appNoticeProvider = NotifierProvider<AppNotice, String?>(AppNotice.new);

class AppNotice extends Notifier<String?> {
  @override
  String? build() => null;

  void post(String message) => state = message;

  /// The message, cleared.
  String? take() {
    final m = state;
    state = null;
    return m;
  }
}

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
    entitlements: ref.watch(entitlementServiceProvider),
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

final debtRepositoryProvider = Provider<DebtRepository>(
  (ref) => DebtRepository(
    ref.watch(dbProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);

final debtServiceProvider = Provider<DebtService>(
  (ref) => DebtService(
    ref.watch(debtRepositoryProvider),
    ref.watch(accountRepositoryProvider),
    ref.watch(ledgerServiceProvider),
    ref.watch(ledgerRepositoryProvider),
  ),
);

final reconciliationRepositoryProvider = Provider<ReconciliationRepository>(
  (ref) => ReconciliationRepository(
    ref.watch(dbProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);

/// Files kept with transactions (M4.6, ADR-042).
final attachmentRepositoryProvider = Provider<AttachmentRepository>(
  (ref) => AttachmentRepository(
    ref.watch(dbProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);

/// The system's dialog for picking a photo or PDF to attach. Tests
/// override it with a fake.
final attachmentFilePickerProvider = Provider<AttachmentFilePicker>(
  (ref) => const FilePickerAttachmentPicker(),
);

/// [attachmentFilePickerProvider] whose dialog does not lock the app on
/// return (ADR-036).
final guardedAttachmentPickerProvider = Provider<AttachmentFilePicker>(
  (ref) => GuardedAttachmentFilePicker(
    ref.watch(attachmentFilePickerProvider),
    ref.read(appLockProvider.notifier).whileOwnDialog,
  ),
);

/// [dataFileDialogsProvider] whose dialogs do not lock the app on return
/// (ADR-036): saving a copy of an attachment.
final guardedFileDialogsProvider = Provider<DataFileDialogs>(
  (ref) => GuardedDataFileDialogs(
    ref.watch(dataFileDialogsProvider),
    ref.read(appLockProvider.notifier).whileOwnDialog,
  ),
);

/// Exchange rates (M4.4, ADR-040).
final exchangeRateRepositoryProvider = Provider<ExchangeRateRepository>(
  (ref) => ExchangeRateRepository(
    ref.watch(dbProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  ),
);

/// Currency exchanges that can keep their rate (M4.4, ADR-040).
final currencyExchangeServiceProvider = Provider<CurrencyExchangeService>(
  (ref) => CurrencyExchangeService(
    ref.watch(ledgerServiceProvider),
    ref.watch(exchangeRateRepositoryProvider),
  ),
);

/// Reconciliation (M4.3, ADR-039).
final reconciliationServiceProvider = Provider<ReconciliationService>(
  (ref) => ReconciliationService(
    ref.watch(reconciliationRepositoryProvider),
    ref.watch(ledgerRepositoryProvider),
    ref.watch(ledgerServiceProvider),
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

/// The system's open and save dialogs. Tests override it with a fake.
final dataFileDialogsProvider = Provider<DataFileDialogs>(
  (ref) => const FilePickerDataFileDialogs(),
);

/// Backups and exports through the file dialogs.
final dataTransferServiceProvider = Provider<DataTransferService>(
  (ref) => DataTransferService(
    backups: ref.watch(backupServiceProvider),
    // Coming back from a file dialog does not lock the app (ADR-036).
    dialogs: ref.watch(guardedFileDialogsProvider),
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

/// What the plan allows (FREEMIUM_STRATEGY §6): the plan of the signed-in
/// account's verified token (M6.2, ADR-056), Free otherwise. Limits are
/// enforced only when built with CENTSY_ENFORCE_LIMITS until Pro can be
/// bought (M6.3).
final entitlementServiceProvider = Provider<EntitlementService>(
  (ref) => EntitlementService(
    tier: ref.watch(planTierProvider),
    enforcesLimits: EntitlementService.enforcedInApp,
  ),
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
