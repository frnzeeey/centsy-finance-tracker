// Drift column checks reference their own getter by design.
// ignore_for_file: recursive_getters

// Centsy schema tables (v1; budgets added in v2; savings goals in v3;
// recurring templates in v4; debts in v5; card reminders in v6;
// reconciliations in v7; exchange rates in v8; attachments in v9; sync
// bookkeeping in v10).
// See docs/DATABASE_SCHEMA.md.
//
// Rules:
// * Enum columns store CodedEnum codes and carry a literal CHECK listing the
//   allowed codes. A test asserts each CHECK matches its enum.
// * Constraints that need other rows (currency immutability, category
//   nesting, entry/account currency match) are triggers in
//   ../schema_triggers.drift.
// * Timestamps are UTC epoch milliseconds set by the repository's Clock.
import 'package:centsy_engine/centsy_engine.dart';
import 'package:drift/drift.dart';

import '../coded_enum_converter.dart';

/// Columns shared by every synced table (CLOUD_SYNC_ARCHITECTURE).
mixin SyncRowColumns on Table {
  /// UUIDv7, lowercase canonical form.
  TextColumn get id => text().check(id.length.equals(36))();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt =>
      integer().check(updatedAt.isBiggerOrEqual(createdAt))();
  IntColumn get deletedAt => integer().nullable()();

  /// Local edit counter, bumped on every change.
  IntColumn get version => integer()
      .withDefault(const Constant(1))
      .check(version.isBiggerOrEqualValue(1))();

  /// Last version acknowledged by the server; null until synced.
  IntColumn get serverVersion => integer().nullable()();
}

/// Reference data seeded from the engine's `Currencies` registry.
@DataClassName('CurrencyRow')
class CurrencyTable extends Table {
  @override
  String get tableName => 'currencies';

  TextColumn get code => text().check(code.length.equals(3))();
  IntColumn get exponent => integer().check(exponent.isBetweenValues(0, 4))();
  TextColumn get symbol => text()();
  TextColumn get name => text()();

  @override
  Set<Column<Object>> get primaryKey => {code};
}

@DataClassName('ProfileRow')
class ProfileTable extends Table with SyncRowColumns {
  @override
  String get tableName => 'profiles';

  TextColumn get displayName => text().nullable()();
  TextColumn get baseCurrency => text().references(CurrencyTable, #code)();
  TextColumn get remoteUserId => text().nullable().unique()();
  BoolColumn get cloudEnabled => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('AccountRow')
@TableIndex(
  name: 'accounts_profile_order',
  columns: {#profileId, #isArchived, #sortOrder},
)
class AccountTable extends Table with SyncRowColumns {
  @override
  String get tableName => 'accounts';

  TextColumn get profileId => text().references(ProfileTable, #id)();
  TextColumn get name =>
      text().check(name.trim().length.isBetweenValues(1, 100))();
  TextColumn get kind =>
      text().map(const CodedEnumConverter(AccountKind.values))();
  TextColumn get accountClass =>
      text().map(const CodedEnumConverter(AccountClass.values))();

  /// Immutable once the account has entries (trigger).
  TextColumn get currencyCode => text().references(CurrencyTable, #code)();
  TextColumn get institution => text().nullable()();
  TextColumn get icon => text().nullable()();

  /// ARGB32.
  IntColumn get color => integer().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  TextColumn get notes => text().nullable()();
  BoolColumn get includeInNetWorth =>
      boolean().withDefault(const Constant(true))();
  BoolColumn get isSpendable => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  // Credit cards only.
  IntColumn get creditLimitMinor => integer().nullable()();
  IntColumn get statementDay => integer().nullable()();
  IntColumn get dueDay => integer().nullable()();

  /// Days before each payment due date to remind (0: on the day); null:
  /// no reminder. Credit cards only (schema v6, M4.2). A column CHECK, so
  /// the migration adds it with ALTER TABLE.
  IntColumn get dueReminderDays => integer().nullable().customConstraint(
    "NULL CHECK (due_reminder_days IS NULL OR (kind = 'credit_card' AND "
    'due_reminder_days BETWEEN 0 AND 30))',
  )();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (kind IN ('cash','bank','ewallet','savings','investment',"
        "'receivable','other_asset','credit_card','loan','other_liability'))",
    "CHECK ((account_class = 'asset' AND kind IN ('cash','bank','ewallet','savings',"
        "'investment','receivable','other_asset')) OR (account_class = 'liability' "
        "AND kind IN ('credit_card','loan','other_liability')))",
    "CHECK (kind = 'credit_card' OR (credit_limit_minor IS NULL AND "
        'statement_day IS NULL AND due_day IS NULL))',
    'CHECK (credit_limit_minor IS NULL OR credit_limit_minor >= 0)',
    'CHECK (statement_day IS NULL OR statement_day BETWEEN 1 AND 31)',
    'CHECK (due_day IS NULL OR due_day BETWEEN 1 AND 31)',
    'CHECK (color IS NULL OR color BETWEEN 0 AND 4294967295)',
    'CHECK (notes IS NULL OR length(notes) <= 1000)',
    'CHECK (institution IS NULL OR length(institution) <= 100)',
  ];
}

@DataClassName('CategoryRow')
@TableIndex(
  name: 'categories_profile_kind',
  columns: {#profileId, #kind, #isArchived},
)
class CategoryTable extends Table with SyncRowColumns {
  @override
  String get tableName => 'categories';

  TextColumn get profileId => text().references(ProfileTable, #id)();

  /// One level of nesting max, same kind and profile (trigger).
  TextColumn get parentId => text().nullable().references(CategoryTable, #id)();
  TextColumn get name =>
      text().check(name.trim().length.isBetweenValues(1, 100))();
  TextColumn get kind =>
      text().map(const CodedEnumConverter(CategoryKind.values))();
  TextColumn get systemKey => text().nullable().map(
    const NullAwareTypeConverter.wrap(
      CodedEnumConverter(SystemCategoryKey.values),
    ),
  )();
  TextColumn get icon => text().nullable()();
  IntColumn get color => integer().nullable()();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (kind IN ('income','expense','equity'))",
    "CHECK (system_key IS NULL OR system_key IN ('opening_balance',"
        "'adjustment','fx_clearing'))",
    // Equity categories exist only as system categories, and vice versa.
    "CHECK ((kind = 'equity') = (system_key IS NOT NULL))",
    'CHECK (system_key IS NULL OR parent_id IS NULL)',
    'CHECK (parent_id IS NULL OR parent_id <> id)',
    'CHECK (color IS NULL OR color BETWEEN 0 AND 4294967295)',
    'UNIQUE (profile_id, system_key)',
  ];
}

@DataClassName('TransactionRow')
@TableIndex(
  name: 'transactions_profile_date',
  columns: {#profileId, #occurredOn},
)
@TableIndex(name: 'transactions_refund_of', columns: {#refundOfId})
// Schema v4 (M3.6): at most one transaction per recurring occurrence.
@TableIndex(
  name: 'transactions_recurring_occurrence',
  columns: {#recurringOccurrenceKey},
  unique: true,
)
class TransactionTable extends Table with SyncRowColumns {
  @override
  String get tableName => 'transactions';

  TextColumn get profileId => text().references(ProfileTable, #id)();
  TextColumn get type =>
      text().map(const CodedEnumConverter(TransactionType.values))();

  /// Financial calendar date `YYYY-MM-DD` (user's local date).
  TextColumn get occurredOn => text()();

  /// Optional local time `HH:MM`.
  TextColumn get occurredTime => text().nullable()();
  TextColumn get payee => text().nullable()();
  TextColumn get memo => text().nullable()();
  TextColumn get status => text()
      .map(const CodedEnumConverter(TransactionStatus.values))
      .withDefault(const Constant('posted'))();
  TextColumn get refundOfId =>
      text().nullable().references(TransactionTable, #id)();

  /// The recurring template this occurrence came from (schema v4, M3.6).
  TextColumn get recurringTemplateId =>
      text().nullable().references(RecurringTemplateTable, #id)();

  /// `template_id:YYYY-MM-DD` of the due date; UNIQUE, so an occurrence is
  /// recorded once. Kept when the transaction's own date is edited.
  /// Set together with [recurringTemplateId] (trigger).
  TextColumn get recurringOccurrenceKey => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (type IN ('income','expense','transfer','refund','adjustment',"
        "'opening_balance','card_payment','debt_lend','debt_collect',"
        "'debt_borrow','debt_repay','fx'))",
    "CHECK (status IN ('posted','pending'))",
    // date() normalizes invalid dates (2026-02-30 -> 2026-03-02), so
    // equality rejects them.
    // IS (not =): date() returns NULL for garbage, and a NULL CHECK passes.
    'CHECK (length(occurred_on) = 10 AND date(occurred_on) IS occurred_on)',
    // SQLite's time() accepts 24:00, hence the explicit upper bound.
    'CHECK (occurred_time IS NULL OR (length(occurred_time) = 5 AND '
        "time(occurred_time || ':00') IS occurred_time || ':00' AND "
        "occurred_time < '24:00'))",
    'CHECK (payee IS NULL OR length(payee) <= 200)',
    'CHECK (memo IS NULL OR length(memo) <= 1000)',
    "CHECK (refund_of_id IS NULL OR type = 'refund')",
    'CHECK (refund_of_id IS NULL OR refund_of_id <> id)',
  ];
}

/// Postings. Synced only as part of their transaction aggregate; they have
/// no sync columns of their own, and their deleted state is the parent's.
/// Editing a transaction replaces its entries atomically.
///
/// [occurredOn] and [isLive] are copies of the parent transaction's date and
/// "not deleted" state so balances are a range read of a partial covering
/// index, without a join (ADR-020). Triggers reject any mismatch and
/// propagate changes from `transactions`; they cannot drift.
@DataClassName('LedgerEntryRow')
@TableIndex(name: 'ledger_entries_account', columns: {#accountId})
@TableIndex(name: 'ledger_entries_category', columns: {#categoryId})
class LedgerEntryTable extends Table {
  @override
  String get tableName => 'ledger_entries';

  TextColumn get id => text().check(id.length.equals(36))();
  TextColumn get transactionId =>
      text().references(TransactionTable, #id, onDelete: KeyAction.cascade)();
  IntColumn get lineNo => integer().check(lineNo.isBiggerOrEqualValue(0))();
  TextColumn get accountId => text().nullable().references(AccountTable, #id)();
  TextColumn get categoryId =>
      text().nullable().references(CategoryTable, #id)();

  /// Signed, debit-positive minor units (FINANCIAL_ENGINE §2).
  IntColumn get amountMinor => integer()();
  TextColumn get currencyCode => text().references(CurrencyTable, #code)();
  TextColumn get memo => text().nullable()();
  TextColumn get clearStatus => text()
      .map(const CodedEnumConverter(ClearStatus.values))
      .withDefault(const Constant('uncleared'))();

  /// Copy of `transactions.occurred_on` (trigger-enforced).
  TextColumn get occurredOn => text()();

  /// Copy of `transactions.deleted_at IS NULL` (trigger-enforced).
  BoolColumn get isLive => boolean()();

  /// The completed reconciliation that matched this posting; set exactly
  /// when it is `reconciled` (schema v7, M4.3, ADR-039). Last, with a
  /// column CHECK, because the migration adds it with ALTER TABLE; triggers
  /// keep it on a completed reconciliation of the same account.
  TextColumn get reconciliationId => text().nullable().customConstraint(
    'NULL REFERENCES reconciliations(id) CHECK ((reconciliation_id IS NULL) '
    "= (clear_status <> 'reconciled'))",
  )();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK ((account_id IS NULL) <> (category_id IS NULL))',
    'CHECK (amount_minor <> 0)',
    "CHECK (clear_status IN ('uncleared','cleared','reconciled'))",
    // Only balance-sheet postings can be cleared/reconciled.
    "CHECK (account_id IS NOT NULL OR clear_status = 'uncleared')",
    'CHECK (memo IS NULL OR length(memo) <= 500)',
    'UNIQUE (transaction_id, line_no)',
  ];
}

@DataClassName('AppSettingRow')
class AppSettingTable extends Table {
  @override
  String get tableName => 'app_settings';

  TextColumn get key => text().check(key.length.isBetweenValues(1, 100))();

  /// `device` (never synced) or `profile` (synced).
  TextColumn get scope => text()();
  TextColumn get value => text()();
  IntColumn get updatedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {key};

  @override
  List<String> get customConstraints => [
    "CHECK (scope IN ('device','profile'))",
  ];
}

/// A spending plan (schema v2, M3.4). Free: one monthly budget per profile;
/// weekly/custom periods and rollover are Pro and not offered yet.
@DataClassName('BudgetRow')
@TableIndex(name: 'budgets_profile', columns: {#profileId, #isArchived})
class BudgetTable extends Table with SyncRowColumns {
  @override
  String get tableName => 'budgets';

  TextColumn get profileId => text().references(ProfileTable, #id)();
  TextColumn get name =>
      text().check(name.trim().length.isBetweenValues(1, 100))();
  TextColumn get periodType =>
      text().map(const CodedEnumConverter(BudgetPeriodType.values))();

  /// First day the budget applies (`YYYY-MM-DD`); earlier periods show no
  /// budget.
  TextColumn get startsOn => text()();

  /// Limits are in this currency; fixed once the budget has lines (trigger).
  TextColumn get currencyCode => text().references(CurrencyTable, #code)();
  BoolColumn get rollover => boolean().withDefault(const Constant(false))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (period_type IN ('monthly','weekly','custom'))",
    'CHECK (length(starts_on) = 10 AND date(starts_on) IS starts_on)',
  ];
}

/// A budget's limit for one expense category (with its subcategories).
/// Lines of one budget never overlap: not the same category twice, nor a
/// category and its subcategory (trigger), so spending counts once.
/// Removing a line soft-deletes it; setting it again revives the row (the
/// UNIQUE pair includes deleted lines).
@DataClassName('BudgetLineRow')
@TableIndex(name: 'budget_lines_category', columns: {#categoryId})
class BudgetLineTable extends Table with SyncRowColumns {
  @override
  String get tableName => 'budget_lines';

  TextColumn get budgetId => text().references(BudgetTable, #id)();
  TextColumn get categoryId => text().references(CategoryTable, #id)();

  /// Per period, in the budget's currency.
  IntColumn get limitMinor => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (limit_minor > 0)',
    'UNIQUE (budget_id, category_id)',
  ];
}

/// A savings goal (schema v3, M3.5). Progress is a linked asset account's
/// balance, or the sum of its [GoalAllocationTable] earmarks.
@DataClassName('GoalRow')
@TableIndex(name: 'savings_goals_profile', columns: {#profileId, #status})
class GoalTable extends Table with SyncRowColumns {
  @override
  String get tableName => 'savings_goals';

  TextColumn get profileId => text().references(ProfileTable, #id)();
  TextColumn get name =>
      text().check(name.trim().length.isBetweenValues(1, 100))();
  IntColumn get targetMinor => integer()();
  TextColumn get currencyCode => text().references(CurrencyTable, #code)();

  /// Optional `YYYY-MM-DD` to reach the target by.
  TextColumn get targetOn => text().nullable()();
  TextColumn get mode =>
      text().map(const CodedEnumConverter(GoalMode.values))();

  /// Set iff [mode] is linked_account: an asset account of the same profile
  /// and currency (trigger).
  TextColumn get linkedAccountId =>
      text().nullable().references(AccountTable, #id)();
  TextColumn get status =>
      text().map(const CodedEnumConverter(GoalStatus.values))();
  TextColumn get icon => text().nullable()();
  IntColumn get color => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (target_minor > 0)',
    "CHECK (mode IN ('linked_account','allocations'))",
    "CHECK (status IN ('active','achieved','archived'))",
    "CHECK ((mode = 'linked_account') = (linked_account_id IS NOT NULL))",
    'CHECK (target_on IS NULL OR (length(target_on) = 10 AND '
        'date(target_on) IS target_on))',
    'CHECK (color IS NULL OR color BETWEEN 0 AND 4294967295)',
  ];
}

/// Money set aside for an allocations-mode goal: positive adds, negative
/// takes back. **Earmarks only: never part of the ledger.** The live total
/// of a goal can never go below zero (trigger).
@DataClassName('GoalAllocationRow')
@TableIndex(name: 'goal_allocations_goal', columns: {#goalId})
class GoalAllocationTable extends Table with SyncRowColumns {
  @override
  String get tableName => 'goal_allocations';

  TextColumn get goalId => text().references(GoalTable, #id)();
  IntColumn get amountMinor => integer()();
  TextColumn get occurredOn => text()();
  TextColumn get note => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (amount_minor <> 0)',
    'CHECK (length(occurred_on) = 10 AND date(occurred_on) IS occurred_on)',
    'CHECK (note IS NULL OR length(note) <= 200)',
  ];
}

/// A recurring transaction (schema v4, M3.6): what to record and when.
///
/// One line, in user terms (like the Add screen), not postings: each
/// occurrence is built by the engine's JournalBuilder at the time it is
/// recorded, so it is validated against the accounts and categories as
/// they are then (ADR-030).
///
/// [nextDueOn] is the cursor: the first occurrence not yet generated (null
/// once the schedule has ended). Occurrences get deterministic ids, so
/// generating twice writes nothing new (FINANCIAL_ENGINE §3, recurring).
@DataClassName('RecurringTemplateRow')
@TableIndex(name: 'recurring_templates_profile', columns: {#profileId})
class RecurringTemplateTable extends Table with SyncRowColumns {
  @override
  String get tableName => 'recurring_templates';

  TextColumn get profileId => text().references(ProfileTable, #id)();
  TextColumn get name =>
      text().check(name.trim().length.isBetweenValues(1, 100))();

  /// expense, income or transfer.
  TextColumn get type =>
      text().map(const CodedEnumConverter(TransactionType.values))();

  /// The account money leaves (expense, transfer) or arrives in (income).
  TextColumn get accountId => text().references(AccountTable, #id)();

  /// Transfers only: where the money goes.
  TextColumn get toAccountId =>
      text().nullable().references(AccountTable, #id)();

  /// Expense and income only: an expense or income category.
  TextColumn get categoryId =>
      text().nullable().references(CategoryTable, #id)();

  /// Positive, in [currencyCode] (the accounts' currency, trigger).
  IntColumn get amountMinor => integer()();
  TextColumn get currencyCode => text().references(CurrencyTable, #code)();
  TextColumn get payee => text().nullable()();
  TextColumn get memo => text().nullable()();

  /// RRULE subset text (engine `RecurrenceRule`).
  TextColumn get rule => text()();
  TextColumn get startsOn => text()();
  TextColumn get endsOn => text().nullable()();
  TextColumn get nextDueOn => text().nullable()();

  /// Record each occurrence automatically on its date; otherwise it waits
  /// for the user to record or skip it.
  BoolColumn get autoPost => boolean().withDefault(const Constant(false))();

  /// Days before the due date to remind (0 = on the day); null = none.
  IntColumn get remindDaysBefore => integer().nullable()();
  BoolColumn get isPaused => boolean().withDefault(const Constant(false))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (type IN ('expense','income','transfer'))",
    "CHECK ((type = 'transfer') = (to_account_id IS NOT NULL))",
    "CHECK ((type = 'transfer') = (category_id IS NULL))",
    'CHECK (to_account_id IS NULL OR to_account_id <> account_id)',
    'CHECK (amount_minor > 0)',
    'CHECK (payee IS NULL OR length(payee) <= 200)',
    'CHECK (memo IS NULL OR length(memo) <= 1000)',
    "CHECK (length(rule) BETWEEN 6 AND 200 AND rule LIKE 'FREQ=%')",
    'CHECK (length(starts_on) = 10 AND date(starts_on) IS starts_on)',
    'CHECK (ends_on IS NULL OR (length(ends_on) = 10 AND '
        'date(ends_on) IS ends_on AND ends_on >= starts_on))',
    'CHECK (next_due_on IS NULL OR (length(next_due_on) = 10 AND '
        'date(next_due_on) IS next_due_on AND next_due_on >= starts_on))',
    'CHECK (remind_days_before IS NULL OR remind_days_before BETWEEN 0 AND 30)',
  ];
}

/// A debt (schema v5, M4.1): who owes whom, on top of the account that
/// holds it (ADR-007). Money owed to you is a receivable, money you owe a
/// loan (trigger). The amounts lent, borrowed and repaid are never stored
/// here: they are the account's postings (ADR-037).
@DataClassName('DebtRow')
@TableIndex(name: 'debts_profile', columns: {#profileId})
class DebtTable extends Table with SyncRowColumns {
  @override
  String get tableName => 'debts';

  TextColumn get profileId => text().references(ProfileTable, #id)();

  /// The receivable or loan account; one debt per account, ever.
  TextColumn get accountId => text().unique().references(AccountTable, #id)();
  TextColumn get direction =>
      text().map(const CodedEnumConverter(DebtDirection.values))();

  /// The person or lender; also the account's name.
  TextColumn get counterparty =>
      text().check(counterparty.trim().length.isBetweenValues(1, 100))();

  /// Yearly rate for reference, in basis points (1250 = 12.5 %).
  IntColumn get interestRateBps => integer().nullable()();

  /// Optional `YYYY-MM-DD` the money should be back by.
  TextColumn get dueOn => text().nullable()();
  TextColumn get notes => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    "CHECK (direction IN ('owed_to_me','i_owe'))",
    'CHECK (interest_rate_bps IS NULL OR '
        'interest_rate_bps BETWEEN 0 AND 100000)',
    'CHECK (due_on IS NULL OR (length(due_on) = 10 AND '
        'date(due_on) IS due_on))',
    'CHECK (notes IS NULL OR length(notes) <= 1000)',
  ];
}

/// A statement the user checks an account against (schema v7, M4.3,
/// ADR-039). Completing it marks the entries cleared on or before
/// [statementOn] `reconciled` (`ledger_entries.reconciliation_id`).
/// At most one is in progress per account (partial unique index).
@DataClassName('ReconciliationRow')
@TableIndex(name: 'reconciliations_account', columns: {#accountId})
class ReconciliationTable extends Table with SyncRowColumns {
  @override
  String get tableName => 'reconciliations';

  TextColumn get profileId => text().references(ProfileTable, #id)();
  TextColumn get accountId => text().references(AccountTable, #id)();

  /// `YYYY-MM-DD` the statement closes on (entries dated on it count).
  TextColumn get statementOn => text()();

  /// What the statement says, in the account's currency and display terms
  /// (amount owed for a liability); may be negative.
  IntColumn get statementBalanceMinor => integer()();
  TextColumn get status =>
      text().map(const CodedEnumConverter(ReconciliationStatus.values))();

  /// UTC epoch ms; set exactly when completed.
  IntColumn get completedAt => integer().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (length(statement_on) = 10 AND date(statement_on) IS statement_on)',
    "CHECK (status IN ('in_progress','completed'))",
    "CHECK ((status = 'completed') = (completed_at IS NOT NULL))",
  ];
}

/// A rate the user stored (schema v8, M4.4, ADR-040): 1 [baseCode] =
/// [rate] [quoteCode] from [asOf] on. Totals convert at the most recent
/// rate on or before their date, in either direction (engine `RateBook`).
/// At most one live rate per pair and day (partial unique index).
@DataClassName('ExchangeRateRow')
class ExchangeRateTable extends Table with SyncRowColumns {
  @override
  String get tableName => 'exchange_rates';

  TextColumn get profileId => text().references(ProfileTable, #id)();
  TextColumn get baseCode => text().references(CurrencyTable, #code)();
  TextColumn get quoteCode => text().references(CurrencyTable, #code)();

  /// Positive decimal text in one spelling (`ExchangeRate.rateText`): no
  /// sign, no leading or trailing zeros, at most 18 significant digits.
  TextColumn get rate => text()();

  /// `YYYY-MM-DD` the rate applies from.
  TextColumn get asOf => text()();

  /// Where it came from: only `manual` (typed, or taken from an exchange)
  /// until rates can be fetched.
  TextColumn get source => text().withDefault(const Constant('manual'))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (base_code <> quote_code)',
    'CHECK (length(as_of) = 10 AND date(as_of) IS as_of)',
    "CHECK (source IN ('manual'))",
    // Digits with at most one inner point, not zero, no leading zero
    // except before the point, no trailing fractional zero.
    'CHECK (length(rate) BETWEEN 1 AND 40 '
        "AND rate NOT GLOB '*[^0-9.]*' "
        "AND rate GLOB '[0-9]*' "
        "AND rate NOT GLOB '*.' "
        "AND rate NOT GLOB '*.*.*' "
        "AND rate GLOB '*[1-9]*' "
        "AND (rate NOT GLOB '0*' OR rate GLOB '0.*') "
        "AND NOT (rate GLOB '*.*' AND rate GLOB '*0'))",
  ];
}

/// A file kept with a transaction (schema v9, M4.6, ADR-042): a receipt
/// photo or a PDF. Only the description is here; the bytes are in
/// [AttachmentContentTable], inside the same encrypted database, so they
/// are encrypted, backed up and restored with everything else. The
/// description and the bytes never change after adding (only the name
/// can); removing soft-deletes this row and deletes the bytes.
@DataClassName('AttachmentRow')
@TableIndex(name: 'attachments_transaction', columns: {#transactionId})
class AttachmentTable extends Table with SyncRowColumns {
  @override
  String get tableName => 'attachments';

  TextColumn get profileId => text().references(ProfileTable, #id)();
  TextColumn get transactionId => text().references(TransactionTable, #id)();

  /// What the user sees ("receipt.jpg"): a name, never a path.
  TextColumn get fileName => text()();

  /// Read from the bytes when added, never from the name.
  TextColumn get mimeType => text()();
  IntColumn get sizeBytes => integer()();

  /// SHA-256 of the bytes, lowercase hex; checked whenever they are read.
  TextColumn get sha256 => text()();

  /// Where the bytes are stored in the cloud (Phase 5); null until then.
  TextColumn get remoteKey => text().nullable()();

  /// Only `local` until cloud sync uploads files.
  TextColumn get uploadState => text().withDefault(const Constant('local'))();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    'CHECK (length(trim(file_name)) BETWEEN 1 AND 255 '
        r"AND file_name NOT GLOB '*[/\]*' "
        // No control characters (GLOB has no escapes, hence char()).
        "AND file_name NOT GLOB '*[' || char(1) || '-' || char(31) "
        "|| char(127) || ']*')",
    "CHECK (mime_type IN ('image/jpeg','image/png','image/webp',"
        "'image/gif','image/heic','application/pdf'))",
    'CHECK (size_bytes BETWEEN 1 AND 10485760)',
    "CHECK (length(sha256) = 64 AND sha256 NOT GLOB '*[^0-9a-f]*')",
    "CHECK (upload_state IN ('local'))",
  ];
}

/// The bytes of an attachment (schema v9). Local only: never synced as a
/// row (Phase 5 uploads the file itself). Exists exactly while its
/// attachment is live (data check); written once, never updated.
@DataClassName('AttachmentContentRow')
class AttachmentContentTable extends Table {
  @override
  String get tableName => 'attachment_contents';

  TextColumn get attachmentId => text().references(AttachmentTable, #id)();
  BlobColumn get bytes => blob()();

  @override
  Set<Column<Object>> get primaryKey => {attachmentId};
}

/// Records changed on this device and not yet confirmed by the server
/// (schema v10, M5.3, ADR-045). Triggers add a row, in the same SQLite
/// transaction as the change, whenever a synced record of a profile with
/// sync on changes; the payload is read from the record when it is sent,
/// so several edits become one change. Local only.
@DataClassName('SyncOutboxRow')
class SyncOutboxTable extends Table {
  @override
  String get tableName => 'sync_outbox';

  IntColumn get seq => integer().autoIncrement()();
  TextColumn get entity => text()();
  TextColumn get entityId => text()();

  /// Bumped by every change of the record; compared with [sentGeneration]
  /// to know whether it changed again while a push was in flight.
  IntColumn get generation => integer()
      .withDefault(const Constant(1))
      .check(generation.isBiggerOrEqualValue(1))();

  /// `pending` (to push), `conflict` (held for review, M5.4) or `rejected`
  /// (the server refused it; a new edit retries it).
  TextColumn get state => text().withDefault(const Constant('pending'))();

  /// The change sent but not yet answered: resent byte for byte (same
  /// change id) until an answer arrives, so a lost answer is never applied
  /// twice or mistaken for a newer edit.
  TextColumn get sentChangeId => text().nullable()();
  IntColumn get sentGeneration => integer().nullable()();
  TextColumn get sentChange => text().nullable()();

  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();

  @override
  List<String> get customConstraints => [
    // The sync entities (CLOUD_SYNC_ARCHITECTURE section 2); the server
    // also knows `attachment` and `device`, not captured yet (ADR-045).
    // Literal: the migration snapshot cannot read a constant.
    "CHECK (entity IN ('profile','account','category','transaction',"
        "'debt','budget','savings_goal','goal_allocation',"
        "'recurring_template','reconciliation','exchange_rate',"
        "'settings'))",
    'CHECK (length(entity_id) = 36)',
    "CHECK (state IN ('pending','conflict','rejected'))",
    'CHECK ((sent_change_id IS NULL) = (sent_change IS NULL) AND '
        '(sent_change IS NULL) = (sent_generation IS NULL))',
    'UNIQUE (entity, entity_id)',
  ];
}

/// Sync bookkeeping, key/value (schema v10): `device_id`, `pull_cursor`,
/// `hlc`, `last_success_at`, `resync_required`, `settings_server_version`,
/// and `applying_remote`, present only inside the transaction that writes
/// what the server sent (the capture triggers skip those writes). Local.
@DataClassName('SyncStateRow')
class SyncStateTable extends Table {
  @override
  String get tableName => 'sync_state';

  TextColumn get key => text().check(key.length.isBetweenValues(1, 100))();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// Changes that could not simply sync (schema v10): a `conflict` (made
/// from an older version than the server's), `rejected` by the server, or
/// a pulled record that could not be `apply_failed` here. Kept with both
/// sides until resolved (M5.4, ADR-047: settled by itself or reviewed);
/// nothing is dropped silently. At most one unresolved per record (partial
/// unique index). Local.
@DataClassName('SyncConflictRow')
class SyncConflictTable extends Table {
  @override
  String get tableName => 'sync_conflicts';

  TextColumn get id => text().check(id.length.equals(36))();
  TextColumn get entity => text()();
  TextColumn get entityId => text()();
  TextColumn get kind => text()();

  /// The server's reason (rejected) or the local error (apply_failed).
  TextColumn get reason => text().nullable()();

  /// JSON; null for a deletion.
  TextColumn get localPayload => text().nullable()();
  TextColumn get remotePayload => text().nullable()();
  IntColumn get remoteVersion => integer().nullable()();
  BoolColumn get remoteDeleted =>
      boolean().withDefault(const Constant(false))();
  IntColumn get detectedAt => integer()();
  IntColumn get resolvedAt => integer().nullable()();
  TextColumn get resolution => text().nullable()();

  /// The hybrid logical clock stamps of the two sides (schema v11, M5.4):
  /// which edit came later, for the entities settled by it (ADR-047).
  /// Last: the migration adds them with ALTER TABLE.
  TextColumn get localHlc => text().nullable()();
  TextColumn get remoteHlc => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<String> get customConstraints => [
    // The sync entities (CLOUD_SYNC_ARCHITECTURE section 2); the server
    // also knows `attachment` and `device`, not captured yet (ADR-045).
    // Literal: the migration snapshot cannot read a constant.
    "CHECK (entity IN ('profile','account','category','transaction',"
        "'debt','budget','savings_goal','goal_allocation',"
        "'recurring_template','reconciliation','exchange_rate',"
        "'settings'))",
    'CHECK (length(entity_id) = 36)',
    "CHECK (kind IN ('conflict','rejected','apply_failed'))",
    'CHECK ((resolved_at IS NULL) = (resolution IS NULL))',
  ];
}

/// The last version of a record both sides agreed on (schema v12, M5.4c,
/// ADR-049): the server's payload at [serverVersion], saved when a push of
/// the record is applied or a pulled version is written here, and removed
/// with the record's deletion. Kept only for the records whose conflicts
/// settle by themselves, so such a conflict merges field by field: a field
/// changed on one side keeps that change. Local; never sent.
@DataClassName('SyncBaseRow')
class SyncBaseTable extends Table {
  @override
  String get tableName => 'sync_base';

  TextColumn get entity => text()();
  TextColumn get entityId => text()();
  IntColumn get serverVersion => integer()();

  /// JSON, in the shape the record is sent in.
  TextColumn get payload => text()();

  @override
  Set<Column<Object>> get primaryKey => {entity, entityId};

  @override
  List<String> get customConstraints => [
    // The entities that settle by themselves (ADR-047), settings excepted
    // (merged per setting by its own time). Literal: the migration
    // snapshot cannot read a constant.
    "CHECK (entity IN ('profile','account','category','budget',"
        "'savings_goal','recurring_template','exchange_rate'))",
    'CHECK (length(entity_id) = 36)',
  ];
}
