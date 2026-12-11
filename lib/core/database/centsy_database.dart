import 'dart:async';
import 'dart:io';

import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import 'centsy_database.steps.dart';
import 'coded_enum_converter.dart';
import 'database_key_store.dart';
import 'encrypted_database.dart';
import 'tables/tables.dart';

part 'centsy_database.g.dart';

/// The Centsy local database. See docs/DATABASE_SCHEMA.md.
///
/// Schema changes: bump [schemaVersion], run
/// `dart run drift_dev make-migrations`, implement the generated step, and
/// commit the new `drift_schemas/` snapshot. Never edit a released snapshot.
@DriftDatabase(
  tables: [
    CurrencyTable,
    ProfileTable,
    AccountTable,
    CategoryTable,
    TransactionTable,
    ReconciliationTable,
    LedgerEntryTable,
    AppSettingTable,
    BudgetTable,
    BudgetLineTable,
    GoalTable,
    GoalAllocationTable,
    RecurringTemplateTable,
    DebtTable,
    ExchangeRateTable,
    AttachmentTable,
    AttachmentContentTable,
    SyncOutboxTable,
    SyncStateTable,
    SyncConflictTable,
    SyncBaseTable,
  ],
  include: {'schema_triggers.drift', 'sync_triggers.drift'},
)
class CentsyDatabase extends _$CentsyDatabase {
  CentsyDatabase(super.e);

  /// Opens the production database (encrypted, background isolate, with the
  /// pre-migration guard).
  static Future<CentsyDatabase> open(
    File file,
    DatabaseKeyStore keyStore,
  ) async {
    final executor = await openEncryptedDatabase(
      file,
      keyStore,
      appSchemaVersion: latestSchemaVersion,
    );
    final db = CentsyDatabase(executor);
    // Open eagerly so migration failures surface at startup, not on a later
    // query. Key/version failures were already thrown by the preflight.
    try {
      await db.customSelect('SELECT 1').get();
    } catch (_) {
      await db.close().catchError((Object _) {});
      rethrow;
    }
    return db;
  }

  static const latestSchemaVersion = 12;

  @override
  int get schemaVersion => latestSchemaVersion;

  /// Closes the connection without waiting on paused query listeners.
  ///
  /// Drift's own close first ends every query stream and waits until each
  /// listener has taken that end. Riverpod pauses the providers nothing
  /// watches (the screens are gone while the app reopens after a restore,
  /// and behind the app lock), and a paused listener takes nothing, so the
  /// close never finished and the app stayed on "Opening Centsy" (found
  /// on a phone, M7.5). The streams still end once their listeners resume
  /// or go; the connection closes now, so its file can be swapped.
  @override
  Future<void> close() {
    // Ends the streams, then closes the connection again (a no-op by
    // then) and does Drift's own bookkeeping.
    unawaited(super.close().catchError((Object _) {}));
    return executor.close();
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    // Each step runs inside the pre-migration backup + integrity checks
    // (encrypted_database.dart, _verifyAfterMigration). Steps only add;
    // existing rows are never rewritten.
    onUpgrade: stepByStep(
      from1To2: (m, schema) async {
        // Budgets (M3.4).
        await m.createTable(schema.budgets);
        await m.createTable(schema.budgetLines);
        await m.createIndex(schema.budgetsProfile);
        await m.createIndex(schema.budgetLinesCategory);
        for (final trigger in [
          schema.budgetLinesCategoryInsert,
          schema.budgetLinesCategoryUpdate,
          schema.budgetLinesNoOverlapInsert,
          schema.budgetLinesNoOverlapUpdate,
          schema.budgetsCurrencyImmutable,
        ]) {
          await m.createTrigger(trigger);
        }
      },
      from2To3: (m, schema) async {
        // Savings goals (M3.5).
        await m.createTable(schema.savingsGoals);
        await m.createTable(schema.goalAllocations);
        await m.createIndex(schema.savingsGoalsProfile);
        await m.createIndex(schema.goalAllocationsGoal);
        for (final trigger in [
          schema.savingsGoalsLinkedAccountInsert,
          schema.savingsGoalsLinkedAccountUpdate,
          schema.savingsGoalsModeCurrencyImmutable,
          schema.goalAllocationsInsert,
          schema.goalAllocationsUpdate,
        ]) {
          await m.createTrigger(trigger);
        }
      },
      from3To4: (m, schema) async {
        // Recurring templates (M3.6). The two transaction columns are
        // added as nullable (ALTER TABLE ADD COLUMN), so every existing
        // row is unchanged.
        await m.createTable(schema.recurringTemplates);
        await m.createIndex(schema.recurringTemplatesProfile);
        await m.addColumn(
          schema.transactions,
          schema.transactions.recurringTemplateId,
        );
        await m.addColumn(
          schema.transactions,
          schema.transactions.recurringOccurrenceKey,
        );
        await m.createIndex(schema.transactionsRecurringOccurrence);
        for (final trigger in [
          schema.recurringTemplatesRefsInsert,
          schema.recurringTemplatesRefsUpdate,
          schema.transactionsRecurringInsert,
          schema.transactionsRecurringUpdate,
        ]) {
          await m.createTrigger(trigger);
        }
      },
      from4To5: (m, schema) async {
        // Debts (M4.1): metadata on existing receivable and loan accounts.
        // Nothing existing changes; older loans simply have no debt row.
        await m.createTable(schema.debts);
        await m.createIndex(schema.debtsProfile);
        for (final trigger in [
          schema.debtsAccountInsert,
          schema.debtsAccountUpdate,
        ]) {
          await m.createTrigger(trigger);
        }
      },
      from5To6: (m, schema) async {
        // Credit card payment reminders (M4.2): one nullable column
        // (ALTER TABLE ADD COLUMN), so every existing account is unchanged
        // and has no reminder.
        await m.addColumn(schema.accounts, schema.accounts.dueReminderDays);
      },
      from6To7: (m, schema) async {
        // Reconciliation (M4.3): a new table, and one nullable column on
        // ledger_entries (ALTER TABLE ADD COLUMN). Nothing could be
        // reconciled before (no code wrote `reconciled`), so the column's
        // CHECK holds for every existing row.
        await m.createTable(schema.reconciliations);
        await m.createIndex(schema.reconciliationsAccount);
        await m.createIndex(schema.reconciliationsOneOpen);
        await m.addColumn(
          schema.ledgerEntries,
          schema.ledgerEntries.reconciliationId,
        );
        await m.createIndex(schema.ledgerEntriesReconciliation);
        for (final trigger in [
          schema.reconciliationsAccountInsert,
          schema.reconciliationsAccountImmutable,
          schema.reconciliationsEntriesFirst,
          schema.ledgerEntriesReconciliationInsert,
          schema.ledgerEntriesReconciliationUpdate,
        ]) {
          await m.createTrigger(trigger);
        }
      },
      from7To8: (m, schema) async {
        // Exchange rates (M4.4): a new table and its index. Nothing
        // existing changes.
        await m.createTable(schema.exchangeRates);
        await m.createIndex(schema.exchangeRatesPairDay);
      },
      from8To9: (m, schema) async {
        // Attachments (M4.6): two new tables, their index and triggers.
        // Nothing existing changes.
        await m.createTable(schema.attachments);
        await m.createTable(schema.attachmentContents);
        await m.createIndex(schema.attachmentsTransaction);
        for (final trigger in [
          schema.attachmentsTransactionInsert,
          schema.attachmentsImmutable,
          schema.attachmentContentsInsert,
          schema.attachmentContentsNoUpdate,
        ]) {
          await m.createTrigger(trigger);
        }
      },
      from9To10: (m, schema) async {
        // Sync bookkeeping (M5.3, ADR-045): three local tables, an index
        // and the capture triggers. Nothing existing changes, and nothing
        // is captured until sync is turned on for a profile.
        await m.createTable(schema.syncOutbox);
        await m.createTable(schema.syncState);
        await m.createTable(schema.syncConflicts);
        await m.createIndex(schema.syncConflictsOpen);
        for (final trigger in [
          schema.syncCaptureProfilesInsert,
          schema.syncCaptureProfilesUpdate,
          schema.syncCaptureAccountsInsert,
          schema.syncCaptureAccountsUpdate,
          schema.syncCaptureCategoriesInsert,
          schema.syncCaptureCategoriesUpdate,
          schema.syncCaptureTransactionsInsert,
          schema.syncCaptureTransactionsUpdate,
          schema.syncCaptureDebtsInsert,
          schema.syncCaptureDebtsUpdate,
          schema.syncCaptureBudgetsInsert,
          schema.syncCaptureBudgetsUpdate,
          schema.syncCaptureSavingsGoalsInsert,
          schema.syncCaptureSavingsGoalsUpdate,
          schema.syncCaptureRecurringTemplatesInsert,
          schema.syncCaptureRecurringTemplatesUpdate,
          schema.syncCaptureReconciliationsInsert,
          schema.syncCaptureReconciliationsUpdate,
          schema.syncCaptureExchangeRatesInsert,
          schema.syncCaptureExchangeRatesUpdate,
          schema.syncCaptureLedgerEntriesInsert,
          schema.syncCaptureLedgerEntriesUpdate,
          schema.syncCaptureLedgerEntriesDelete,
          schema.syncCaptureBudgetLinesInsert,
          schema.syncCaptureBudgetLinesUpdate,
          schema.syncCaptureGoalAllocationsInsert,
          schema.syncCaptureGoalAllocationsUpdate,
          schema.syncCaptureAppSettingsInsert,
          schema.syncCaptureAppSettingsUpdate,
          schema.syncCaptureAppSettingsDelete,
        ]) {
          await m.createTrigger(trigger);
        }
      },
      from10To11: (m, schema) async {
        // Conflict settling (M5.4, ADR-047): the two sides' clock stamps,
        // two nullable columns (ALTER TABLE ADD COLUMN). Held items from
        // v10 have none and are left for review.
        await m.addColumn(schema.syncConflicts, schema.syncConflicts.localHlc);
        await m.addColumn(schema.syncConflicts, schema.syncConflicts.remoteHlc);
      },
      from11To12: (m, schema) async {
        // Field-by-field merge (M5.4c, ADR-049): a new local table of the
        // last agreed versions. Nothing existing changes; it fills as
        // records sync, and a record without one settles by the later
        // whole record as before.
        await m.createTable(schema.syncBase);
      },
    ),
    beforeOpen: (details) async {
      final fk = await customSelect('PRAGMA foreign_keys').getSingle();
      if (fk.data.values.first != 1) {
        throw StateError('foreign_keys must be ON for every connection');
      }
      await _syncCurrencies();
      if (details.hadUpgrade) await _verifyAfterMigration();
    },
  );

  /// Keeps the `currencies` reference table equal to the engine registry.
  /// Currencies are never deleted (rows may reference them).
  ///
  /// Writes only what is missing or differs, and never the code (M7.3): an
  /// upsert of every currency set each `code`, a parent key, so SQLite
  /// looked for referencing rows in every table on every start (postings
  /// have no index on their currency). That was 1 s of each start at 50,000
  /// transactions; now an unchanged registry writes nothing.
  Future<void> _syncCurrencies() async {
    final stored = {
      for (final r in await select(currencyTable).get()) r.code: r,
    };
    final missing = <CurrencyTableCompanion>[];
    final changed = <Currency>[];
    for (final c in Currencies.all) {
      final row = stored[c.code];
      if (row == null) {
        missing.add(
          CurrencyTableCompanion.insert(
            code: c.code,
            exponent: c.exponent,
            symbol: c.symbol,
            name: c.name,
          ),
        );
      } else if (row.exponent != c.exponent ||
          row.symbol != c.symbol ||
          row.name != c.name) {
        changed.add(c);
      }
    }
    if (missing.isEmpty && changed.isEmpty) return;
    await batch((b) {
      b.insertAll(currencyTable, missing);
      for (final c in changed) {
        b.update(
          currencyTable,
          CurrencyTableCompanion(
            exponent: Value(c.exponent),
            symbol: Value(c.symbol),
            name: Value(c.name),
          ),
          where: (t) => t.code.equals(c.code),
        );
      }
    });
  }

  Future<void> _verifyAfterMigration() async {
    final integrity = await customSelect('PRAGMA integrity_check').get();
    final fkViolations = await customSelect('PRAGMA foreign_key_check').get();
    if (integrity.length != 1 ||
        integrity.single.data.values.first != 'ok' ||
        fkViolations.isNotEmpty) {
      throw StateError('Post-migration integrity check failed');
    }
  }
}
