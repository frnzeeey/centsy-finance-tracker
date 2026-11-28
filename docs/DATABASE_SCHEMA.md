# Centsy — Database Schema (v1 proposal)

**Engine:** SQLite via Drift. `PRAGMA foreign_keys = ON`, `journal_mode = WAL`.
**Status:** Schema **v1 implemented** (M2.2, 2026-11-21) for: currencies, profiles, accounts, categories, transactions, ledger_entries, app_settings. Code: `lib/core/database/tables/tables.dart`, triggers in `lib/core/database/schema_triggers.drift`, snapshot `drift_schemas/centsy/drift_schema_v1.json`. The other tables below are still **design** and arrive by migration in their milestones (marked _later_).

## 1. Conventions

| Convention | Rule |
|---|---|
| Primary keys | `id TEXT` UUIDv7 (time-ordered, globally unique, sync-safe, index-friendly) |
| Money | `amount_minor INTEGER NOT NULL` + `currency_code TEXT NOT NULL` |
| Calendar dates | `TEXT` `YYYY-MM-DD` (financial date) |
| Timestamps | `INTEGER` UTC epoch ms (`created_at`, `updated_at`, `deleted_at`) |
| Soft delete | `deleted_at INTEGER NULL` on every synced table |
| Sync metadata | `version INTEGER NOT NULL DEFAULT 1` (local edit counter) and `server_version INTEGER NULL` (last server-acknowledged version) on every synced table |
| Ownership | `profile_id TEXT NOT NULL` on every synced top-level table |
| Enums | `TEXT` with `CHECK (col IN (...))`. Readable in exports, migration-safe |
| Booleans | `INTEGER CHECK (col IN (0,1))` |

"Synced" tables are marked **[S]**. Local-only tables are marked **[L]**.

## 2. Tables

### profiles [S]
`id`, `display_name`, `base_currency`, `remote_user_id NULL`, `cloud_enabled`, timestamps.
One local profile exists from first launch (guest). Its UUID becomes the cloud profile ID on migration (CLOUD_SYNC §4).

### currencies [L, seeded]
`code PK` (ISO 4217), `exponent`, `symbol`, `name`. Reference data shipped with the app.

### accounts [S]
| Column | Notes |
|---|---|
| `id`, `profile_id` | |
| `name` | |
| `kind` | `cash, bank, ewallet, savings, credit_card, loan, receivable, investment, other_asset, other_liability` |
| `account_class` | `asset, liability`, derived from kind, CHECK-enforced consistent (stored so SQL can aggregate by class). Named `account_class`, not `class`: drift_dev's schema-test generator emits invalid Dart for a column called `class` |
| `currency_code` | FK currencies. **Immutable after first entry** |
| `institution`, `icon`, `color`, `sort_order`, `notes` | display |
| `include_in_net_worth`, `is_spendable`, `is_archived` | flags |
| `credit_limit_minor NULL`, `statement_day NULL`, `due_day NULL` | credit cards. Days 1..31; a day past a month's end falls on its last day (`CardCalculator`, ADR-038) |
| `due_reminder_days NULL` | credit cards (v6, M4.2): days before each payment due date to remind, 0..30; null = no reminder. A column CHECK (`kind = 'credit_card'`), so v6 adds it with `ALTER TABLE` |
Index: `(profile_id, is_archived, sort_order)`.

### categories [S]
`id`, `profile_id`, `parent_id NULL` (FK self, max depth 2), `name`, `kind` (`income, expense, equity`), `system_key NULL` (`opening_balance, adjustment, fx_clearing`; UNIQUE per profile), `icon`, `color`, `is_archived`, `sort_order`.
System equity categories are seeded per profile, hidden from pickers, and undeletable.

### transactions [S]
| Column | Notes |
|---|---|
| `id`, `profile_id` | |
| `type` | `income, expense, transfer, refund, adjustment, opening_balance, card_payment, debt_lend, debt_collect, debt_borrow, debt_repay, fx` |
| `occurred_on`, `occurred_time NULL` | financial date / optional local time |
| `payee NULL`, `memo NULL` | |
| `status` | `posted, pending`. Only `posted` is written: balances count every live posting, so occurrences awaiting confirmation are not stored as transactions (ADR-030) |
| `refund_of_id NULL` | FK transactions |
| `recurring_template_id NULL` | FK recurring_templates (schema v4, added by ALTER TABLE; null on older rows) |
| `recurring_occurrence_key NULL` | UNIQUE index `transactions_recurring_occurrence` (v4). `template_id:YYYY-MM-DD` of the due date; kept when the transaction's date is edited. Set together with the template id, of a template in the same profile (triggers) |
| `import_hash NULL` | duplicate detection for future imports (_later_) |
v1 indexes: `(profile_id, occurred_on)`, `(refund_of_id)`. v1 CHECKs: real calendar date (`date(x) IS x`), `HH:MM` time below `24:00`, payee ≤ 200, memo ≤ 1000, `refund_of_id` only on refunds and never to itself.

### ledger_entries [child of transactions; synced only inside the transaction aggregate]
Entries have **no sync columns** (no `created_at`, `deleted_at` or `version`). Their deleted state is the parent transaction's, and editing a transaction replaces its entries atomically. Balance queries join `transactions` to filter `deleted_at IS NULL` and `occurred_on`.

**Copies for read performance (M2.4, ADR-020):** `occurred_on` and `is_live` (= parent `deleted_at IS NULL`) are copied from the transaction. Triggers `ledger_entries_copy_check_insert`/`_update` reject mismatches, and `transactions_propagate_to_entries` updates them when the transaction's date or deletion changes. Partial covering indexes: `ledger_entries_live_account_balance (account_id, occurred_on, amount_minor) WHERE is_live = 1 AND account_id IS NOT NULL` and `ledger_entries_live_category_period (occurred_on, category_id, currency_code, amount_minor) WHERE is_live = 1 AND category_id IS NOT NULL`. A schema test asserts the queries use them.
| Column | Notes |
|---|---|
| `id`, `transaction_id` | FK transactions `ON DELETE CASCADE` (hard delete only at purge) |
| `line_no` | ordering within transaction |
| `account_id NULL` | FK accounts |
| `category_id NULL` | FK categories |
| `amount_minor`, `currency_code` | signed, debit-positive |
| `memo NULL` | per-split note |
| `clear_status` | `uncleared, cleared, reconciled` |
| `reconciliation_id NULL` | FK reconciliations (v7). Set exactly when `reconciled` (column CHECK; last column, added with `ALTER TABLE`). Partial index `ledger_entries_reconciliation` |
`CHECK ((account_id IS NULL) <> (category_id IS NULL))`
v1 indexes: `(account_id)`, `(category_id)`, and `UNIQUE (transaction_id, line_no)` (also serves transaction lookups). v1 CHECKs: exactly one target, `amount_minor <> 0`, category postings must stay `uncleared`, memo ≤ 500. Trigger: account postings must use the account's currency.
**Invariant L1 (Σ = 0 per currency per transaction)** cannot be expressed as a SQLite constraint. It is enforced by the single write path in the engine repository and verified by `LedgerIntegrityService`. Entries sync **as part of their transaction aggregate**, never independently.

> The master spec's `transaction_splits` table is intentionally replaced by multi-line category postings (ADR-005). `debt_payments` is replaced by ledger transactions against the debt's backing account (ADR-007).

### Triggers and partial indexes (v1, `schema_triggers.drift`; 11 triggers, plus 5 budget triggers in v2, 5 goal triggers in v3, 4 recurring triggers in v4, 2 debt triggers in v5 and 5 reconciliation triggers in v7)
| Trigger | Rule |
|---|---|
| `accounts_currency_class_immutable` | Account currency and class cannot change once it has entries |
| `ledger_entries_currency_insert` / `_update` | Account postings must use the account's currency |
| `categories_parent_insert` / `_update` | Parent must be top-level, non-system, same kind and profile. A category with children cannot become a child |
| `categories_kind_immutable` | Kind cannot change once the category has children or entries |
| `categories_system_no_delete` / `_no_soft_delete` | System categories cannot be deleted, soft-deleted or re-keyed |
| `ledger_entries_copy_check_insert` / `_update` | Entry `occurred_on`/`is_live` must equal the parent transaction |
| `transactions_propagate_to_entries` | Date or deletion changes on a transaction update its entries' copies |

Enum columns store stable codes (`CodedEnum.code` in the engine, e.g. `credit_card`), never Dart names. A CHECK on each column lists the allowed codes, and tests assert they match the enums.

### debts [S] (implemented in schema v5, M4.1a, ADR-037)
- `debts`: `id`, `profile_id`, `account_id` (UNIQUE FK, **including deleted rows**: one debt per account, ever; the receivable or loan account), `direction` (`owed_to_me, i_owe`), `counterparty` (1–100, also the account's name), `interest_rate_bps NULL` (0–100000; yearly, for reference), `due_on NULL` (valid date), `notes NULL` (≤ 1000). Index `debts_profile`.
- **No `original_principal_minor`** (planned originally). Every amount comes from the account's live postings: lent or borrowed = increases, repaid = decreases, interest = category postings of `debt_repay` / `debt_collect` transactions on the account. Repayment history is the ledger transactions on `account_id`.
- The currency is the account's.
- Deleting an unused account soft-deletes its debt in the same transaction.

| Trigger (v5) | Rule |
|---|---|
| `debts_account_insert` / `_update` | The account is a live account of the debt's profile: a `receivable` for `owed_to_me`, a `loan` for `i_owe`. The update trigger fires only when the account, direction or profile is written, so a debt whose account was archived or deleted can still be soft-deleted |

### budgets [S] / budget_lines [S] (implemented in schema v2, M3.4)
- `budgets`: `id`, `profile_id`, `name`, `period_type` (`monthly`; `weekly`/`custom` Pro), `starts_on` (valid `YYYY-MM-DD`; the first day of the month the budget was created, so earlier months show no budget), `currency_code`, `rollover` (Pro), `is_archived`. Index `budgets_profile (profile_id, is_archived)`.
- `budget_lines`: `id`, `budget_id`, `category_id`, `limit_minor` (CHECK > 0). UNIQUE `(budget_id, category_id)`, which **includes soft-deleted lines**. Removing a limit soft-deletes its line; setting it again revives the same row. Index `budget_lines_category`.
- One budget per profile for now, created together with its first line in the profile's base currency.
- Limits apply to every month from `starts_on`. **Limit history is not kept**: changing a limit also changes how past months are shown.

| Trigger (v2) | Rule |
|---|---|
| `budget_lines_category_insert` / `_update` | A line's category must be a live, non-system expense category of the budget's profile |
| `budget_lines_no_overlap_insert` / `_update` | Live lines of one budget must not overlap (the same category, or a category and its parent or child). Otherwise spending would count twice. Checked when a line is added, revived or moved |
| `budgets_currency_immutable` | A budget's currency cannot change once it has lines |

Not enforced: moving a category under a new parent (category editing, M3.9) could make two existing lines overlap. That screen must check for it.

### savings_goals [S] / goal_allocations [S] (implemented in schema v3, M3.5)
- `savings_goals`: `id`, `profile_id`, `name`, `target_minor` (> 0), `currency_code`, `target_on NULL` (valid date), `mode` (`linked_account, allocations`), `linked_account_id NULL` (set iff linked), `status` (`active, achieved, archived`), `icon`, `color`. Index `savings_goals_profile (profile_id, status)`.
- `goal_allocations`: `id`, `goal_id`, `amount_minor` (signed, ≠ 0), `occurred_on`, `note` (≤ 200). **Earmarks only. They never affect the ledger.** Index `goal_allocations_goal`.
- Only `active` goals count towards the free limit; "Mark as done" (`achieved`) and archiving free a slot.
- Deleting a goal soft-deletes its set-asides at the same moment, and restoring brings back exactly those. Take-backs are removed before set-asides so the running total never dips below zero.

| Trigger (v3) | Rule |
|---|---|
| `savings_goals_linked_account_insert` / `_update` | A linked account must be a live asset account of the goal's profile, in the goal's currency |
| `savings_goals_mode_currency_immutable` | Mode and currency cannot change once money has been set aside |
| `goal_allocations_insert` / `_update` | Set-asides only for allocations goals, and a goal's live total never goes below zero (including when one is removed or changed) |

### recurring_templates [S] (implemented in schema v4, M3.6)
- `recurring_templates`: `id`, `profile_id`, `name` (1–100), `type` (`expense, income, transfer`), `account_id`, `to_account_id NULL` (set iff transfer, never the same account), `category_id NULL` (set iff not a transfer), `amount_minor` (> 0), `currency_code`, `payee NULL` (≤ 200), `memo NULL` (≤ 1000), `rule` (RRULE subset text: `FREQ`, `INTERVAL`, `BYMONTHDAY`, `BYDAY`; engine `RecurrenceRule`), `starts_on`, `ends_on NULL` (≥ start), `next_due_on NULL` (the cursor: first occurrence not yet recorded or skipped; null once ended), `auto_post`, `remind_days_before NULL` (0–30), `is_paused`. Index `recurring_templates_profile`.
- **No `recurring_template_lines`** (planned originally): a template is one line in user terms and each occurrence is built by the engine when recorded (ADR-030).
- Only active templates (not paused, not ended) count towards the free limit (3).

| Trigger (v4) | Rule |
|---|---|
| `recurring_templates_refs_insert` / `_update` | Accounts are live accounts of the template's profile in its currency; the category a live, non-system category of the profile whose kind equals the type. The update trigger fires only when a reference column is written, so a template whose account was deleted can still be paused or deleted |
| `transactions_recurring_insert` / `_update` | Template id and occurrence key both set or both null; the key is `template_id:` plus a real date; the template belongs to the transaction's profile |

### reconciliations [S] (implemented in schema v7, M4.3a, ADR-039)
- `reconciliations`: `id`, `profile_id`, `account_id`, `statement_on` (valid date), `statement_balance_minor` (what the statement says, in the account's currency and display terms: owed for a liability; may be negative), `status` (`in_progress, completed`), `completed_at NULL` (set exactly when completed). Index `reconciliations_account`; partial UNIQUE `reconciliations_one_open (account_id) WHERE status = 'in_progress' AND deleted_at IS NULL`.
- Completing one sets `ledger_entries.clear_status = 'reconciled'` and `reconciliation_id` on the account's cleared postings dated on or before `statement_on`. The cleared balance is never stored.
- Deleting an unused account soft-deletes its reconciliations.

| Trigger (v7) | Rule |
|---|---|
| `reconciliations_account_insert` | On a live account of the reconciliation's profile |
| `reconciliations_account_immutable` | Account and profile never change |
| `reconciliations_entries_first` | While postings name it, it stays completed, live and on its date (postings go back to cleared first) |
| `ledger_entries_reconciliation_insert` / `_update` | A reconciled posting names a live, completed reconciliation of its account dated on or after the posting |

### exchange_rates [S] (implemented in schema v8, M4.4a, ADR-040)
`id`, `profile_id`, `base_code`, `quote_code` (FK currencies, different), `rate TEXT` (1 base = rate quote; positive decimal text in one spelling: digits, at most one inner point, no leading zero except before the point, no trailing fractional zero, ≤ 40 characters; the engine allows ≤ 18 significant digits), `as_of` (valid `YYYY-MM-DD`, the day it applies from; the app refuses future days), `source` (`manual`; `provider` only if fetching is ever added). Partial UNIQUE index `exchange_rates_pair_day (profile_id, base_code, quote_code, as_of) WHERE deleted_at IS NULL`, which also serves the profile's lookups.
- Saving a rate for a pair and day replaces the live one in either direction (the replaced row is soft-deleted). Lookups use the engine's `RateBook`: the most recent rate on or before the day, either direction, inverted exactly.

### attachments [S metadata, Pro sync] and attachment_contents [L] (implemented in schema v9, M4.6a, ADR-042)
- `attachments`: `id`, `profile_id`, `transaction_id` (FK; a live transaction of the profile when added, trigger), `file_name` (a name, never a path: 1–255 characters, no `/` or `\`, no control characters), `mime_type` (`image/jpeg, image/png, image/webp, image/gif, image/heic, application/pdf`, read from the bytes), `size_bytes` (1 B – 10 MiB), `sha256` (64 lowercase hex), `remote_key NULL` (Phase 5), `upload_state` (`local` only until sync), sync columns. Index `attachments_transaction (transaction_id)`. Profile, transaction, type, size and hash never change (trigger `attachments_immutable`); only the name can.
- `attachment_contents`: `attachment_id` (PK, FK attachments), `bytes BLOB`. Inserted only for a live attachment and only with exactly `size_bytes` bytes of BLOB (trigger); never updated (trigger). Present exactly while the attachment is live (the data check reports either side missing).
- The bytes are in the encrypted database rather than in files (`local_path` in the first design is gone): encrypted at rest, backed up and restored with the rest, written in the same transaction as their description.

### app_settings
`key PK`, `value TEXT`, `scope` (`device` [L] or `profile` [S]).

### devices [S]
`id`, `profile_id`, `name`, `platform`, `created_at`, `last_seen_at`.

### Sync infrastructure [L] (implemented in schema v10, M5.3a, ADR-045)
- `sync_outbox`: one row per record changed here and not yet confirmed. `seq INTEGER PK AUTOINCREMENT`, `entity` (the 12 captured sync entities), `entity_id`, `generation` (bumped by every change), `state` (`pending, conflict, rejected`), `sent_change_id`, `sent_generation`, `sent_change` (the change as sent, JSON; all three set together, while unanswered), `attempts`, `last_error`. `UNIQUE (entity, entity_id)`. Filled by the capture triggers (`sync_triggers.drift`, 30 triggers), never by repositories; the payload is read from the record when sent.
- `sync_state`: key/value: `device_id`, `user_id` (the linked account), `pull_cursor`, `hlc`, `last_success_at`, `resync_required`, `settings_server_version`, and `applying_remote` (present only inside the transaction that writes what the server sent; the triggers skip those writes).
- `sync_conflicts`: `id`, `entity`, `entity_id`, `kind` (`conflict, rejected, apply_failed`), `reason`, `local_payload`, `remote_payload` (JSON, null for a deletion), `remote_version`, `remote_deleted`, `detected_at`, `resolved_at NULL`, `resolution NULL` (set together), and from v11 `local_hlc`, `remote_hlc` (the two sides' clock stamps, for the conflicts that settle by the later edit; ADR-047). Resolved items are kept 30 days as the sync log. Partial UNIQUE index `sync_conflicts_open (entity, entity_id) WHERE resolved_at IS NULL`: one open item per record, refreshed by later events.
- `sync_base` (from v12, M5.4c, ADR-049): the last version of a record both sides agreed on. `entity` (only the seven entities that settle by themselves: profile, account, category, budget, savings_goal, recurring_template, exchange_rate), `entity_id`, `server_version`, `payload` (JSON, as sent; a budget with its lines). `PRIMARY KEY (entity, entity_id)`. Saved when a push is applied or a server version is written here; removed with the record's deletion. Conflicts on these records merge field by field against it.

### subscription_entitlements [L cache]
Not a table. Since M6.2 (ADR-056) the cache is the last signed token and its account id, kept in platform secure storage (`EntitlementStore`) and verified again on every read, so a backup never carries it. **It is a cache of a server-signed token, never a source of truth** (FREEMIUM §6). The source of truth is the server's `centsy_billing.entitlements`, one row per purchase: `user_id`, `tier` (lifetime or pro), `source` (play, msstore or server), `product_id`, `expires_at`, `grace_until`, `revoked_at`, and since M6.3 (ADR-057) `store_ref` (the SHA-256 of the store's purchase token, never the token; one row per store purchase), `store_state` (what the store last said) and `verified_at`. Operator grants (`source = server`) have no `store_ref` and stay one per account and product. Only the server writes it: Play purchases through `billing_record_play`, `billing_revoke_play` and `billing_play_owner`, run only by the service role (the billing Edge Functions). Clients read it only as signed claims.

## 3. Migrations

- **Workflow:** bump `CentsyDatabase.latestSchemaVersion` → `dart run build_runner build` → `dart run drift_dev make-migrations` (writes `drift_schemas/centsy/drift_schema_vN.json` and the step-by-step helpers) → implement the step → `dart run drift_dev schema generate --data-classes --companions drift_schemas/centsy test/drift/centsy/generated` (the flags matter: without them every older `schema_vN.dart` is rewritten without its data classes) → add data-preserving migration tests. **Never edit a released snapshot.**
- **Snapshot check:** Drift's `migrateAndValidate` compares columns but **not CHECK constraints or triggers** (found in M2.2). `schema_v1_test.dart` therefore also compares the canonicalised `sqlite_master` SQL of a fresh DB with one built from the latest snapshot. A mutation test confirmed it catches a stale snapshot.
- **History:**
  - v1: base schema (M2.2).
  - v2: adds `budgets` and `budget_lines` with their indexes and triggers (M3.4). The step only adds; it never rewrites existing rows.
  - v3: adds `savings_goals` and `goal_allocations` with their indexes and triggers (M3.5). Also additive only; a v2 → v3 test keeps every v1 and budget row byte-for-byte.
  - v4: adds `recurring_templates` (index, two triggers) and two nullable columns on `transactions` (`recurring_template_id`, `recurring_occurrence_key`) by `ALTER TABLE ADD COLUMN`, with a UNIQUE index and two triggers (M3.6). Existing rows keep every value; the new columns are null. A v3 → v4 test checks every earlier row and that the new rules are active.
  - v5: adds `debts` (index `debts_profile`, two triggers) for M4.1 (ADR-037). Additive only: existing loan and receivable accounts stay plain accounts without a debt row. A v4 → v5 test checks every earlier row whole and that the new rules are active.
  - v6: adds the nullable `accounts.due_reminder_days` (credit card payment reminders, M4.2, ADR-038) by `ALTER TABLE ADD COLUMN`, with its column CHECK. Existing accounts keep every value and have no reminder. A v5 → v6 test checks every earlier row (a card with a limit, statement and due day; a debt) and that the new rule is active (cards only, 0..30).
  - v7: adds `reconciliations` (index, partial unique index `reconciliations_one_open`, three triggers) and the nullable `ledger_entries.reconciliation_id` by `ALTER TABLE ADD COLUMN`, with its index and two triggers (M4.3, ADR-039). Nothing could be reconciled before, so every existing row satisfies the new CHECK. A v6 → v7 test keeps every earlier row (cleared flags too) and checks the new rules.
  - v8: adds `exchange_rates` and its partial unique index `exchange_rates_pair_day` (M4.4, ADR-040). Additive only. A v7 → v8 test keeps every earlier row and checks one live rate per pair and day, and the one-spelling CHECK.
  - v9: adds `attachments` (index `attachments_transaction`) and `attachment_contents`, with triggers `attachments_transaction_insert`, `attachments_immutable`, `attachment_contents_insert`, `attachment_contents_no_update` (M4.6, ADR-042). Additive only. A v8 → v9 test keeps every earlier row and checks an attachment and its bytes can be added to a live transaction only.
  - v10: adds `sync_outbox`, `sync_state`, `sync_conflicts` (index `sync_conflicts_open`) and the 30 `sync_capture_*` triggers (M5.3a, ADR-045). Additive only, and nothing is captured until sync is turned on for a profile. A v9 → v10 test keeps every earlier row and checks an edit is captured only after `cloud_enabled` is set.
  - v11: adds the nullable `sync_conflicts.local_hlc` and `remote_hlc` by `ALTER TABLE ADD COLUMN` (M5.4a, ADR-047). Additive only; items held under v10 have no stamps and wait for the user. A v10 → v11 test keeps every earlier row and a held item exactly.
  - v12: adds `sync_base` (M5.4c, ADR-049). Additive only. It starts empty and fills as records sync; until then a record's conflict settles by the later whole record as in v11. A v11 → v12 test keeps every earlier row and a held item exactly, and checks money records cannot have an agreed version.
- **Migration tests** (`test/drift/centsy/migration_test.dart`):
  - every older version upgrades to the latest (Drift's check);
  - the upgraded schema SQL (CHECKs, triggers, indexes) equals a fresh install;
  - a populated v1 database keeps every row of every v1 table byte-for-byte;
  - an **encrypted v1 file opened by the app** gets its `pre-v2-from-v1` backup, then migrates with its data intact.

  Mutation check: leaving one trigger out of the step fails three of these tests.
- **Before every migration (implemented):** a preflight on a short-lived isolate opens the file, verifies the key, and runs `guardSchemaVersion`: a file **newer** than the app → `DatabaseNewerThanAppException` (file untouched); an **older** file → `PRAGMA integrity_check` (failure → `DatabaseCorruptException`, no migration), then an encrypted `VACUUM INTO` snapshot in `backups/` (newest 3 kept). Verified the backup is encrypted with the same key and complete.
- **After a migration (implemented):** `integrity_check` + `foreign_key_check` in `beforeOpen`. Failure throws at startup.
- **Not yet implemented:** automatic restore from the pre-migration backup on failure. The backup is kept and the error surfaces. Restoring a Centsy backup (M3.8a, ADR-033) replaces the file safely; the screens are M3.8b.
- **Version pin:** drift 2.34.0 / drift_dev 2.34.0. Newer drift_dev needs `analyzer` ≥ 13, which conflicts with this Flutter SDK's pinned test packages. drift and drift_dev must be the same release (drift_dev 2.34.0 does not compile against drift 2.34.4).
- Destructive migrations (dropping columns or data) require explicit approval (rule 20) and a documented data-preservation path.
- The remote Postgres schema carries a `schema_version`. Clients refuse to sync if `client_schema < server_min_supported` (they prompt to update) and never write fields they don't understand.

## 4. Data minimization

No full card numbers (optional last-4 only), no bank credentials, no government IDs. Account numbers are not collected.

## 5. Encryption at rest (implemented in M2.1)

- **Engine:** SQLite3 Multiple Ciphers (sqlite3mc), bundled by `package:sqlite3` build hooks (`hooks.user_defines.sqlite3.source: sqlite3mc` in `pubspec.yaml`). Verified: sqlite3mc 2.5.0 / SQLite 3.53.4, default cipher **ChaCha20-Poly1305**.
- **Key:** 32 random bytes from `Random.secure()`, hex-encoded, applied with `PRAGMA hexkey`. Stored only in platform secure storage (`flutter_secure_storage`: Android Keystore; Windows AES-GCM with the key in Credential Manager). Never logged, never in backups.
- **Connection setup** (`lib/core/database/encrypted_database.dart`), run on every connection:
  1. Refuse to open if the SQLite build has no cipher (`PRAGMA cipher` empty). **Never falls back to plaintext.**
  2. Apply key, then read `sqlite_master` to fail fast on a wrong key.
  3. `foreign_keys = ON`, `journal_mode = WAL`, `synchronous = NORMAL`.
- **No-data-loss key rules:**

| Key in storage | DB file exists | Behaviour |
|---|---|---|
| yes | any | Use key. Wrong key → `DatabaseKeyMismatchException`, file untouched |
| no | no | First run: generate, write, **read back and compare**, then create DB. Read-back mismatch → `DatabaseKeyPersistenceException`, no DB created |
| no | yes | `DatabaseKeyMissingException`. **File is never deleted or overwritten.** Restore from a Centsy backup works without the old key (a new key is saved for the restored copy; the locked file is kept, ADR-033). The button on the error screen is M3.8b |

- **Android Auto Backup and device transfer are disabled** (`allowBackup=false` + exclusion rules). A transferred DB without its non-transferable Keystore key would be unreadable. Data moves via Centsy backups (M3.8a): the snapshot is re-encrypted with the user's passphrase, or plain by explicit choice, never with the device key (ADR-033).
- Uninstalling the app deletes the DB and key on Android. Centsy backups are the only recovery path, and onboarding/settings must say so.
