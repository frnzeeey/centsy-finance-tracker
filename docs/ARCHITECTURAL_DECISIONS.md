# Centsy — Architectural Decision Records

Status values: **Proposed** (awaiting approval) · **Accepted** · **Superseded**.

---
### ADR-001 Product name "Centsy"
**Status:** Accepted (locked by product owner, trademark check pending)
The master prompt mixes "Saldora", "Censty", and "Centsy". The locked decision is Centsy. All docs and code use it.

### ADR-002 Flutter + Dart; Android and Windows only
**Status:** Accepted
One codebase, shared engine. iOS/macOS/Linux/web are unsupported. Web is excluded because 53-bit `int` breaks minor-unit guarantees. The unused platform folders were removed on 2026-11-21 (D-4).

### ADR-003 Financial engine as a pure Dart workspace package
**Status:** Accepted (2026-11-21)
`packages/centsy_engine` has no Flutter/Drift imports. This makes "no financial logic in widgets" structurally enforced, and its tests run in seconds.
*Alternative:* `lib/domain` folder only. Rejected because nothing prevents UI imports from creeping in.

### ADR-004 Double-entry ledger (transactions + ledger_entries)
**Status:** Accepted (2026-11-21)
Every transaction's postings sum to zero per currency. Categories are nominal accounts. Reports derive from category postings only.
*Alternatives:* single-row `amount + from/to account` model. Simpler, but transfers, card payments, splits, refunds, and FX each need special-case logic in every report, which is the main source of double-counting bugs.
*Cost:* slightly more complex writes, hidden behind use cases.

### ADR-005 Splits are multi-line postings; no `transaction_splits` table
**Status:** Accepted (2026-11-21)
A split is just a transaction with several category entries. A separate table would duplicate the ledger and need its own reconciliation rule.

### ADR-006 Balances computed from entries, no stored running balances (initially)
**Status:** Accepted (2026-11-21); amended by ADR-020 after the M2.4 benchmark
SQL aggregates over indexed entries. This avoids cache-invalidation bugs. Cached balances are introduced only if the 100k benchmark fails targets, and must then be verifiable by the integrity checker.

### ADR-007 Debts are accounts; no `debt_payments` table
**Status:** Accepted (2026-11-21)
Loans (liability) and receivables (asset) are accounts with a `debts` metadata row. Repayments are ledger transactions, so debt history and balances use the same machinery as everything else.

### ADR-008 UUIDv7 primary keys; UUIDv5 for recurring occurrences
**Status:** Accepted (2026-11-21)
UUIDv7 keys are globally unique offline and time-ordered for index locality. Deterministic v5 IDs make recurring generation idempotent across restarts and devices.

### ADR-009 Sync: aggregate-level outbox + server sequence cursor + optimistic concurrency
**Status:** Accepted (2026-11-21)
See CLOUD_SYNC_ARCHITECTURE. Correctness never depends on device clocks. Transactions conflict explicitly instead of last-write-wins.
*Alternatives:* CRDT library or PowerSync/ElectricSQL. Deferred. They are powerful, but they add a dependency to the most critical data path, and their merge semantics do not match the requirement for explicit financial conflict handling. Re-evaluate in Phase 5.

### ADR-010 Cloud data not end-to-end encrypted in v1.0
**Status:** Accepted (2026-11-21)
Server-side validation (L1, ownership) and account recovery need readable data. RLS + platform encryption at rest are used. E2EE is a possible post-1.0 Pro option.

### ADR-011 Supabase as optional backend
**Status:** Accepted (2026-11-21)
Auth + Postgres RLS + Edge Functions + Storage, with an open-source/self-hostable exit path. The domain remains provider-independent via repository/sync interfaces.

### ADR-012 Server-signed entitlement tokens
**Status:** Accepted (2026-11-21)
Pro is proven by an Ed25519-signed token from the verification server, cached with an offline grace period. Client flags are never trusted.

### ADR-013 Bundled brand font, no runtime font fetching
**Status:** Accepted (2026-11-21). Font changed from Inter to Montserrat in redesign R1; the bundling rule is unchanged
Offline-first and privacy (no Google Fonts request on launch).

### ADR-014 Local DB encryption with SQLite3 Multiple Ciphers
**Status:** Accepted (2026-11-21, after the M2.1 spike passed on Windows and Android)
The database is encrypted at rest with sqlite3mc (ChaCha20-Poly1305), using a 256-bit random key held in platform secure storage. See DATABASE_SCHEMA §5.
*Why sqlite3mc over SQLCipher* (both are offered by `package:sqlite3` hooks): MIT licence, tracks current SQLite (SQLCipher builds may lag), and no OpenSSL dependency on Windows/Android. SQLCipher remains a drop-in fallback by changing one hook setting. Existing encrypted files would then need a cipher migration.
*Measured cost:* +~2 MB native library per ABI. 10k inserts ~105 ms (Windows) / ~160 ms (Android emulator). Aggregate over 10k rows < 15 ms.


### ADR-015 Stable enum codes, enforced twice
**Status:** Accepted (2026-11-21)
Domain enums implement `CodedEnum` with an explicit persisted `code` (snake_case). Renaming a Dart identifier can never change stored data. Each enum column also has a literal SQL CHECK, and tests insert every enum value (and reject a bogus one) so the two cannot drift apart. A "frozen codes" test makes any code change a deliberate act.

### ADR-016 Database integrity rules live in the database
**Status:** Accepted (2026-11-21)
Rules that protect financial meaning (currency/class immutability once used, posting currency = account currency, category nesting and kind immutability, system categories undeletable) are SQLite triggers, not only app checks. A future bug in a repository or sync merge cannot violate them. Ledger balance (L1) stays in the write path and the integrity checker because SQLite cannot check a multi-row sum at commit.

### ADR-017 Pin drift / drift_dev 2.34.0
**Status:** Accepted (2026-11-21)
drift_dev ≥ 2.34.6 requires analyzer ≥ 13, incompatible with the test packages pinned by the Flutter 3.44.8 SDK. drift_dev 2.34.0 must be paired with drift 2.34.0 (it uses drift internals). Revisit on each Flutter SDK upgrade.


### ADR-018 Drafts in display terms, ledger signs only inside the engine
**Status:** Accepted (2026-11-21)
Callers describe intent with `TransactionDraft`s using positive amounts (and "amount owed" for liabilities). `JournalBuilder` alone converts to debit-positive postings. Sign errors are confined to one tested file (100% coverage, every FINANCIAL_ENGINE §3 row, property tests against an independent model) instead of every screen.

### ADR-019 Service owns the transaction; repository re-verifies
**Status:** Accepted (2026-11-21)
`LedgerService` runs reference loading, building and writing in one database transaction (drift savepoints for nested calls), so a reference cannot change between validation and write. `LedgerRepository` still re-checks L1 in SQL before commit as defence in depth.


### ADR-020 Date/live copies on postings + partial covering indexes (revisits ADR-006)
**Status:** Accepted (2026-11-21)
The M2.4 benchmark failed ADR-006's original design: at 50k transactions / 100k postings, the balance-sheet query took ~1.1 s (budget 150 ms for the dashboard). It joined every transaction to its postings, re-decrypting most of the 42 MB file through a 2 MB cache.
Decision: keep computing from postings (no cached running balances that go stale on back-dated edits). `ledger_entries` gets trigger-enforced copies of the parent's `occurred_on` and `deleted_at IS NULL` (`is_live`). Two partial covering indexes cover live postings only: `(account_id, occurred_on, amount_minor)` and `(occurred_on, category_id, currency_code, amount_minor)`. Insert/update triggers reject a copy that disagrees with its transaction, and an AFTER UPDATE trigger on `transactions` propagates date and deletion changes, so the copies cannot drift. The parity test also reads date/deletion from `transactions`, so it checks the copies too.
Also: the balance query takes currency from `accounts` (selecting `e.currency_code` made the index non-covering: 1.1 s → 39 ms); a unary `+` on the category IN-list keeps the plan independent of ANALYZE statistics; page cache raised to 8 MB.
Result: host 19 ms + 3 ms; Android emulator 40–78 ms + 17–20 ms. Re-measure on a physical mid-range phone before release.


### ADR-021 Integrity checks: two depths, never auto-repair
**Status:** Accepted (2026-11-21)
A full check (SQLite structure + foreign keys + ledger rules) reads and decrypts the whole file: ~0.7–1.4 s at 100k postings. The ledger-only depth (~0.25–0.5 s) runs at app start in the background; the full depth gates backup, restore, migration and cloud upload. The checker never modifies data: repairs of financial records must be explicit and user-visible. Query shapes were tuned with measurements (sequential scan for L1 sums, index-only counts, one merged pass over postings), taking the full check from 3.7 s to 1.3 s on the host.


### ADR-022 Use `material_ui` instead of `package:flutter/material.dart`
**Status:** Accepted (2026-11-21)
With Flutter 3.44 the Material library was decoupled into the `material_ui` package, and go_router 18 imports it. The SDK's `flutter/material.dart` is a separate legacy copy: mixing them gives two `Theme`/`Tooltip` types, so themes and page transitions could read different settings. All Centsy code imports `package:material_ui/material_ui.dart`.
*Gotcha:* `flutter_test` finders such as `find.byTooltip` look for the SDK's `Tooltip` type and find nothing. Tests locate controls by text, icon or widget type instead.

### ADR-023 Riverpod without code generation
**Status:** Accepted (2026-11-21; closes the M1.1 deferred decision)
`flutter_riverpod` 3 with hand-written providers. `riverpod_generator` would add another builder and analyzer constraint on top of the drift_dev pin (ADR-017), which already limits upgrades. Revisit if provider boilerplate grows.

### ADR-024 Keyboard shortcuts live above the router
**Status:** Accepted (2026-11-21)
Shortcuts (`Ctrl+N`, `Ctrl+1…8`) are installed through `MaterialApp.builder` (`AppShortcuts`), not inside the shell. A test showed that focus sits on the route's focus scope, above the shell, so shell-level shortcuts were missed depending on focus timing.


### ADR-025 Explicit, contrast-tested colour scheme; goldens with real fonts
**Status:** Accepted (2026-11-21)
The Material `ColorScheme` is assembled from brand tokens rather than generated from a seed. Every colour is a reviewed value, and a test enforces WCAG AA for every pairing the UI uses. That test changed five proposal colours (BRAND_IDENTITY §4b). Golden tests load the bundled Inter and Material Icons fonts (`test/flutter_test_config.dart`) so images show real text. Goldens are rendered on Windows; another OS needs its own baseline.


### ADR-026 Logo geometry in code; every icon file generated and drift-checked
**Status:** Accepted (2026-11-21)
The mark is defined once (`CentsyMarkGeometry`, round-/butt-capped arcs and dots on the 108 grid). A generator test emits the Android adaptive foreground and monochrome vectors, legacy launcher PNGs, the Windows `.ico` (PNG entries 16–256), SVGs, lockups and the store icon. Always-on tests fail if any committed file differs from what the geometry produces, or if the mark leaves the adaptive-icon safe zone. No external design tools or icon-generator packages are needed.

### ADR-027 Material Icons instead of Material Symbols
**Status:** Superseded by ADR-029 (redesign R1). Its size argument ignored icon tree-shaking
Material Icons ship with Flutter (`uses-material-design`), work with `material_ui`, and cost nothing extra. Material Symbols Rounded would add a third-party package and a multi-megabyte variable font for a marginal visual difference. Use outlined icons, filled for the selected state.


### ADR-028 Screens read view models from providers; prototypes ship as the real screens
**Status:** Accepted (2026-11-21)
Screens consume presentation view models (`features/shared/presentation/view_models.dart`) from Riverpod providers and never see database rows or postings. In M1.4 the providers serve `SampleData`; Phase 3 overrides them with ledger-backed implementations (`FinancialSummaryService` etc.). The prototype screens become the product screens, nothing is thrown away, and tests can inject any state. A "Sample data" tag is shown while `usingSampleDataProvider` is true.


### ADR-029 Material Symbols Rounded via `material_symbols_icons`
**Status:** Accepted (2026-11-21, redesign R1; supersedes ADR-027)
The redesign brief asks for Material Symbols Rounded. Measured in a release APK, icon tree-shaking reduces the package's three variable fonts (34 MB) to about 203 KB (Rounded 198 KB with the 59 icons in use; Outlined and Sharp about 2 KB each). Selected states use the same glyph with `fill: 1` (variable axis) instead of separate filled icons. Icons must be referenced as constants (`Symbols.x_rounded`); stored category icon names go through the `categoryIcon()` map, never `SymbolsGet.get()`, which would disable tree-shaking.

### ADR-030 Recurring templates are one draft-shaped line; occurrences wait instead of posting as pending
**Status:** Accepted (2026-11-22, M3.6a; refines DATABASE_SCHEMA and FINANCIAL_ENGINE §3 as first written)
- **One line in user terms, no `recurring_template_lines`.** A template stores what the Add screen asks (type expense/income/transfer, account, to-account or category, positive amount, payee, memo). Each occurrence is built by `JournalBuilder` when it is recorded, so it is checked against the accounts and categories as they are then, and the template is checked the same way when saved. Postings stored in advance could go stale (a deleted category) and would duplicate the posting rules. Split templates can be added later as extra columns or a lines table without changing occurrences.
- **No pending transactions.** Balances and the covering indexes count every live posting regardless of `status`, so a "pending" occurrence would change balances before it is confirmed. Templates that don't record automatically keep their next occurrence as **due** (the cursor, `next_due_on`) until the user records or skips it; only then is a transaction written. `status = pending` stays unused.
- **Never backfilled.** A new, edited (schedule changed) or resumed template starts at the first occurrence on or after today: earlier ones may already be recorded by hand. A run catches up at most 100 occurrences per template; the rest follow next run.
- **Idempotent by id, not by cursor.** Each occurrence is `uuidv5(template_id, due date)` with a UNIQUE `template_id:YYYY-MM-DD` key; an existing row (live or deleted) is never written again, so a stale cursor, a crash between writes, two overlapping runs or (later) two devices cannot duplicate. A deleted occurrence counts as skipped.

### ADR-031 Reminders are local notifications replanned by the app, never background jobs
**Status:** Accepted (2026-11-22, M3.6c)
- **Planned in the foreground, delivered by the OS.** On every start, resume and template change the app computes the reminders to show (`ReminderPlanner`, pure engine) and replaces whatever is scheduled with them. Delivery is left to the operating system (Android alarms, Windows scheduled toasts), so reminders arrive with Centsy closed and no background isolate, WorkManager job or always-on process is added (SYSTEM_ARCHITECTURE: background work).
- **A bounded window.** Only reminders falling in the next 35 days, at most 48, nearest first: platforms cap pending notifications, and the window is refreshed each time the app opens. Someone who doesn't open Centsy for five weeks stops getting reminders until they do; documented, accepted.
- **Stable ids.** Each notification id is FNV-1a of `template_id:due date` (31 bits), so replanning replaces rather than duplicates; reminders for days already passed are dropped (the app shows due items itself).
- **9:00 local time on the reminder day**, as absolute instants: no time zone database or extra plugin; a time zone change is picked up at the next replan.
- **Least privilege.** Android: `POST_NOTIFICATIONS` (asked when the user first sets a reminder, Android 13+) and `RECEIVE_BOOT_COMPLETED` (the plugin reschedules after a reboot). No `SCHEDULE_EXACT_ALARM`: inexact delivery, a few minutes late at worst. Lock screens show the notification privately (amounts hidden unless the user allows it).
- **`flutter_local_notifications` 22.x, not 23.** Version 23 requires AGP 9.1.1, Gradle 9.3.1 and compileSdk 37; pinned to 22.3.3 until the toolchain moves for another reason. The app builds with core library desugaring (required by the plugin).
- **Windows without MSIX.** Scheduling, listing and cancelling scheduled toasts work unpackaged (verified on device, `integration_test/reminders_test.dart`); only removing toasts already shown needs package identity, which reminders don't need.

### ADR-032 The monthly report is the engine's cash flow, month by month
**Status:** Accepted (2026-11-22, M3.7)
- **No second set of totals.** The report (`ReportCalculator`, pure engine) is built from the same `FinancialCalculator.cashFlow` the dashboard and budgets use, one month at a time (`ReportService`: six indexed range queries, run together). So a month's income, spending and cash flow cannot disagree between screens, and transfers, card repayments and opening balances never count (FINANCIAL_ENGINE §2). The acceptance test compares every month with the engine over raw postings on random data, and the current month with the dashboard.
- **Top-level categories.** Subcategories are rolled up into their parent, like the dashboard's "Where it went". Drilling into subcategories is left for advanced reports (Pro).
- **Whole percentages that add up.** Category shares split 10,000 basis points by the largest-remainder method (`Money.allocate`), so the shown percentages total 100 %. Savings rate and changes are integer basis points, rounded half away from zero; no floating point.
- **Honest comparisons.** A month under way is compared with *all* of the month before ("Spending so far: ₱X less than all of October") with no percentage, and category rows show last month's amount rather than a difference. Finished months get the difference and the percentage. A change from nothing has no percentage.
- **Other currencies** are listed as "Also spent $50.00 (other currency, not in these totals)", never converted or dropped (as on the dashboard, until user rates exist in M4.4).
- **Free scope only** (PRD §5): one month, the five before it, category breakdowns, cash flow. Year-over-year, custom periods, insights and PDF export are Pro and not built.

### ADR-033 Backups are checked SQLite snapshots in a ZIP; passphrases use the database's own cipher; restore swaps on open
**Status:** Accepted (2026-11-22, M3.8a). Deviates from SECURITY_REQUIREMENTS §2 as first written (AES-256-GCM + Argon2id); see "Encryption".
- **Format** (SECURITY_REQUIREMENTS §4): `centsy-backup-YYYYMMDD-HHMM.centsy`, a ZIP holding two entries:
  - `manifest.json`: format and schema version, app version, UTC time, rows per table, the database's size and SHA-256, and encryption parameters;
  - `centsy.db`: a `VACUUM INTO` snapshot (consistent, no WAL).

  Unknown entries are ignored and never extracted. Attachments (M4.6) are inside the database, so they need no entry of their own (ADR-042).
- **Encryption.**
  - *With a passphrase*, SQLite3MultipleCiphers re-keys the snapshot itself (`PRAGMA hexrekey`): ChaCha20-Poly1305 per page with a random salt. The key is derived by PBKDF2-HMAC-SHA256 with **600,000 iterations**, stored in the manifest.
  - *Without one*, the snapshot is decrypted to plain SQLite (`PRAGMA rekey = ''`). The user must choose that explicitly.
  - The device key never leaves the device.
  - *Why not AES-256-GCM + Argon2id, as first planned:* it would add a crypto dependency and a second, home-made layer of file encryption around a database that already has an audited authenticated cipher.
  - *The cost:* PBKDF2 resists GPU guessing less well than Argon2id, so a short passphrase is easier to brute-force. Mitigated with a high iteration count and an 8-character minimum. Revisit if `sqlite3mc` gains a memory-hard KDF or if an audit asks for it.
- **Making a backup** (each step must pass before the next):
  1. A full data check. Problems stop the backup unless the user chooses to go ahead.
  2. `VACUUM INTO` a work folder.
  3. Quick check, row counts, re-key.
  4. Reopen with the passphrase and recount.
  5. Write the ZIP as `.partial`, then rename it.
  6. Read the finished file back (manifest, size, hash, passphrase, integrity) before reporting success (RISK_ASSESSMENT R-07).
- **Restoring is staged, then swapped on open.**
  - `stage` checks everything before the current database is touched:
    1. Size limits: 1 GiB file, 2 GiB database, 64 KiB manifest.
    2. The manifest: a newer format or schema is refused. Table names must be plain identifiers, because they go into SQL.
    3. The ZIP's declared size must equal the manifest's before anything is decompressed.
    4. SHA-256.
    5. The passphrase.
    6. `integrity_check`, `user_version` and row counts.
    7. Re-key with the device key.
    8. Open it in the app; older backups migrate forward here.
    9. The schema must be **identical to this app's** (`schemaFingerprint`): no extra or missing table, index, trigger or view, so a crafted file cannot bring its own triggers.
    10. The data check. Problems are reported, not refused, because it may be the only copy.
  - `commit` renames the checked copy to `centsy.restore-ready.db`.
  - The next time the database opens, `applyPendingRestore` moves the current file and its `-wal`/`-shm` into `backups/centsy.replaced.<time>.db` (the newest 3 are kept), then renames the ready copy into place.
  - So the swap never happens while the database is open, a crash leaves either the old database or the complete new one, and nothing is deleted.
- **A locked device** (key missing after a system reset) can still restore. A new key is generated for the copy, then saved and read back at `commit`, before the swap. The locked file is kept.
- **CSV export** writes one row per money movement as the user sees it:
  - single-account transactions: one row per category line, so splits share a transaction id;
  - transfers: one row per account line, naming the other account.

  Amounts are signed from the account's side and written as plain numbers in the currency's decimals. The file starts with a byte order mark for Excel. Text starting with `= + - @`, a tab or CR is prefixed with `'`. Each account's rows add up to its balance (tested).

### ADR-034 The system's file dialogs through `file_picker`; restore reopens the database behind the splash
**Status:** Accepted (2026-11-22, M3.8b)
- **`file_picker`, not `file_selector`.** The official `file_selector` has no save dialog on Android, and backups must be saved somewhere the user chooses (SECURITY_REQUIREMENTS §4). `file_picker` (MIT, maintained, federated) opens the Storage Access Framework on Android and the common file dialogs on Windows. It needs **no storage permission**: the merged Android manifest gains only `<queries>` for the picker intents (verified).
- **Behind an interface.** Screens use `DataFileDialogs` (`dataFileDialogsProvider`); tests stand in a fake. `DataTransferService` makes each file in the app's own folder first and hands it to the save dialog only once it is complete and has been read back; a picked backup is copied in (on Android it is a content URI, not a path) with the 1 GiB limit enforced while copying. Working copies are removed afterwards.
- **The cost:** the plugin's save API takes the file's bytes, so a backup passes through memory once. Fine for a personal ledger (tens of MB at most). Revisit with a streaming save if backups ever grow large, e.g. with attachments.
- **Restoring in a running app** closes the database before the swap: `DatabaseReopening.reopen` shows the splash (so no screen reads a closed connection), waits a frame, invalidates `databaseProvider`, whose next build awaits the old connection's close before `applyPendingRestore` (Windows cannot rename an open file), then opens the restored copy. A one-shot `appNoticeProvider` says "Backup restored" once the app is back. The same flow runs from the start-up error screen when the key is lost or wrong or the file is damaged (not for a newer database: updating the app opens it with nothing lost).
- **Android build:** `kotlin.incremental=false` (`android/gradle.properties`). The plugin is the first Kotlin source in the build, and Kotlin's incremental caches fail when it lives on another drive than the project ("different roots": pub cache on C:, project on D:).

### ADR-035 Preferences in `app_settings`; one process-wide date format
**Status:** Accepted (2026-11-22, M3.9a)
- **Where preferences live.** Theme, reduce transparency, date format and the reminders switch are rows in `app_settings` (no schema change), read by `PreferencesNotifier` (`preferencesProvider`) once the database is open. The date format has `profile` scope (it belongs to the person, and will sync); the rest are `device` scope. Unknown or damaged values mean the default, never an error. Each change is written before it is shown. The main currency is the profile's `base_currency` column (`ProfileRepository.setBaseCurrency`); changing it converts nothing (accounts, budgets and goals keep their currencies; amounts in other currencies are listed apart, as before).
- **Applied at the root.** `CentsyApp` waits for the preferences as part of start-up (so the app never opens in the device's theme and switches), then sets `themeMode` and a `GlassScope`. A failed read uses the defaults instead of blocking the app. Before the database is open (splash, start-up error screen) the app follows the device.
- **Date format: `DateStyle.current`, process-wide, like `Intl.defaultLocale`.** Dates are written by about thirty calls to plain functions (`shortDate`, `longDate`, `dayLabel`…), many outside a `BuildContext`. Threading a style parameter through all of them was rejected as churn with no safety gain. Instead `PreferencesNotifier` sets `DateStyle.current` whenever it loads or saves, so it is in place before anything recomputes, and on a change `CentsyApp` marks every element for rebuild once (screens kept alive by the shell would otherwise keep old dates). Providers that cache formatted text (the dashboard's Coming up) also watch the date format. Both mechanisms have tests that fail without them.
- **Reminders switch.** Off schedules an empty plan (cancelling everything); items keep their own reminder settings for when it is turned on again, which asks for notification permission.

### ADR-036 App lock: a device-bound PIN gate over the mounted app; `local_auth` for biometrics and recovery
**Status:** Accepted (2026-11-22, M3.9b)
- **What it protects against.** Someone picking up an unlocked phone or an unattended Windows session (SECURITY_REQUIREMENTS §2). It is a gate, **not encryption**: the database stays encrypted with the device key (ADR-014) whether or not a PIN is set, so a forgotten PIN never makes data unreadable.
- **Where the settings live: platform secure storage** (`AppLockStore`, next to the database key), not `app_settings`. The lock belongs to the device: a backup never carries a PIN to another device, a restore never changes or removes the lock, and the lock can be read before the database opens. The keys are the PIN record, biometrics on/off, device recovery allowed, auto-lock time, failed attempts and the end of the current wait. "Hide in recent apps" is an ordinary device preference in `app_settings` (ADR-035).
- **The PIN:** 4 to 8 digits, stored as `pbkdf2-sha256$120000$<salt>$<hash>` (16-byte random salt, PBKDF2-HMAC-SHA256 on `crypto`'s HMAC, checked against the RFC 7914 vectors, run in an isolate, constant-time compare). A short PIN has little entropy, so the real defence is the **wait after wrong PINs**: five free tries, then 30 s, 1 min, 5 min, then 15 min each. The wait is stored, so restarting the app does not reset it, and clamped to the current step, so moving the clock back cannot lengthen it. Moving the clock **forward** does shorten a wait; that is accepted for a gate whose data is encrypted anyway. Data is never erased after wrong PINs.
- **Biometrics and recovery through `local_auth`** (BiometricPrompt on Android, Windows Hello on Windows), behind `DeviceAuthenticator`:
  - Biometrics are optional, confirmed once when turned on, and offered straight away on the lock screen; the PIN always works.
  - **Forgotten PIN:** the device's own screen lock confirms the user, who then sets a new PIN or turns the lock off. This is allowed only if the device had a secure screen lock **when the PIN was set**. Otherwise anyone holding the phone could set up a screen lock and get in, and the lock screen says the only way back is to clear Centsy's data and restore a backup.
- **The gate (`AppLockGate`) sits in `MaterialApp.builder`, above the keyboard shortcuts.** The app stays mounted under the lock screen (`Offstage` + `ExcludeFocus` + `TickerMode`), so the place in the app and a half-filled form survive locking. Meanwhile it is not painted, takes no input or focus, is hidden from screen readers, and its providers pause (Riverpod pauses listeners under a disabled `TickerMode`). Back is swallowed while locked. While the lock settings load, the splash covers the app. If they cannot be read, an error screen with "Try again" stays over it: a lock that opens when it fails would not be a lock. The provider does not auto-retry.
- **Auto-lock** (Immediately, the default, or after 1, 5 or 15 minutes) counts time spent in the background (`AppLifecycleState.hidden` to `resumed`) on a **monotonic stopwatch**, so changing the device's clock cannot skip it. Every start begins locked. Centsy's own system dialogs (file pickers, the notification permission prompt, the biometric prompt) send the app to the background too, so they run inside `whileOwnDialog`: returning from them locks only after 10 minutes.
- **Hide in recent apps (Android):** `FLAG_SECURE` through a method channel (`app.centsy/privacy`; `com.frnz.centsy/privacy` since M7.6) in `MainActivity`. It blanks the recent-apps preview and blocks screenshots. It is not offered on Windows, which has no equivalent.
- **Android changes `local_auth` requires:**
  - `MainActivity` extends `FlutterFragmentActivity`;
  - the `USE_BIOMETRIC` permission (already listed as allowed in SECURITY_REQUIREMENTS);
  - AppCompat `DayNight` launch and normal themes, which need `androidx.appcompat`. Without them BiometricPrompt crashes on Android 7–8, and the minimum SDK is 24.
- **Rejected:**
  - a lock in `app_settings`: it would travel in backups, could lock a restored device with an unknown PIN, and cannot be read before the database opens;
  - deriving the database key from the PIN: a forgotten PIN would lose the data, and every start would need the PIN before anything (including reminders) could run;
  - replacing the app with the lock screen: it would lose navigation and form state on every auto-lock.

### ADR-037 Debts: a `debts` row on a receivable or loan account; every amount comes from the ledger
**Status:** Accepted (2026-11-22, M4.1a). Builds on ADR-007.
- **Shape.** A debt is one receivable (owed to me) or loan (I owe) account plus a `debts` row: direction, counterparty, an optional yearly rate in basis points (for reference only), an optional due date and notes. A trigger keeps the pairing (owed to me ↔ receivable, I owe ↔ loan; a live account of the same profile), and `account_id` is unique, so an account holds at most one debt. The account is named after the counterparty and follows renames.
- **No stored amounts.** The schema plan had `original_principal_minor`; it is **dropped**. A stored amount could disagree with the ledger as soon as the first transaction was edited or deleted, which ADR-006 avoids for balances. Instead, from live postings on the account:
  - **lent or borrowed** = the account's increases (the first amount, an amount already owed when the debt was added, and any lent or borrowed later);
  - **repaid** = its decreases;
  - **outstanding** = lent or borrowed − repaid (= the account's display balance);
  - **interest** = the category postings of repayment transactions (`debt_repay`, `debt_collect`) that touch the account. A fee charged straight to the loan is an increase, not interest.
- **Money moves only through `LedgerService`** (`DebtService`):
  - **New debt through an account:** a transfer (`debt_lend` / `debt_borrow`).
  - **A debt from before Centsy:** an opening balance, so it changes net worth but never income or spending.
  - **Repayment of a loan:** `DebtRepaymentDraft`, with interest as an expense.
  - **Collection on a receivable:** a new `DebtCollectionDraft`, with interest as **income** (FINANCIAL_ENGINE §3).
  - Each use case is one database transaction: the account, the row and the first transaction exist together or not at all.
- **Overpayment** is recorded as asked: the balance flips sign and the debt shows as overpaid by the excess. The engine's `DebtCalculator.overpayment` gives that excess, so the screen can warn before saving.
- **Lifecycle.** A settled debt is filed away by archiving its account. A debt with any history, even deleted transactions, cannot be deleted, the same rule as accounts. Deleting an unused account deletes its debt.
- **Navigation.** Debts stay inside Accounts (DESIGN_SYSTEM §5). They are not a ninth top-level section, so the `Ctrl+1…8` order is unchanged.
  - The Accounts screen lists open debts in their own Debts section. Their accounts are left out of the "What you have" / "What you owe" groups, so they are not shown twice.
  - A debt has no separate address: `/accounts/<account id>` shows the debt page when the account holds one, so every link to the account (dashboard cards, the archived list) lands there.
  - New and edit open as full-screen forms (`/accounts/debts/new`, `/accounts/debts/<id>/edit`); payments open as sheets (M4.1b).
- **Not in M4.1:**
  - interest computed from the rate (amortisation and payoff projections are Pro, PRD §4);
  - reminders before a debt's due date;
  - turning an existing plain loan or receivable account into a debt (the schema allows it).

### ADR-038 Credit card statements are derived from the ledger; payment reminders join the recurring plan
**Status:** Accepted (2026-11-22, M4.2a). Builds on ADR-006, ADR-031; R-02.
- **No statements table.** A statement is not stored. From the card's `statement_day`, its live postings give what was owed when the latest statement closed (on or before today) and the credits dated after it (`ActivityQueryRepository.cardStatus`, one index-only read). The engine's `CardCalculator` turns those into the statement balance, what is left to pay, the due date, available credit and the share used (FINANCIAL_ENGINE §6). Editing or deleting a back-dated purchase or payment updates the statement immediately; a stored statement would go stale, the problem ADR-006 avoids for balances.
- **What counts as paying the statement.** Every decrease after the statement date (payments, refunds and other credits) pays it down; new purchases go on the next statement and never add to it. Paying more leaves nothing due, never a negative amount. This is how bank statements read; it matches "statement balance" vs "current balance" (R-02).
- **No statement yet** while the card has no transaction on or before the statement date (a card added mid-cycle). Its next `due_day` and everything owed are shown instead, as for a card with no statement day.
- **Month ends.** A statement or due day past a month's end falls on its last day. A statement's due date is the first due day *after* its statement date, so "due on the 10th" after a statement on the 20th is the next month's 10th.
- **Not modelled:** minimum payment, interest charged by the bank, grace periods. These are not in the data and would be guesses; the bank's own charges are recorded as transactions.
- **Payment reminders** (`accounts.due_reminder_days`, schema v6): a per-card choice of days before the due date, the same choices as recurring items. They are planned with the recurring reminders (ADR-031): one plan, so the scheduler's "replace everything" stays correct, and one Settings switch. One reminder per card, for the current due date and only when something is due. It is replanned on every ledger change, so it always says the amount still due, and a card paid in full has none. The next month's reminder is planned once its statement closes, the next time the app opens. Payloads start with `card:` and open the card; recurring payloads stay the bare template id, so notifications already scheduled keep working. Ids are FNV-1a of `card:<account id>:<due date>`, apart from recurring ids.

### ADR-039 Reconciliation: cleared flags on postings, a `reconciliations` row per statement, reconciled entries locked until undone
**Status:** Accepted (2026-11-23, M4.3a). Builds on ADR-006 (balances from the ledger), FINANCIAL_ENGINE §4, §5 and §8.
- **What is stored.** `ledger_entries.clear_status` (`uncleared, cleared, reconciled`, in v1) and, new in schema v7, `ledger_entries.reconciliation_id` plus a `reconciliations` table: account, statement date, statement balance (display terms, as printed), status (`in_progress, completed`), completed time. A posting is `reconciled` exactly when it names a reconciliation (column CHECK), and triggers keep that reconciliation live, completed, on the posting's account and dated on or after it. A reconciliation cannot reopen, move or be removed while postings name it; its postings go back to `cleared` first. One reconciliation in progress per account (partial unique index).
- **The figures.** Cleared balance = every reconciled posting + the postings cleared now dated on or before the statement; difference = statement − cleared balance (`ReconciliationProgress`, engine). A new statement cannot be dated before the account's last completed one, so every reconciled posting is dated on or before the current statement and the sum is right. Cleared postings dated after the statement are not counted and stay cleared for the next one.
- **Completing** marks those cleared postings `reconciled`. It is refused while there is a difference unless the user approves an adjustment: a normal `adjustment` transaction for the difference, dated on the statement date, memo "Reconciliation adjustment", reconciled with the rest. Nothing is written silently.
- **Cancelling** a reconciliation in progress removes it but keeps what was ticked (the flags are on the postings), so the next attempt starts where this one stopped.
- **Unlocking.** Reconciled transactions stay refused by `LedgerService.edit/delete` (`reconciledLocked`). After the user confirms, `ReconciliationService.editReconciled` / `deleteReconciled` undo every reconciliation the transaction belongs to and edit or delete it, in one database transaction. Undoing (also on request, `undo`) puts the postings back to `cleared`; the reconciliation is in progress again when it is the account's latest and none is open, else removed (reopening an older one would count later reconciled postings in its balance).
- **Edits keep cleared flags** when the same account still has a posting of the same amount (each old cleared posting keeps at most one new one cleared); a changed amount or account comes back `uncleared`, because it no longer matches what the statement showed. This replaces "edits reset to uncleared".
- **Sync.** Postings sync inside their transaction, so ticking, completing and undoing bump the transactions' `version` and `updated_at` like any edit. Reconciliations are ordinary synced rows.
- **On screen (M4.3b).** The account page's **Reconcile** button opens `/accounts/<id>/reconcile`, a working page above the shell: the statement form when none is in progress (with the last finished one and Undo), else the figures (statement, ticked total, difference in words) beside the transactions to tick off. **Finish** completes when matched; with a difference it asks first and names the adjustment (amount and date) before recording it. Its toast offers Undo, which undoes the reconciliation and deletes the adjustment. **Stop reconciling** cancels and keeps the ticks. Changing or deleting a reconciled transaction (the transaction editor, its details, a debt payment) asks first, then goes through `ReconciliationService` (`editReconciled`, `deleteReconciled`, or `unlockThen` around another service's change, all one database transaction).
- **Rejected:** storing the cleared balance (would go stale when a back-dated entry changes, ADR-006); posting the difference automatically; a separate "cleared" table (the flag belongs to the posting, and the v1 schema already had it).

### ADR-040 Multi-currency: user-stored dated rates, exact in both directions; totals convert what they can and list the rest
**Status:** Accepted (2026-11-23, M4.4a). Builds on ADR-003 (integer money), FINANCIAL_ENGINE §1, §3 ("Convert") and §6.
- **What is stored.** Schema v8 adds `exchange_rates`: profile, base and quote currency, the rate as decimal text, the day it applies from, and a source (`manual` only: typed by the user, or taken from an exchange they recorded). One live rate per pair and day (partial unique index). The text has one spelling (no sign, no leading or trailing zeros, ≤ 18 significant digits; column CHECK), which `ExchangeRate.parse` produces. Rates are never fetched: Centsy stays offline (privacy-first), and a fetched rate is not the rate the user actually got.
- **Exact arithmetic.** `ExchangeRate` is a `BigInt` fraction. Converting rounds once, half away from zero, to the target's minor units. `inverse` swaps numerator and denominator, so a rate stored one way converts the other way exactly, never through a rounded decimal.
- **Which rate applies.** `RateBook.find(from, to, day)`: the most recent rate on or before the day, in either direction (the more recent of the two; the direct one on a tie). A rate dated after the day is never used, and nothing falls back to 1:1. This keeps conversion working when the base currency changes in Settings, without rewriting rates.
- **Totals.** `CurrencyTotals.convert` gives the full `total` only when every part has a rate (as before). It now also gives `known` (base part plus every part a rate converts) and `unconverted` (the rest). The dashboard shows `known` in its figures and lists `unconverted` under them, so a missing rate leaves an amount visible and unconverted, never silently dropped or guessed. Figures convert at today's rates (`rateBookProvider`).
- **Exchanges.** Moving money between accounts in different currencies is an `fx` transaction through the FX clearing equity category (engine `FxTransferDraft`; balanced per currency, never income or spending). `CurrencyExchangeService.record` can also keep the rate it used (`ExchangeRate.implied`: arrived ÷ left, 6 decimals) as of the exchange's date, in the same database transaction. It keeps none for an exchange dated after today.
- **Saving a rate** for a pair and day replaces the live one, in either direction: the latest one typed is the one meant. Replaced and deleted rates are soft-deleted for sync. Rates cannot be dated after today.
- **On screen (M4.4b).**
  - A new account can be in any supported currency; it stays fixed once created.
  - Add records an exchange when a transfer's two accounts differ in currency: amount sent, amount received, the implied rate shown, and "Keep this rate" (on by default; off and explained for a future date).
  - An existing same-currency transfer cannot be turned into an exchange by editing (a different transaction type); the user deletes it and records the exchange. Exchanges themselves are not editable, like card payments and debt movements.
  - Settings → Exchange rates lists rates by pair (a rate and its inverse are one pair), newest first, the first marked "In use". Rates can be added (from today or earlier) and deleted, with undo.
  - The Accounts screen's group totals convert like the dashboard.
- **Not converted (deliberately):**
  - Budget limits count spending in their own currency only (FINANCIAL_ENGINE §6, `budgetUtilization`).
  - ~~The analytics report lists other currencies separately.~~ Decided in M4.5 (ADR-041): reports convert.
  - A day's spending in the Transactions list is shown per currency.
- **Rejected:** fetching rates from a provider (network access, a third party learns which currencies you hold); storing only "1 foreign = x base" (breaks when the base currency changes); floating-point rates; converting at the transaction's own date for balances (a balance is held now, so it is worth today's rate).

### ADR-041 Reports over any period: comparisons like for like, date rules in the engine, figures converted at each period's last day
**Status:** Accepted (2026-11-23, M4.5a). Builds on ADR-032 (monthly report) and ADR-040 (rates). PRODUCT_REQUIREMENTS §5: year over year and custom periods are Pro (FREEMIUM_STRATEGY §1).
- **One place for the dates.** `ReportPlan.of(period, today)` (engine) decides every date a report reads: the period, the part counted so far, the period before, the same dates last year, and the chart's pieces. The service only reads what the plan names and `PeriodReportCalculator` combines it, so the screens never do date arithmetic.
- **The period before.** A period of whole calendar months (a month, a quarter, a year) steps back the same number of whole months: November → October, Q3 → Q2, 2026 → 2025. Any other range steps back its own length in days (Nov 10–Dec 9 → Oct 11–Nov 9). Stepping a 30-day range back by a month would compare ranges of different lengths.
- **Last year.** The same dates a year earlier. A month end stays a month end (Feb 1–29, 2028 → Feb 1–28, 2027, so a whole February compares with a whole February). A day the target month lacks becomes its last day.
- **Like for like while under way.** Comparisons cover only as much as has passed: on Nov 23, November 1–23 compares with October 1–23 and November 1–23 last year, never part of a month against a whole one. The report's own figures still cover the whole period, transactions dated ahead included, as on the dashboard and in the monthly report (`current`), and the part so far is kept beside them (`soFar`, `CategoryChange.amountSoFar`), which is what changes are computed from. Before the period starts, comparisons cover the whole periods.
- **The chart.** Days for up to 31 days, calendar months for up to 24 months, calendar years beyond; the first and last pieces clipped to the range. Each piece carries the same dates last year.
- **Currencies (settles ADR-040's deferral).** Every figure converts other currencies at the user's rate on the last day it covers, or today while that day is ahead (`ReportCalculator.rateDate`); a currency without a rate on that day stays listed apart (`otherIncome`, `otherExpenses`), never 1:1. So the current month converts at today's rates, as the dashboard does (the two agree), and a past period keeps the figures it had: adding today's rate doesn't rewrite last year. The monthly report converts the same way (each trend month at its own last day). A rate the user dates back reaches the periods after it.
- **Rounding.** Totals convert as totals (equal to the dashboard's); each category converts on its own, so categories can differ from the total by a minor unit per currency. Shares are computed from the categories and still add up to 100 %.
- **Performance.** One indexed range read per date span (`FinancialSummaryService.cashFlows`, categories read once). A year with last year beside it is 28 reads: 87 ms cold at 50,000 transactions on the host when run alone (budget 500 ms, benchmark-tagged).
- **Pro.** `Feature.advancedReports` marks year over year and custom periods as Pro. Like the other limits it is reported but not enforced until billing exists (`EntitlementService.allows`, `isPro`); the month report stays Free.
- **On screen (M4.5b).** Analytics offers Month (the monthly report, unchanged), Year and Custom.
  - Year and Custom show the plan's comparisons in words, last year first, then the period before unless that is last year (a whole year).
  - Their dates are named in full ("Jan 1 – Nov 23, 2025"), so "so far" is never vague.
  - A comparison period with nothing recorded is said once ("Nothing recorded in 2025 to compare with") rather than as differences from zero.
  - Categories compare with last year only. The summary carries the period before.
  - The chart (`ComparisonChart`) shows one measure at a time, spent or money in, with last year as a neutral bar beside it: four bars a piece don't fit twelve months on a phone.
  - Custom starts on the last three whole months.
  - When `allows(advancedReports)` is false, a card explains Pro in place of the report; Month always stays.
- **Rejected:** converting each transaction at its own day's rate (needs per-day, per-currency sums for every span: more queries, for a difference that only shows with large rate swings; can be revisited behind the same `ReportPlan`); converting everything at today's rate (past reports would change whenever a rate is added); comparing a month under way with the whole month before with a percentage (the M3.7 screen already avoided that; the new reports compare like for like instead).

### ADR-042 Attachments: the bytes live in the encrypted database, typed from their content, never changed
**Status:** Accepted (2026-11-23, M4.6a). Deviates from DATABASE_SCHEMA as first written (`local_path`, files on disk) and SECURITY_REQUIREMENTS §4 (`attachments/` in the backup ZIP).
- **Where the bytes are.** Two tables (schema v9): `attachments` describes a file (name, type, size, SHA-256; synced in Phase 5), `attachment_contents` holds its bytes as a BLOB (local only, one row per live attachment). Both are in the sqlite3mc database, so:
  - a receipt is encrypted at rest like every amount and payee, with no second cipher or key to manage (ADR-033's reason for avoiding home-made file encryption applies here too);
  - backup and restore carry attachments with nothing new: `VACUUM INTO` copies them, the passphrase re-key encrypts them, the row counts and schema fingerprint cover them (tested end to end);
  - adding or removing a file and its description is one database transaction, so they cannot disagree after a crash, and no loose file is left in the app's folder, the gallery or a temp directory.
- **The cost.** The database grows with every file, and a backup passes through memory once (ADR-034). Bounded by 10 MiB per file and 10 files per transaction. The backup limits (1 GiB file, 2 GiB database) still apply. Revisit (a streamed save, or moving bytes to encrypted files) if real libraries approach them. SQLite reads a BLOB only when that column is selected, and lists never select it (`watchFor`, `watchCounts`).
- **Typed from the bytes.** JPEG, PNG, WebP, GIF, HEIC and PDF only, recognised by their signature (`AttachmentType.sniff`). The name is shown, never trusted: a `.jpg` that is a PDF is stored as a PDF, and HTML, SVG, archives or programs are refused, so nothing Centsy keeps can run as a script when it's opened. The type list is also a CHECK, so a crafted backup can't bring other types in.
- **Names, not paths.** Only the last part of a picked path is kept, without control characters, at most 120 characters with the extension kept (CHECK: no `/` or `\`, no control characters, 1–255 characters).
- **Never changed.** Type, size, hash and transaction are fixed once added (trigger); only the name can change. The bytes are written once (trigger) and must be exactly the described size. Every read compares them with their SHA-256 and reports damage rather than returning wrong bytes. The data check confirms bytes exist exactly for live attachments; it doesn't hash every file, because sqlite3mc's per-page authentication already catches damaged pages.
- **Removing.** Removing an attachment deletes its bytes at once; the description stays, marked deleted, for sync.
- **Deleted transactions.** Their attachments are kept, so undo brings everything back. `purgeDeleted` removes them 30 days after the transaction was deleted, long after undo is offered: deleted transactions can only be restored from the undo toast, so nothing reachable is lost.
- **Free.** Local attachments are part of the Free product; PRODUCT_REQUIREMENTS §5 makes only syncing them to the cloud Pro (`remote_key`, `upload_state`, Phase 5).
- **Rejected:** files in the app's folder with a path in the table (they'd need their own encryption and key handling, could disagree with the database after a crash, and need a second backup path); content-addressed bytes shared between attachments (reference counting for a rare case); keeping a removed file's bytes for undo (a removed receipt should be gone; removing asks first on screen instead).
- **On screen (M4.6b, 2026-11-23).** Files are attached from a transaction's details or its editor through the system file dialog (`file_picker`: the Android system picker with no storage permission, the Windows open dialog). Picked bytes are read into memory, never copied to a folder, and refused above 10 MiB before being read in full. Photos are shown in the app (zoomable); PDFs are not rendered: the viewer offers **Save a copy** through the system save dialog, so a readable copy only ever exists where the user put it. Centsy never writes a temporary file to hand a PDF to another app. A new transaction holds picked files in memory and attaches them right after it is saved; an edited transaction's files are saved at once, apart from its other fields. Removing asks first. `purgeDeleted` runs once at each start, in the background.
  - **Not chosen:** taking a photo with the camera from inside Centsy (`image_picker`, a new dependency and permission; the Android picker already offers recent camera photos); rendering PDFs in the app (a PDF engine is a large native dependency and attack surface); opening a file in another app directly (needs a readable temp copy and a file-sharing provider).

### ADR-043 Sign-in: Supabase Auth with emailed codes through the pure-Dart `gotrue` client, only in builds given a backend
**Status:** Accepted (2026-11-27, M5.1a). Settles the "candidate" in ACCOUNT_AND_AUTHENTICATION §2 and ADR-011 for authentication.
- **Emailed one-time codes only, for now.** The user types the code from the email; there is no link to tap. It works the same on Android and Windows with no deep links, browser hand-off or OAuth client set-up. The local Supabase templates (`supabase/templates/sign_in_code.html`) send the code for both the first sign-in, which creates the account, and later ones. Google sign-in is a later milestone. It needs OAuth client IDs and, on Windows, a browser loopback redirect. Passwords are not offered (§2).
- **`gotrue`, not `supabase_flutter`.** `gotrue` is Supabase's own pure-Dart auth client (MIT, the same repository as `supabase_flutter`). `supabase_flutter` would also bring `app_links`, `url_launcher` and `shared_preferences`, and by default keeps the whole session, access token included, in shared preferences. Centsy needs none of them: there are no links to handle, and the session goes in secure storage.
- **What is kept, and where.** `SecureSessionStore` (platform secure storage, like the database key and the app lock, ADR-036) keeps only the user id, the email and the refresh token. The access token is in memory only. The sign-in belongs to the device and is never in the database, so a backup never carries it to another device and a restore never signs anyone in or out.
- **No background network.** The client is built with `autoRefreshToken: false`. The access token is refreshed only when `accessToken()` is asked for one, which sync will do from M5.3. A signed-in app that isn't syncing makes no network calls, and start-up stays offline (`restore` only reads secure storage). Parallel refreshes share one request, because a refresh token works only once.
- **Ending a sign-in.** If the server refuses the refresh token (revoked, expired, user deleted), the device is signed out and the session cleared. Being offline, a server failure or rate limiting keeps the sign-in. Sign-out clears the device first, then revokes the token on the server when the session is in memory. Sign-out never touches the local data, and signing in links nothing yet: that is guest migration, M5.5.
- **Backend from build settings.** `CENTSY_SUPABASE_URL` and `CENTSY_SUPABASE_ANON_KEY` are passed with `--dart-define`; no address or key is in the code or git. Without them, `authServiceProvider` is null: no account features, no network code runs, as in guest mode. Only `https` is accepted, except plain `http` to this computer or the Android emulator's host (`10.0.2.2`) in debug and profile builds, for the local Supabase. The anon key is public by design (RLS protects data); the service-role key never ships.
- **Local backend.** `supabase/config.jsonc` (Supabase CLI, `npx supabase start`, Docker) runs Postgres, Auth, the API gateway and the Mailpit mail catcher. Realtime, Storage, Edge Functions, Studio and analytics are off until a milestone needs them. A hosted project comes later; its production settings (SMTP, rate limits, templates) are set in its dashboard and recorded when it is created.
- **Errors in the app's terms.** `AuthProblem`: invalidEmail, wrongCode (Supabase doesn't distinguish wrong from expired), tooManyAttempts, offline, server, sessionEnded. Nothing logs an email, code or token.
- **Rejected:** `supabase_flutter` (above); a hand-written GoTrue client (more code to secure, same protocol); keeping the full session JSON (puts the access token on disk); refreshing on a timer (network calls while idle).

### ADR-044 Sync server: one table of JSON records, reached only through two Postgres functions
**Status:** Accepted (2026-11-27, M5.2, product-owner choice). Changes CLOUD_SYNC_ARCHITECTURE §1 (Edge Functions) and §7 (mirrored tables).
- **One record per aggregate, as JSON.** `centsy_sync.records` holds, per user, the latest state of each synced aggregate (`entity`, `id`, `payload jsonb`, `server_version`, `deleted`, `schema_version`, `hlc`, `device_id`). Children travel inside their parent (ledger entries in `transaction`, budget lines in `budget`). Fourteen entities are allowed (`centsy_sync.is_entity`). The server never reads data for display (§1), so typed columns would buy little, and every local schema change would need a matching server migration. The app's schema version travels with each record instead.
- **Checked on the server anyway:** ownership (each record is keyed by `auth.uid()`; a user's ids, change ids and versions are their own namespace), versions (§5), the change envelope (UUIDs, entity, `upsert`/`delete`, version, clock ≤ 64 characters), payloads (an object, ≤ 64 KiB, naming its own id) and, for transactions, **L1**: at least two entries, each a non-zero whole `amount_minor` within 64 bits and a three-letter currency, summing to zero per currency in `numeric` (no overflow, no floating point). A delete removes the payload from the server at once and keeps a tombstone.
- **Postgres functions, not Edge Functions.** `public.sync_push(device_id, schema_version, changes)` and `public.sync_pull(since, page_size)` run through Supabase's RPC endpoint with the user's own token. A push (≤ 200 changes) is one database transaction; changes apply in order, each with its own result: `applied`, `duplicate` (the first answer repeated, from the idempotency ledger), `conflict` (the server keeps its version and sends it back) or `rejected` (with a reason code, also remembered). A malformed call fails as a whole. No second runtime to deploy, secure or test.
- **Versions are the cursor.** A per-user counter (`centsy_sync.user_state.last_version`) numbers every applied change. The push holds that row's lock to the end, so versions are handed out and become visible in order, and a pull with `since` = the last version seen can never skip one. The records table is the pull feed (it holds latest states), so there is no separate `sync_changes` log.
- **Locked down three ways.** The tables are in schema `centsy_sync`, which the API does not serve; nothing in it is granted to `anon` or `authenticated`; and RLS is on with owner-only read policies, in case a grant is ever added by mistake. The functions are `SECURITY DEFINER` with an empty `search_path`, refuse callers without a user (`28000`), and are not executable by `anon`.
- **Housekeeping.** `centsy_sync.prune()` (pg_cron, daily at 03:17) drops tombstones after 180 days and remembered answers after 30 days, and records the highest pruned version per user: a pull from behind it, or from ahead of the server, answers `resync_required` (§6). Deleting the auth user deletes all their sync data (cascade), ready for M5.7.
- **Rejected:** typed mirror tables with server triggers repeating the local rules (three times the work, a server migration per local schema change); Edge Functions (a Deno runtime that would call Postgres for atomicity anyway); a global sequence for versions (cross-user ordering is never needed, and per-user numbers leak nothing about other users' activity).
- **Left to later milestones:** turning a delete of a still-referenced account or category into an archive (§5) is conflict policy (M5.4); integrity digests (§8) come with the full sync test matrix (M5.8).

### ADR-045 Sync client: changes captured by SQLite triggers, payloads read when sent
**Status:** Accepted (2026-11-27, M5.3a, product-owner choice). Changes CLOUD_SYNC_ARCHITECTURE §2 (outbox row with the payload, written by the repository) and DATABASE_SCHEMA `sync_outbox`.
- **Capture by trigger.** Schema v10 adds 30 `AFTER INSERT/UPDATE/DELETE` triggers (`lib/core/database/sync_triggers.drift`) on the synced tables. When the record's profile has `cloud_enabled = 1`, each marks the record pending in `sync_outbox` (one row per record, `UNIQUE (entity, entity_id)`) in the same SQLite transaction as the change. Every write path is covered, including future ones and raw SQL, with no repository changes. Postings mark their transaction, budget lines their budget, profile-scope settings the one `settings` record of the profile.
- **Payload read when sent.** The change is built from the record as it is when pushed, so several edits are naturally one change (the coalescing §2 asks for). `generation` counts edits; the sent change (with its change id, base version and HLC) is stored on the row and resent byte for byte until answered. An edit while in flight is sent afterwards, from the new version. This makes a lost answer safe: the resend gets `duplicate`, never a conflict with itself.
- **Pulled writes are not captured.** They run in one transaction that holds `applying_remote` in `sync_state`; the triggers skip writes while it is there (a temporary table cannot be used, as triggers in the main schema cannot see it).
- **Applying a pull.** All pages are fetched, then written in one transaction ordered by entity (things pointed at first, parents and originals before subcategories and refunds), each record in a savepoint. A record a local rule refuses is retried after the others, then kept in `sync_conflicts` as `apply_failed` with the server's copy; it never stops the rest, and the cursor moves on. A record changed here too is skipped (the push settles it); a held conflict gets the server's newer side. Payload columns this schema lacks are ignored, missing ones take their defaults.
- **Not sent:** the local edit counter, `server_version`, the profile's `remote_user_id` and `cloud_enabled`, postings' copies of their parent's date and state. Attachments and devices are not captured yet (attachment files sync later, ADR-042).
- **Deletions** are sent as `delete` (no payload, as the server requires). Other devices set `deleted_at` (and `updated_at`) from the change's HLC time, the deleting device's edit time, so the time is approximate there. Restoring sends the whole record again.
- **Turning on** links the profile to the account and queues every record once (the first upload). It refuses when the account already holds another profile (merging is M5.5) or when the profile or database is linked to another account.
- **Rejected:** writing outbox rows with payloads in each repository (about 18 write paths; one that forgets is silently never synced); a change log of every edit (more rows and upload for no gain, since the server keeps latest states only).

### ADR-046 Sync on screen: when the app syncs and what it says
**Status:** Accepted (2026-11-27, M5.3b). Completes CLOUD_SYNC_ARCHITECTURE §3 (triggers) on top of ADR-045.
- **Only while the app is open** (`SyncRunner`, like recurring generation): when it starts, when it comes back to the foreground, when the user signs in, every 5 minutes, and 5 seconds after writes pause. The write trigger syncs only when a change is waiting to be pushed, so a sync's own writes never start another. No OS background jobs.
- **Only when it can:** the build has a backend, someone is signed in, and sync is on for the profile. Guest builds create no runner work at all. Signed out, edits are still queued (capture follows `cloud_enabled`, not the sign-in) and go up after signing in again with the same account.
- **Problems are quiet unless asked.** `SyncController` keeps how the last sync ended; Settings → Account's Sync card shows it. Automatic syncs never interrupt; Sync now answers with a toast. Offline is not logged.
- **Turning on asks first** and says what is uploaded (records, not attached files) and that the copy is encrypted in transit and at rest but not end to end (SECURITY_REQUIREMENTS). The privacy notice gains the same point. A refusal (another profile on the account, M5.5) leaves sync off and says why.
- **Turning off** keeps the data here and in the account, and the link and queue; edits made while off are not captured.
- **Status** (on or off, waiting changes, held items, last success) is read again after every database write; the queries are small.
- **Rejected for now:** OS background sync (WorkManager / Task Scheduler), and a sync indicator outside Settings; both can come with conflict review (M5.4) if needed.

### ADR-047 Conflicts: what settles by itself, what the user chooses
**Status:** Accepted (2026-11-27, M5.4a). Makes CLOUD_SYNC_ARCHITECTURE §5 concrete on top of ADR-045; schema v11. **The record-level rule is narrowed by ADR-049 (M5.4c):** records that settle by themselves now merge field by field when their last agreed version is known; the whole later record wins only when it is not.
- **The user chooses** for transactions (edit against edit, and edit against delete), debts, goal allocations and reconciliations: they carry money. Accounts too when their currency or class differs on the two sides, or one side deleted the account. Everything else settles by itself.
- **The later edit wins** for the profile, categories, budgets, savings goals, recurring templates, exchange rates and the other account edits, by the two sides' HLC stamps (CLOUD_SYNC §4). The device's stamp is the one on its sent change; the server's comes with the conflict answer (`server_hlc`) or the pull. Schema v11 keeps both on the held item (`local_hlc`, `remote_hlc`), so the rule can run whenever the server's side arrives. Both devices compare the same two stamps, so they agree on the winner.
- **Record, not field, level.** §5 asks for field-level last-writer-wins, which needs the common ancestor of the two versions; the client does not keep it, and without it a field merge cannot tell "changed here" from "unchanged here". The whole record of the later edit wins instead. Profile settings are the exception: each value carries its own `updated_at`, so each setting takes its later value and one set on one side only is kept (a setting removed on one side comes back).
- **How a side wins.** This device's version: the record takes the server's version number and is queued again, so the server accepts it on the next push (in the same sync). The server's version: written here over the local change, which is dropped. A later-wins that a local rule refuses is left for the user.
- **Choices** (`SyncStore.resolve`): keep mine, keep theirs, and for transactions keep both: the server's version stays and this device's becomes a new transaction (new ids, not a recurring occurrence, entries uncleared so nothing is reconciled twice; attached files stay with the original). A change the server rejected: send it again, or dismiss it (it stays on this device; its next edit is sent again). A pulled record this device could not write: try again, or dismiss it. Keep theirs needs the server's side: when an answer was repeated without it (a lost answer), the pull cursor is moved back so the same sync's pull brings it.
- **Deleted while used.** A pulled deletion of an account or category that a live transaction on this device posts to is turned into archiving it, and the archived record is sent back, so every device ends up with it archived (§5).
- **Self-healing.** After every pull, records that could not be written before are tried again (what they point at may have arrived). A rejected change that is edited and then accepted closes its item.
- **Log.** Settled items stay in `sync_conflicts` with their resolution (`auto_mine`, `auto_theirs`, `auto_merged`, `mine`, `theirs`, `both`, `retried`, `applied`, `dismissed`, `synced`) for 30 days, then are removed. Payloads never leave the encrypted database.
- **Rejected:** keeping each record's last synced version to merge fields (a second copy of every record for little gain on low-risk data); settling transactions by time (a lost amount would go unnoticed).

### ADR-048 Sync review screen
**Status:** Accepted (2026-11-27, M5.4b). The screen for ADR-047's choices.
- **Where:** Settings → Account → Sync review (`/settings/account/sync`), reached from the Sync card: a Review button when items are held, a Sync log button otherwise. No badge outside Settings yet (ADR-046 still holds); the card says how many items need review.
- **What is compared:** this device's record **as it is now** (what keep mine would send, read by `SyncStore.currentLocal`) against the server's or other device's version kept on the item. Not the change as first sent: an edit made after the conflict is what keep mine uploads, so that is what the user must see.
- **In words, not JSON:** a record is shown as labelled lines (`sync_item_text.dart`): names instead of ids for accounts, categories and goals (deleted ones too), amounts formatted in their currency (the account's or goal's when the record has none), dates in the user's date style, codes in words; ids, stamps, colours and sort orders are hidden. The lines that differ are marked by weight and a dot, and read out as "different". A reference to something not on this device says so. Side by side from 560 px, stacked below.
- **Asking first:** keep mine, keep theirs and dismiss replace or drop a version, so each asks with what it does; keep both and retry lose nothing and do not ask. After a choice a sync starts in the background so the choice reaches the server; its problems show on the Sync card as usual. An item settled meanwhile says so; a server version a local rule refuses changes nothing and says so.
- **The log** lists what settled by itself in the last 30 days (`auto_mine`, `auto_theirs`, `auto_merged`), newest first, named by the version kept. The user's own choices are not listed: they made them.
- **Rejected for now:** choosing per field (needs the field merge ADR-047 declined); choosing for many items at once (few items are expected; each carries money).

### ADR-049 Field-by-field merge for records that settle by themselves
**Status:** Accepted (2026-11-27, M5.4c, approved by the product owner). Replaces ADR-047's record-level rule where the last agreed version is known; schema v12.
- **Why:** under ADR-047, a category renamed on one phone and recoloured on the other kept only the later edit's whole record, so the other change was lost silently. §5 asks for field-level last-writer-wins; that needs the version both sides started from.
- **The last agreed version** (`sync_base`, one row per record: the server's payload and its version) is saved when a push of the record is applied (the payload sent) and when a version from the server is written here (pull, keep theirs). It is removed when the record is deleted. Keep mine and a merge record the server's side as agreed, because this device has now seen it. It is kept only for the entities that settle by themselves: profile, accounts, categories, budgets (with their lines), savings goals, recurring templates and exchange rates. Profile settings already merge per setting, and money records always wait for the user, so neither needs it. It is local and never sent. Like every other table, it lives in the encrypted database.
- **The merge** (`field_merge.dart`, three-way against the agreed version, with this device's record **as it is now**): a field changed on one side only keeps that change; a field changed on both sides to different values takes the later edit's value (HLC stamps, as in ADR-047); otherwise the server's value stays. `updated_at` takes the later of the two. A field one side lacks (a newer app's column) takes the other side's. Budget lines merge line by line by id: one added on either side is kept; one removed on one side and unchanged on the other is removed; one removed on one side and changed on the other follows the later edit. Removals are soft (`deleted_at`), so they normally merge as an ordinary field. Values compare ignoring key order, because the server's JSON does not keep it.
- **Outcome:** a merge equal to the server's version is keep theirs (`auto_theirs`), and one equal to this device's is keep mine (`auto_mine`). Otherwise the merged record is written here at the server's version and queued, so the same sync sends it and every device gets it (`auto_merged`; the log item keeps the merged record as its local side and says "Combined the changes from both devices").
- **Falls back to ADR-047's whole-record rule** when there is no agreed version yet (records last synced before v12, until their next sync), when either side is a deletion, or when a local rule refuses the merged record (for example two lines for one category added on different devices). Accounts whose currency or class differs, and money records, still wait for the user.
- **Rejected:** merging money records field by field. An amount from one side next to an account from the other would be a transaction neither device entered. Also rejected: filling `sync_base` at migration from records with no pending change, which assumes every column a pull ignored is absent. Bases fill naturally on the next sync of each record.

### ADR-050 Joining an account that holds another device's data
**Status:** Accepted (2026-11-27, M5.5a data layer and M5.5b screens, approved by the product owner). Builds ACCOUNT_AND_AUTHENTICATION §3–4.
- **Why:** turning sync on refused an account that already holds another profile (`cloudHasOtherData`, ADR-045). A device used on its own first then had no way to join. §4 asks the user to choose: merge both, use cloud data on this device, or keep this device local only.
- **One profile per account.** `profiles.remote_user_id` is unique, and the app works in one profile. So "Merge both" moves this device's records into the account's profile. The account's profile record and settings win. This device's profile settings fill only the keys the account does not have. Device settings (theme, lock, onboarding) stay this device's.
- **Built beside, swapped like a restore.** Both choices build a new database next to the current one (`migration-work/`), from a full read of the account (`look`). The current database is only read. The new one is checked, then `commit` marks it ready as `centsy.restore-ready.db`, and the next open swaps it in and keeps the replaced database under `backups/` (ADR-033, `BackupService.applyPendingRestore`). A failure at any step leaves the device as it was. The product owner chose this over asking for a `.centsy` backup file first.
- **Writing the account's data** reuses the pull (`SyncStore.link` + `applyPulled`) into the empty database, with this device's device id and clock carried over, so it is the same as an empty device joining (ADR-045).
- **Adding this device's records** ("Merge both", `MigrationBuilder.addLocal`) copies them row by row, in dependency order, into the account's profile. Ids are kept, except where a match is combined. Server versions are cleared, and the capture triggers queue every copied record, so the next sync uploads them as new records.
- **Matches** (`MigrationBuilder.plan`, product-owner choice "accounts + categories"):
  - These combine by themselves: the three equity categories (by their system key) and starter categories still under their starter name, at the same level.
  - These are offered and combine only if ticked:
    - accounts with the same name (ignoring case and spacing), kind and currency;
    - other categories with the same name and type at the same level.
  - A subcategory matches only under a matched parent, and combines only when its parent does.
  - An account with a debt record or reconciliations on either side is never offered: those belong to one account's statements and terms.
  - Combining moves this device's postings, budget lines, goals and recurring items to the account's record, and drops this device's copy.
  - Transactions are never deduplicated.
- **Conflicts inside the copy:** an exchange rate this device has for a pair and day the account already has is not copied (the account's is kept). Budgets are kept side by side; one profile can then have two monthly budgets.
- **Checks before swapping:**
  - Before "Merge both", the full data check runs on this device; problems block the merge (`MigrationBlockedException`, §3 step 3).
  - The new database must give every account the sum of both sides' balances (a combined account adds up), hold every transaction of both sides, and pass the full data check (`MigrationCheckException` otherwise).
  - §3 step 7's server-side counts and hashes are not built. Instead, the first sync after the swap must apply every upload; refusals and conflicts show on the Sync card as usual.
- **"Keep this device local only"** changes nothing: sync stays off and the user stays signed in (product-owner choice; §4 said sign-in is cancelled, but sign-in and sync are separate here, ADR-043).
- **Rejected:**
  - Rewriting `profile_id` in place in the current database. The profile and reconciliation triggers forbid it, and a failure halfway would leave a mixed database.
  - Two profiles on one device (one per account) needs profile switching, which the app does not have.

### ADR-051 Cloud backups are passphrase-encrypted `.centsy` files in Supabase Storage
**Status:** Accepted (2026-11-28; data layer M5.6a, screens and the daily backup M5.6b). Encryption and schedule chosen by the product owner. Builds CLOUD_SYNC_ARCHITECTURE §9.
- **The same file as a local backup** (ADR-033): `CloudBackupService.backUp` runs `BackupService.create`, which does the full data check, the snapshot, the re-key and the read-back. So a cloud backup restores through the same checks as a local one (`BackupService.stage`), and either kind can be restored on any device.
- **Always encrypted with a passphrase; the server cannot read it.** This differs from sync (readable on the server, SECURITY_REQUIREMENTS §5): a backup is restored as a whole file, so the server never needs its contents. The passphrase (8+ characters) is chosen when cloud backup is turned on. It is kept in platform secure storage (`SecureCloudBackupKeyStore`, beside the database key, the app lock and the sign-in) with the account it belongs to, so backups can run by themselves. Another account on the same device does not use it. It is never in the database, never logged and never sent. Restoring on another device asks for it.
  - *The cost:* a forgotten passphrase makes the cloud backups useless. Synced data is unaffected. Turning cloud backup off forgets the passphrase on this device; the backups stay in the account.
  - *Rejected:* no extra encryption (simplest, but the server could read every backup); a random key kept in the account (restoring needs only sign-in, but it protects only against a leaked bucket, not the server operator).
- **Where:** the private bucket `backups`, folder `<user id>/`, names `centsy-backup-YYYYMMDD-HHMMSS.centsy` in UTC (`CloudBackupNames`), so they sort by time and devices in different time zones agree. The time in the name is the backup's time; the server's own times are not used.
- **Server rules** (`supabase/migrations/20261128000000_cloud_backups.sql`, tested in `supabase/tests/cloud_backup_test.sql`). Policies on `storage.objects` for signed-in users only:
  - read, add and delete only in the user's own folder;
  - add only names in the backup format;
  - add at most 30 files (`centsy_storage.backup_count()`, a security-definer helper that only counts the caller's own files, in a schema the API does not serve);
  - no update policy, so an upload never replaces a backup.
  - The bucket accepts only `application/octet-stream`, at most 50 MiB per file. That is also the free plan's global limit; a larger backup is refused before uploading (`tooLarge`).
- **Retention** (`CloudBackupRetention`, the app's job): the newest backup of each of the 7 most recent days that have one, then the newest of each of the 4 weeks before them (Monday to Sunday, UTC). The newest is always kept. Old backups are deleted only after the new one is listed with its full size. A failed delete does not fail the backup; it is tried again after the next one. The server's limit of 30 bounds a client that never deletes.
- **Client:** `SupabaseCloudBackupApi` calls Storage's REST API with the user's access token (the anon key as `apikey`, never the service key): list, upload (`x-upsert: false`), download (streamed to a `.partial` file with a size cap) and delete. Failures become `CloudBackupProblem`s (offline, signed out, not set up, too large, full, not found, server); details only in logs, without file contents. Work files live in `cloud-backup-work/` beside the database and are removed after every step.
- **Schedule** (M5.6b): a daily backup while the app is open, plus Back up now; no OS background jobs, as for sync (CLOUD_SYNC_ARCHITECTURE §3). "Daily" is once per local calendar day per account, recorded on the device (setting `cloud_backup.last`, device scope, never synced), so it follows the user's day rather than a fixed 24 hours. The unattended backup never backs up data the check finds problems in (Back up now asks instead), and waits 30 minutes after a failure.
- **Separate from sync:** cloud backup needs a sign-in, not sync. A restored backup brings its sync tables with it, as a local restore does (the device id and cursor of the device that made it; IMPLEMENTATION_STATUS M5.3a).
- **Not covered here:** Pro gating waits for billing, as sync does. Deleting the account deletes its backups (ADR-052, M5.7).

### ADR-052 Account deletion is a security-definer database function, after the app deletes the backups
**Status:** Accepted (2026-11-28, M5.7). Builds ACCOUNT_AND_AUTHENTICATION §6. Not yet audited by a third party (SECURITY_REQUIREMENTS §3).
- **What goes, at once:** the auth user, with its identities, sessions and refresh tokens (cascade in `auth`); its sync data (`centsy_sync` references `auth.users` on delete cascade, ADR-044); its cloud backups. The documentation allowed up to 30 days; nothing waits, so nothing is left to purge later.
- **How:** `public.delete_account()` (`supabase/migrations/20261129000000_account_deletion.sql`, tested in `supabase/tests/account_deletion_test.sql`), `security definer`, callable by signed-in users only, deleting only `auth.uid()`. It locks the user's row, refuses with `backups_remain` (SQLSTATE 55000) while the user's backup folder holds any file, then deletes the auth user. Called again for an account already gone (a lost answer), it answers `{"deleted": false}`.
  - *Why not a service-role Edge Function* (the original plan, §6): sync is already Postgres functions with Edge Functions off (ADR-044). A definer function gives the same elevated step without a service key anywhere or a second runtime to deploy and test. No client ever holds elevated keys either way.
- **Backups first, through Storage:** Storage objects are not tied to the auth user, and Storage refuses deleting them with SQL (the `protect_objects_delete` trigger; the files would stay behind in the object store). So the app deletes the backups with the user's own token (`CloudBackupApi.delete`, the existing own-folder policy), then calls the function. A backup arriving in between (another device's daily backup) makes the function refuse; the app deletes again and retries, 3 times in all.
- **No upload after deletion:** the backup insert policy also requires `centsy_storage.account_exists()`, which takes a key-share lock on the user's row (the lock a foreign key takes). An upload that holds the lock first commits before `delete_account()` can lock the row; the backup is then found, so the deletion is refused and retried. One that comes later waits, then is refused. An access token outlives the account by up to an hour; with it, sync finds nothing and can store nothing (the foreign keys), and backups can be listed (none) but not added.
- **On the device** (`AccountDeletionService`): after the server confirms, sync is unlinked from that account (`SyncStore.unlink`, below), the cloud backup passphrase kept for it is forgotten, and the device is signed out. Each step runs on its own; one that fails is logged and does not keep the device signed in. The data on the device stays. If the server fails, nothing on the device changes; backups already deleted stay deleted, and the message says so.
- **Unlinking** (`SyncStore.unlink`, also offered on the Sync card as "Stop syncing with that account" when the device's data is linked to another account, which other devices of a deleted account are): sync off, and every trace of the account goes. That means the profile link, the queue, held and settled items, agreed versions, the cursor and each record's server version. The data is as if never synced, so turning sync on with any account uploads everything (`enable`). The device id and the clock stay. It waits for a running sync, so its answers cannot land afterwards. Signing in to the old account again (if it still exists) then offers the merge choices (ADR-050).
- **Confirmation:** a dialog lists what happens (ACCOUNT_AND_AUTHENTICATION §6) and the Delete button works only once the account's email address is typed. There is no undo, so there is no snackbar (DESIGN_SYSTEM).
- **Not built:** "Erase this device" (the user can delete the app's data through the OS); a store subscription link (no billing yet). A device that was offline at deletion, or crashed between the server's answer and unlinking, stays linked; its Sync card offers to stop syncing with that account once someone signs in again.

### ADR-053 The sync test matrix, and what it changed
**Status:** Accepted (2026-11-28, M5.8a). Product owner's choices: M5.8 is split into the matrix tests for what is built (M5.8a) and the full resync with integrity digests (M5.8b); a record lost with a pruned tombstone is deleted, or held when edited here.
- **The matrix** (CLOUD_SYNC_ARCHITECTURE §10) runs as two devices on one account writing through the app's own services, against the server's rules in memory (`test/features/sync/sync_matrix_test.dart`), with the rows the real API changes also through the local Supabase (`test/cloud/sync_matrix_live_test.dart`). Each scenario ends with both devices agreeing on every synced row, nothing queued, nothing held and a clean full data check. A "kill" is the database file closed between the server's work and the app's, then opened again: everything sync needs survives on disk.
- **Two devices agree on a deleted record being deleted, not on what it last held.** A deletion carries no data (ADR-045), so each keeps its own last version; restoring sends the whole record again.
- **Edits are never stamped behind the record's own stamp.** Every repository writes `updated_at = max(now, previous)`, as most already did. Budget lines, goals, goal set-asides and the profile's base currency used the bare clock, so a device whose clock was behind the one that made a record failed the `updated_at >= created_at` check when editing it. Deleting a goal also stamps after all its set-asides, so one undone in the same moment is not brought back when the goal is restored.
- **A device's own change answered as a conflict is not a conflict.** It happens when a change is sent again after the server forgot its answer (30 days), or after the device was restored from an older backup of itself. When the server's copy is exactly what the device sent (JSON compared regardless of key order and times), the device takes the server's version, or sends its newer edit on top of it. The item closes as `same` and is not shown in the sync log. Before, a transaction was held for review with two identical sides.
- **Clock skew** is accepted, by design (§4): edits made one after another always end with the newest, because a device's stamps never fall behind one it has seen, and transactions are held whatever the clocks say. Edits that did not see each other, of kinds that settle by themselves, are ordered by their stamps, so a device whose clock runs ahead wins them, the same on every device.
- **Offline longer than retention** stops syncing with "needs to download everything again" and changes nothing on the device until M5.8b. M5.8b: download everything from version 0 and write it as a pull; a record this device had synced that the server no longer holds was deleted elsewhere, so it is deleted here as a pulled deletion is (an account or category still posted to is archived), or held as "deleted elsewhere, edited here" (keep mine / keep theirs) when edited here meanwhile. The integrity digests (§8) come with it. Built as ADR-054.

### ADR-054 The full resync sets the server's records against the device's, and integrity digests check them
**Status:** Accepted (2026-11-28, M5.8b). Builds the product owner's choice recorded in ADR-053: a record lost with a pruned tombstone is deleted, or held when edited here.
- **A full resync runs by itself.** When a pull answers `resync_required` (the device missed tombstones the server dropped after 180 days, or holds a cursor the server never issued), the sync pulls every record from version 0 and calls `SyncStore.resync` instead of stopping. A resync remembered from an interrupted sync is made first, before pushing, so a change to a record deleted elsewhere is held as such instead of being sent against a record the server no longer has. Until it has been written in its one transaction the resync stays required, so a cut pull leaves the device as it was.
- **The server is the reference, and nothing is deleted because the server lost it.** In `resync`, every record the device has synced (it has a server version) is set against the server's set:
  - **The server's version is newer:** it is written, as in a normal pull. A held item gets the server's newer side.
  - **Same version, different content** (a fault): the server's version is written, unless the device has changed the record (the push settles that).
  - **Newer here than on the server:** the server was restored to an older state. The device's record is sent again over the server's version.
  - **Absent from the server at or below `pruned_through`:** it was deleted elsewhere, and its tombstone dropped:
    - deleted here like a pulled deletion, dated now, never before its last edit, and left without a server version;
    - an account or category still posted to is archived, and sent back as new;
    - changed here (queued, sent, or held): held as a conflict with the other side deleted, which the review shows as "Deleted on another device and changed on this one". Keep mine sends it again as new; keep theirs deletes it here; keep both works for transactions.
  - **Absent from the server above `pruned_through`:** the server lost it, so it is sent again as new. This also covers the profile and its settings, which are never deleted.
  - **Deleted here and absent from the server:** its server version is forgotten, and nothing is sent or held.

  `sync_pull` now answers `pruned_through`, taken from the last page so a tombstone dropped while paging counts as dropped. A server that does not send it counts as 0, so every absent record is sent again, never deleted.
- **A server restored from its own backup reuses version numbers.** A device whose cursor is ahead of the restored server resyncs in full at once. A device whose cursor the server's counter has already reached again, because other devices sent their records back, cannot be told by the server. Its integrity check finds the reused versions and repairs them: within a week, or at once with Check now. The matrix tests this case.
- **Integrity digests (§8).** `public.sync_digest(exclude)`, a stable security-definer function for the signed-in user only, answers four things:
  - per kind of record, the count of live records and the md5 of their `id:server_version`, ordered by id and joined by commas;
  - per account and currency, the postings of live transactions summed, as text, never floating point;
  - `feed_version`, the newest version among the records it holds;
  - `pruned_through`.

  The app computes the same from its own database (`SyncStore.localDigest`, the `DigestPart` md5 in `sync_digest.dart`). Records waiting to be sent or for the user are left out on both sides, at most 1000 of them; they differ on purpose until they settle.
- **When the check runs.**
  - **When:** after the first sync, weekly, after any full resync, and on demand (Settings → Account → Sync → Check now).
  - **Where in the sync:** after the pull and before the last push, and only when the device's cursor has reached `feed_version`. Otherwise another device has synced meanwhile, the result means nothing, and nothing is recorded. `feed_version` is used rather than the user's counter because a dropped tombstone can hold the highest version, which no pull ever reaches.
- **What a difference triggers.**
  - The differing kinds (transactions too, for a balance) are pulled again in full and set against the device by the same rules, the cursor kept. The check then runs again.
  - If the second check matches, the result is `repaired`.
  - If not, it is `mismatch`, and a full resync runs straight away and is checked once more. A mismatch after a full resync is recorded but does not trigger another resync, so a persistent fault costs at most one resync a week.
  - The result (`sync_state.integrity`: time, result, names of the kinds that differed) is shown on the Sync card and logged by name only, never with amounts.
- **Not built:** a server-side "history id" that would let the server itself say it was restored; the integrity check covers that case instead. The digest pulls everything again for a targeted repair (the API has no per-kind pull), but writes only the differing kinds.

### ADR-055 One feature table, gates in the use cases, enforcement off until Pro can be bought
**Status:** Accepted (2026-11-28, M6.1). Builds FREEMIUM_STRATEGY §2–3 and §6, decisions D-1 (account counting) and D-3 (lifetime is local Pro only).
- **One table.** `EntitlementService` (`lib/features/entitlements/`) holds the only map from plans to features. A feature is either counted or included:

  | Feature | Free | Lifetime | Pro (subscription) |
  |---|---|---|---|
  | `activeAccounts` | 5 | unlimited | unlimited |
  | `activeGoals` | 3 | unlimited | unlimited |
  | `activeRecurring` | 3 | unlimited | unlimited |
  | `advancedReports` | — | ✓ | ✓ |
  | `cloudSync` | — | — | ✓ |
  | `cloudBackup` | — | — | ✓ |

  `canCreate(feature, activeCount)` answers counted features, `allows(feature)` included ones (asking the wrong kind is an assertion), `isPro(feature)` whether Free lacks it (for the PRO badge), and `usage` gives the "3 of 5" counters. Nothing outside the service names a plan.
- **Accounts (D-1).** Counted kinds are `EntitlementService.countedAccountKinds`: cash, bank, e-wallet, savings, investment and other asset. Credit cards, loans, other liabilities and receivables are never limited, so tracking debt stays free (a debt's account is a loan or a receivable). Archived and deleted accounts don't count.
- **Gates live in the use cases**, whoever calls them:
  - `AccountRepository.create` and un-archiving (`setArchived(archived: false)`), so the account form, debts and onboarding all go through it. The refusal is `AccountViolation.limitReached`, checked before anything is written. `AccountService.create` rolls back the opening balance with it.
  - Goals and recurring templates were already gated (M3.5, M3.6): creating, reactivating and restoring.
  - `SyncService.turnOn` and every sync, and `GuestMigrationService.look` (joining an account is turning sync on), refuse with `SyncProblem.notIncluded` before anything is sent or read.
  - `CloudBackupService.turnOn` and `backUp` refuse with `CloudBackupProblem.notIncluded`. Listing and restoring the account's backups, and turning cloud backup off, never ask: they are the user's own data.
  - Advanced reports: the Analytics screen shows the Pro card instead of the Year and Custom views (M4.5b).
- **Only creating is refused** (FREEMIUM §3). What exists stays visible, editable, usable and exportable. Transactions can be recorded in every existing account. Records arriving by sync, guest migration or a restored backup are never refused. Over the limit after a downgrade, every item keeps working, and the counter reads "7 accounts" with "The free plan includes 5. Extra accounts keep working."
- **Undo counts.** Undoing an archive, or bringing back a deleted goal, is checked like any other way back. When it fails, the toast says why, as goals already did.
- **Enforcement stays off in the app until Pro can be bought (M6.3).** `entitlementServiceProvider` is Free with `enforcesLimits: EntitlementService.enforcedInApp`, which is false unless the app is built with `--dart-define=CENTSY_ENFORCE_LIMITS=true`. Refusing with no way to upgrade would only take features away. Tests run every gate enforced and not. Screens show the limits now: the counters, the PRO badge on the Sync and Cloud backup cards, and "Part of Centsy Pro. Open to everyone until Pro is available."
- **The client check is not the security boundary.** The plan comes from a verified, signed entitlement token, and the server refuses sync and backup uploads for accounts without a cloud entitlement (R-06), so a patched client gains nothing it could keep. Both are built in M6.2 (ADR-056).
- **Not built** at the time: the upgrade sheet and the downgrade banner (built in M6.5, ADR-061), and purchases (built in M6.3).

### ADR-056 Server-signed entitlement tokens, verified on the device, and the server's gate on the cloud
**Status:** Accepted (M6.2). Builds on ADR-012 and ADR-055.
- **Where the plan comes from.** The server keeps what each account has bought in `centsy_billing.entitlements` (`supabase/migrations/20261201000000_entitlements.sql`), a schema the API does not serve, granted to no client role, with RLS on. One row per purchase: `tier` (`lifetime` or `pro`), `source` (`play`, `msstore`, `server`), `product_id`, `expires_at` (null only for lifetime), `grace_until` (the store retrying a payment), `revoked_at` (refund). Only the server writes it: store verification from M6.3, an operator until then. Deleting the account deletes its rows; the purchase itself is restored from the store (M6.3).
- **What is signed.** `public.entitlement_claims()` (security definer, signed-in users only) answers `{v: 1, sub, iat, refresh_after, tiers}` for the caller. `refresh_after` is a day after `iat`. Each tier carries `until`, the time the app stops trusting it offline:
  - Pro: the earlier of the paid period's end and a week from now, plus 14 days of offline grace (FREEMIUM §6), so a cancelled or refunded subscription stops counting at most three weeks after the device was last online;
  - lifetime: never (null). A refunded lifetime goes at the next check;
  - Free: no tiers.
- **Who signs.** The `entitlement` Edge Function (`supabase/functions/entitlement/index.ts`, the first Edge Function; the edge runtime is now on in `config.jsonc`). It reads the claims through the API **with the caller's own access token**, so the database decides who is asking and an invalid token gets nothing. It never uses the service role key. It adds `kid` and `typ: "centsy.entitlement"` and signs with Ed25519 (WebCrypto): `base64url(payload JSON) "." base64url(signature over the first part's ASCII bytes)`. `verify_jwt` is off for the function because the API checks the token when the claims are read.
- **Keys.** The private key is a secret of the function (`CENTSY_ENTITLEMENT_SIGNING_JWK` and `CENTSY_ENTITLEMENT_KEY_ID`): `supabase/functions/.env` locally (git-ignored, written by `dart run tool/entitlement_dev_key.dart`), `supabase secrets set` on the hosted project. The app has the public keys built in (`--dart-define=CENTSY_ENTITLEMENT_KEYS=kid:key[,kid:key]`, `EntitlementKeys`), never downloaded. Several let a new key ship before the server signs with it. A build without keys trusts no token and is Free. The production key pair is made in Phase 7.
- **On the device** (`lib/features/entitlements/`):
  - `verifyEntitlementToken` checks the signature with the key named by `kid` (pure-Dart Ed25519 from `cryptography`, the same on Android and Windows), then `typ`, `v` and that `sub` is the signed-in account. Unknown tiers from a newer server are left out. `EntitlementGrant.tierAt(now)` is the best tier still trusted: Pro over lifetime over Free, so lifetime takes over when a subscription ends.
  - The last token is kept in platform secure storage with its account (`EntitlementStore`), like the sign-in. It is not in the database, so a backup never carries it, and it is verified again on every read, so editing it gets Free at best. It counts only while that account is signed in.
  - `PlanService` reads the kept token and checks with the server. `PlanController` reads the kept token at start and after signing in, without going online. It asks the server by itself only when nothing is kept for the account, or when a paid plan's token is due (`refresh_after`). A signed-in Free app that isn't syncing therefore makes one call ever, not one a day (ADR-043). **Check again** on the new Plan card asks on demand. A failed check keeps the plan as it was and says why.
  - `entitlementServiceProvider` takes its tier from `planTierProvider`. Enforcement stays as ADR-055 decided: off in the app until M6.3.
- **The server's gate on the cloud (R-06).** `public.sync_push`, `sync_pull` and `sync_digest` moved unchanged into `centsy_sync` (their bodies qualify parameters with their names, so the names stay). They are no longer callable by clients, and new public functions of the same signature call `centsy_billing.require_cloud()` first. Without an active Pro subscription they raise `not_entitled` (P0001) before anything is read or written. The backup insert policy also requires `centsy_billing.cloud_allowed()`. Listing, downloading and deleting backups, deleting the account and asking for claims stay open. Lifetime has no cloud (D-3). The app maps `not_entitled` to `SyncProblem.notIncluded`. A refused upload with room left in the account is `CloudBackupProblem.notIncluded` (Storage answers the plan and a full account alike).
- **The gate is off until Pro can be bought.** `centsy_billing.settings.enforce_cloud` is false, matching the app (ADR-055). The pgTAP and live tests run it both ways. M6.3 kept both off until release (ADR-057, product-owner decision of 2026-11-28).
- **Clock.** Offline limits use the device clock, so setting it back keeps a paid plan longer offline. That affects only features on the device; the cloud is decided by the server's clock.

### ADR-057 Google Play Billing verified and recorded by the server, followed through Play's notifications
**Status:** Accepted (M6.3). Builds on ADR-055 and ADR-056.
- **Product-owner decisions (2026-11-28).** Buying needs a Centsy account: guests are asked to sign in first, and buying as a guest tied only to the Play account comes later, if at all. The Free limits and the server's cloud gate switch on **at release**, once the products exist in Play Console: everything is built and tested enforced, and the switches stay `--dart-define=CENTSY_ENFORCE_LIMITS=true` and `centsy_billing.settings.enforce_cloud` (ADR-055, ADR-056). Windows cannot buy until M6.4, and development builds have no products.
- **Products.** Two subscriptions, `centsy_pro_monthly` and `centsy_pro_yearly` (Pro), and one one-time product, `centsy_lifetime` (lifetime, local only, D-3). Prices live in Play Console and the app shows the store's own price strings (FREEMIUM §4 has the proposal). The server keeps the same list (`supabase/functions/_shared/play.ts`) and decides what each gives. A product it does not know is refused.
- **Buying (Android).** `PlayBillingStore` wraps `in_app_purchase`. Both kinds are bought with `buyNonConsumable`, with Play's obfuscated account id set to `accountRef(userId)`, the SHA-256 of the user id in hex. That way Play never learns the id, and the server can tell which account the purchase was made for. `PurchaseController` hears the store's updates while the app is open (`PurchaseRunner` keeps it alive). For a bought purchase it calls the `billing-play` function, then finishes (acknowledges) it with the store **only after the server recorded it**. Then it asks for a new plan token. A purchase the server never confirms is refunded by Play after three days. The plan still comes only from the signed token (ADR-056).
- **Verification.** `billing-play` (`supabase/functions/billing-play/index.ts`):
  - It asks the Auth API who the caller is, with the caller's own token.
  - It reads the purchase from the Google Play Developer API with a service account: `purchases.subscriptionsv2.get` or `purchases.products.get`, signed in with an RS256 JWT bearer assertion through WebCrypto, so no Google library is needed.
  - It refuses a purchase whose obfuscated account id is another account's (`409 other_account`). A purchase without one, such as a promo code redeemed in the Play Store, is accepted.
  - It records the purchase, then acknowledges it with Play. The app acknowledges too; either is enough.
  - What Play says decides the row:
    - Active or canceled: Pro until `expiryTime`.
    - In billing grace: Pro until the later of `expiryTime` and now, plus 7 days. This is renewed each time the purchase is read; Play's on-hold, recovered or expired notification ends it sooner.
    - On hold, paused, expired or anything newer: not Pro.
    - Pending payment: nothing is recorded (`202 pending`), and the app asks again once paid.
    - A pending purchase that was never paid: nothing is recorded.
    - A canceled one-time product: revoked.
- **Recording.** `supabase/migrations/20261202000000_play_billing.sql`:
  - Each store purchase is its own row in `centsy_billing.entitlements`, found by `store_ref`, the SHA-256 of Play's purchase token. **Tokens are never stored.**
  - The rows also hold `store_state` and `verified_at`.
  - The M6.2 unique key (account, source, product) became two partial unique indexes: one per store purchase, and one per account and product for operator grants.
  - Three security-definer functions, executable only by `service_role`, which the billing functions hold. The app never holds that key, and the table itself stays closed even to `service_role`.
    - `billing_record_play` inserts or updates a purchase's row. It refuses `purchase_owned_elsewhere` when another account recorded it first, so one Play purchase never gives two accounts Pro. A refund stays final.
    - `billing_play_owner` finds the account for a reference.
    - `billing_revoke_play` marks a purchase refunded.
- **Notifications (RTDN).** Play publishes to a Pub/Sub topic. A push subscription posts to `billing-play-rtdn` with the secret `CENTSY_PLAY_RTDN_SECRET` in the URL, compared in constant time. *(M7.6: replaced by Pub/Sub signed push, ADR-067.)*
  - A notification is only a hint. For a subscription or one-time product, the function reads the purchase from Play again and records what Play says now. A forged notification can cause at most a re-read.
  - A voided purchase (refund or chargeback) or a revoked subscription is revoked.
  - Purchases no account has recorded, test notifications and other packages are acknowledged and ignored.
  - Failures answer 503, so Pub/Sub sends again.
  - Verifying Pub/Sub's own OIDC token is a possible hardening, not needed while notifications only trigger re-reads. *(Done in M7.6, ADR-067.)*
- **Restore purchases.** At start, while signed in with the store available, the app quietly confirms the purchases Play still has unfinished: paid after pending, or not confirmed because the server was unreachable. It never re-sends finished ones by itself. **Restore purchases** on the Plan card confirms everything the Play account owns for the signed-in account. A purchase recorded by another account is refused and explained.
- **Lifecycle covered:** purchase, pending payment, restore, renewal (a re-read updates the period), cancellation (Pro until the period ends), billing grace, on hold, recovery, expiry, refund and revocation, and lifetime.
- **Not covered:**
  - Upgrades between monthly and yearly. Play replaces the purchase: the new token is recorded as its own row, and the old one expires by its own notification. Both are Pro, so the user never loses anything in between.
  - Proration UX belongs to M6.5. **Built in M6.5 (ADR-061):** switching in the app with Play's replacement modes, and the notification handler records a replacement linked to a recorded purchase.
- **Secrets** (`supabase/functions/.env` locally, written by `dart run tool/entitlement_dev_key.dart` for a fake Google Play on port 54390; `supabase secrets set` on the hosted project): `CENTSY_PLAY_PACKAGE`, `CENTSY_PLAY_SERVICE_ACCOUNT`, `CENTSY_PLAY_RTDN_SECRET` (since M7.6 `CENTSY_PLAY_PUSH_ACCOUNT` and `CENTSY_PLAY_PUSH_AUDIENCE` instead, ADR-067). `CENTSY_PLAY_API_URL`, `CENTSY_GOOGLE_TOKEN_URL` and `CENTSY_GOOGLE_CERTS_URL` are for local tests only. The release setup is in IMPLEMENTATION_STATUS (M6.3, "Before release").
- **Testing.** The database functions are tested with pgTAP (`play_billing_test.sql`). The real Edge Functions are tested live against `test/cloud/fake_google_play.dart`, which checks the RS256 sign-in and serves purchases. The controller and the Plan card are tested with a fake store and server. `PlayBillingStore`'s plugin calls cannot be unit tested; they are on the device checklist with a Play licence tester before release.
- **N5 note (2026-11-29): when the app connects to Play.** Reading `InAppPurchase.instance` opens the Play Billing connection at once, and while connected Play Billing Library 9.1.0 sends Google its own usage logs (`firebaselogging.googleapis.com`, seen on the emulator). `PlayBillingStore` was built at launch, so every Android launch connected, signed in or not. It now connects only when first used, and `PurchaseController` uses it only while signed in with a backend, so guests and signed-out launches make no Play connection (product-owner decision; `play_billing_store_test`, and `purchase_test` checks the store is untouched when signed out or without a backend). Signed in, the logging is part of Play Billing and is to be disclosed in the privacy policy and the Play Data safety form (SECURITY_REQUIREMENTS §2, R-18).

### ADR-058 Redesign v2: the Petrol & Brass identity, Manrope, and composition on the canvas

**Status:** Accepted (product owner, 2026-11-28). Supersedes the sage palette (BRAND_IDENTITY §4) and the Montserrat choice in ADR-013's redesign R1 note. ADR-013's rule still holds: the font is bundled and never fetched at runtime.

**Context:**
- The redesign v2 audit (REDESIGN_V2_AUDIT.md) found v1's foundations sound: tokens, glass rules, contrast and motion are enforced.
- But the screens read as generic, for three reasons:
  - 67 identical bordered `SectionCard`s;
  - a hero no bigger than its neighbours;
  - no visual idea of the product's own.
- The product owner asked for a new identity and chose Direction A of three shown side by side in light and dark.

**Decision:**
- **Palette "Petrol & Brass":**
  - petrol primary, a sea-glass mark half, porcelain canvas and ink text;
  - a deep-sea dark theme designed on its own;
  - brass only for the cent (the split's seam, the mark's dot, the PRO badge).
  - Expenses stay neutral; red is still for problems only.
- **Typeface Manrope**, 400–700, 700 for headings and figures.
  - It is adopted after checking the bundled files for tabular figures at every weight, the peso sign and the true minus.
  - Static instances come from the Google Fonts API, because the upstream repository ships only a variable font.
- **Composition:**
  - section titles sit on the canvas (`SectionHeader`); content rests on borderless objects (`ObjectSurface`, `objectDecoration`) with one soft shadow in light and a faint edge in dark;
  - large amounts set their symbol and decimals smaller and lighter (`MoneyText.splitParts`);
  - two-sided money is drawn as `SplitBar`, which echoes the logo.
- **One segmented control**, `CentsySegmented`.
  - It replaces Material's `SegmentedButton` in every screen.
  - Its API mirrors `SegmentedButton`'s single choice, so screens switched by renaming.
- **Glass rules unchanged** (REDESIGN_AUDIT §7, DESIGN_SYSTEM §13).

**Consequences:**
- Every golden image changes, once in D1 and again as each screen is recomposed (D2–D9).
- Contrast tests cover the new palette unchanged (81 checks).
- The launcher icon, store icon and lockups are regenerated from the same geometry in the new colours.
- Manrope's tabular figures are wide, so `StatGroup` and the 200 % text tests keep guarding amounts against truncation.

**Follow-up (D10, 2026-11-29):** the second audit (REDESIGN_V2_AUDIT §8) closed every finding (B7 by a product-owner decision). Four rules were added rather than changed: states are never boxed; the rail scrolls on short windows; a list under a pinned header is its own focus-traversal group; a category grid drops a column rather than shrink a label. Glass costs no measurable frame time on the Android emulator or Windows (profile builds), so the glass rules stand as written.

### ADR-059 Institution branding from a bundled registry, matched by name; card colour in the existing column
**Status:** Accepted (redesign N2, 2026-11-29). Builds on ADR-058.

**Context:** The dock-and-cards brief has each account card take its institution's branding, while glass stays on the navigation. Product-owner decisions (2026-11-29): brand-inspired colours and a monogram, no official logos without permission; no masked account number; no schema change.

**Decision:**
- **A registry bundled with the app** (`InstitutionBrands`, `lib/features/shared/presentation/institution_brands.dart`). Each entry holds: a stable id, the display name, aliases, a 1–4 character monogram, one fill colour, bank or e-wallet, and an empty `logoAsset` slot. It covers 22 institutions, mostly Philippine (the default currency is PHP) plus a few international ones (HSBC, Citi, PayPal, Wise).
- **Only the name is stored.** The account's existing `institution` text is matched against the registry every time the account is drawn. Matching ignores case, spaces and punctuation, and accepts aliases. So a typed name, an imported name and a synced name all resolve the same way, and adding an institution to the registry brands existing accounts without a migration. An unknown name has no brand: its monogram is built from the name's initials.
- **The card colour goes in the existing `accounts.color` column** (ARGB, nullable, already synced and already hidden from sync review). Null means automatic, which resolves in order: the institution's colour, then the account type's card colour (`accountCardColor`; N3 changed this from the theme tint, see below). The form offers Automatic plus the 12-swatch `CardPalette`. A colour it does not offer, for example one synced from a newer version, is kept and shown as "Current colour" until the person changes it.
- **Ink comes from the fill alone** (`CardInk.on`): white or near-black, whichever contrasts more. A card keeps its colour in both themes, as a physical card does. Every registry colour and every swatch reaches 4.5:1 with its ink (tested).
- `AccountRepository.update` changes the colour only when a value is passed (`Value<int?>`, absent by default), so no other caller can clear it.
- **N3 (2026-11-29): the card is drawn in this colour.** `WalletCard` fills with `accountCardColor` and draws every mark in `CardInk`. The type fallback is a fixed `CardPalette` colour per type (`accountKindCardColor`), not the theme's tint: the theme tints are mid-tones made for icons on the canvas, and light-theme Cash reached only 4.34:1 with either ink. On the card the monogram is outlined in the ink (its own fill would vanish into the card), and the credit bar is drawn in the ink with a warning or error mark near or over the limit, because the budget status colours can't be trusted on every fill.
- **N4 (2026-11-29): the dashboard shows the cards as a deck on phones** (`CardStack`, DESIGN_SYSTEM §30), as the product owner decided: one card in front, two peeking below, and the deck owns vertical drags inside its own area. Every way of moving does the same thing: drag, the "Previous card" and "Next card" buttons, the arrow keys with the deck focused, and a screen reader's increase and decrease. The deck is one focus stop and one adjustable semantics node whose value names the front card; the cards themselves take no focus, and only the front card is in the semantics tree or takes taps. Every card is laid out (unseen ones are not painted), so all cards share the tallest one's height. Wider windows keep the list group. *Rejected:* a horizontal pager (the strip it replaces already scrolled sideways, and the brief asked for a vertical stack); moving focus from card to card (focus would jump as cards swap).
- **F1 (2026-11-29): Add is a raised round button in a notch** (DESIGN_SYSTEM §28), from the "floating action navigation bar" brief. Product-owner decisions: Manrope stays (the brief asked for Montserrat; ADR-058 stands), the dock is notched around the button rather than overlapped by it, and no haptics (the app has none). The places and routes are unchanged: Home and Activity, then Add, then Reports and More. `GlassSurface` takes an optional outline (`NotchedPillBorder`), which the clip, blur, edge, sheen and outside-only shadow follow, so the glass rules (one blur, Reduce transparency, contrast over black and white) still hold; other glass surfaces are untouched. The button lives outside the glass clip, centred on its top edge; the band beside it and the notch's gap pass taps to the page. Screen readers and Tab keep left-to-right order by explicit sort keys and focus order. *Rejected:* an overlap with a ring (the product owner preferred the notch); text on the button (the brief); a separate Add slot beside the button (two targets for one action).
- **F3 (2026-11-29): a lighter dock around the raised Add** (DESIGN_SYSTEM §28), from the "premium floating navigation dock refinement" brief. The raised button, the notch and the glass are unchanged. N1's capsule, which filled the whole slot with icon and label, gives way to a 56 × 32 px round pill behind the icon only (narrower when a slot is under 60 px), with the selected label at 600 in `onGlass`: the capsule was the heaviest shape on the dock and weighed down whichever side held the active place. The glass is 68 px (a 60 px first pass felt too thin): 12/16 labels instead of 13/18 leave room above and below the places and between icon and label. The icons became one outlined family of even weight (home, receipt, boxed chart, 2 × 2 grid), chosen by the product owner from rendered sets; the old ones mixed a solid tile, a sparkled line and thin bars. *Rejected:* shrinking the Add button (the brief); keeping the capsule but tightening it (still a block on one side); an underline or dot (too faint to identify the place); a solid bar chart for Reports (no outline form) and three dots for More (too faint beside the others); a 700 active label (widened and darkened one side).
- **F4 (2026-11-29): the notch shows only the page.** The glass's outside-only shadow is cast from the outline without its notch (`NotchedPillBorder.hull`): cast from the notched outline, it pooled inside the notch as a dark bowl under the button (reported from a dark-mode screenshot). The button's shadow is close (12 px blur) rather than `Shadows.floating`, and the button sits 6 px above the edge so the notch is shallower. *Rejected:* filling the notch with glass (that is the overlap the product owner turned down in F1); no shadow on the button (it would lose its lift on light pages).
- **F5–F7 (2026-11-29): outlined icons, lighter and closer, no active indicator.** At the product owner's requests: every dock icon stays outlined (Material Symbols Rounded, fill 0, weight 300), labels 400 and the active one 500; the dock hugs its places (62 px each, 76 px under the notch) instead of spanning the screen; and the active place is shown by the brand colour with no indicator shape (`GlassDock.activeColor`: `primary`, lifted in dark mode for 4.5:1), the F3 pill removed, since any solid shape beside the raised Add weighed down its side. Not colour only: the label weight and the screen reader's selected state also mark it. *Rejected:* a dot or a short bar under the place (another shape competing with Add); a filled icon for the active place (the product owner asked for outlined).

**Alternatives rejected:**
- *Storing a brand id.* It would need a new column and would split the name from the brand.
- *Bundling logos.* Needs each institution's permission.
- *Letting users pick any colour.* Contrast could not be guaranteed.

**Consequences:**
- No schema change, no migration and no server change.
- The registry is data: add institutions, or tune colours, in one file. The contrast test guards every entry.
- Brand colours are approximations. If an institution objects, its entry is changed or removed, and accounts keep their names.

---
### ADR-060 Windows gets Pro through the account; Microsoft Store purchases later
**Status:** Accepted (M6.4). Settles R-08 with FREEMIUM §7 option 3. Builds on ADR-056 and ADR-057.
- **Decision.** Windows has no store in Centsy for now. Pro and lifetime are bought in Centsy for Android (Google Play, ADR-057) with a Centsy account, and the Windows app gets them from the same signed plan token as any device (ADR-056). Both platforms share one verification path, and nothing on Windows ever takes payment. Microsoft Store purchases (`Windows.Services.Store` through a platform channel, recorded by the server as `source = 'msstore'`, which the schema already allows) come later, once Windows is distributed through the Store.
- **How Pro reaches the other device.** Before M6.4 a Free account was checked once and never again, so Pro bought on the phone reached Windows only through **Check again**. Now opening the Account screen calls `PlanController.checkIfStale()`. It asks the server when the last check, answered or not, is at least an hour old (`PlanController.staleAfter`) and the device doesn't already have Pro, or when a paid plan's token is due (`refresh_after`). Lifetime is re-checked too, so a subscription added on the phone for the cloud also arrives.
  - Product-owner decision (2026-11-29): only on opening Account, not at app start or on a timer. The app goes online only because the person opened that screen, so an idle signed-in app still makes no calls (ADR-043). A failed check counts as asked, so an offline device doesn't retry on every visit.
  - It waits for the kept token to be read first and doesn't repeat the first check made after signing in.
- **What the Windows card says.** Free: "Buy Centsy Pro in Centsy for Android with this account. This device picks it up from your account, or tap Check again." Pro: manage or cancel in Google Play on the Android device it was bought on. There is no Restore purchases and no buy button where there is no store.
- **Not chosen.**
  - A web checkout: it would mean a payment processor, its own server path, and a privacy policy and tax setup for a second seller.
  - Store IAP now: it needs Store distribution and a Partner Center account, and it would add a second verification path before the first has been tested on a device.
  - Checking at app start: rejected by the product owner, because it would make a call per launch from an idle Free app.
- **Consequences.** A Windows-only person cannot buy Pro until Store purchases exist; they need an Android device once. A Pro purchase shows on Windows the next time Account is opened (at most an hour after the last check), or immediately with Check again.

### ADR-061 Upgrade sheet where a limit stops something, a banner when the cloud is paused, and switching between monthly and yearly in the app
**Status:** Accepted (M6.5). Builds FREEMIUM_STRATEGY §3 on ADR-055, ADR-056 and ADR-057.
- **Upgrade sheet** (`lib/features/entitlements/presentation/upgrade_sheet.dart`, `showUpgradeSheet(context, reason:)`). Where the plan stops something, the person sees what was stopped (the same words as before), what Pro adds (no limits on accounts, goals and recurring items; Year and Custom reports; sync and cloud backup) and "Everything you have keeps working on any plan."
  - Opened by: creating or un-archiving an account over the limit (the form stays as typed), creating or reactivating a goal, creating or resuming a recurring item, **See Centsy Pro** on the locked reports card, and **See Centsy Pro** under the locked note on the Sync and Cloud backup cards (`PlanNote`). A failed undo still says why in its toast.
  - On Android, signed in with the store available, the products are bought in the sheet itself (`PlanOffers`, shared with the Plan card), and it says "You have Centsy Pro." once the new token shows it. Elsewhere it leads to Settings → Account: **See plans** (Windows, ADR-060) or **Sign in to get Pro**.
  - It only appears where a gate refused, so nothing changes while limits are not enforced (until release, ADR-055).
- **Cloud paused banner** (`CloudPausedBanner`, on Home under the data check banner). It shows when the plan no longer includes sync or cloud backup while that is on. It says which one is paused, that everything on the device keeps working and nothing is lost, and offers **Back up to a file** (Settings → Your data) and **See Centsy Pro**.
  - It can be closed for the rest of the run. Turning sync or cloud backup off, or renewing, removes it for good.
  - When the plan includes both, it reads nothing more (no sync or backup status), so the usual Home pays nothing for it.
  - Sync itself was already refused at every attempt since M6.1, and cloud backup likewise. The banner is how a person who isn't looking at the Account screen finds out.
- **Switching between monthly and yearly** (product-owner decision, 2026-11-29: in the app, not "cancel and buy again", which would bill two subscriptions at once).
  - `PurchaseController` keeps the signed-in account's own subscription from what the store owns, recognised by Play's obfuscated account id (`accountRef`, ADR-057). Purchases another account made on the same Google Play account are never offered for switching.
  - The Plan card shows "You pay monthly." or "You pay yearly." with one button to the other plan, and says the cost before the tap:
    - **To yearly**: "Yearly starts today. Google Play charges ₱499.00 now and adds the unused part of your month to the year." This is Play's `CHARGE_FULL_PRICE` replacement.
    - **To monthly**: "Monthly starts when your paid year ends and costs ₱59.00 a month from then. Nothing changes until then." This is `DEFERRED`. After asking, the card says "Pro monthly starts when your paid year ends." for the rest of the run instead of offering it again.
  - `BillingStore.switchPlan` launches Play's flow with `GooglePlayPurchaseParam.changeSubscriptionParam` (the old purchase and the replacement mode). The new purchase is confirmed like any other: recorded by the server, then finished with the store, then a new token.
  - **Server:** a switch makes a new purchase token that Play links to the old one (`linkedPurchaseToken`). A switch to monthly takes effect at the renewal, perhaps with the app closed, so `billing-play-rtdn` now reads a subscription no account has recorded. When it replaces a recorded one for the same account (or doesn't name an account), the new purchase is recorded for that account and acknowledged, so Play doesn't refund it after three days. One made for another account is left alone. A forged notification can still cause at most a read from Play.
- **Not chosen.**
  - A confirmation dialog of Centsy's own before Play's sheet: Play's sheet already confirms the price and the change, and the card states it beforehand.
  - Prorated charging to yearly (`CHARGE_PRORATED_PRICE`): Play allows it only for upgrades to a higher price per period, and yearly is cheaper per month.
  - Showing the banner on every screen, or a persistent notification: Home is where people look, and the Sync card already says it on each attempt.
- **Not verified on a device.** The switch flow, Play's answer to a deferred switch (which token the update carries) and the linked token in a real notification are covered with a fake store and a fake Google Play only. They are on the licence-tester checklist with the rest of M6.3 (IMPLEMENTATION_STATUS, M6.3 "Before release").


### ADR-062 Phase 7 in milestones; the financial audit recomputes every figure from what the person did, sharing no code with the engine
**Status:** Accepted (M7.1). Builds on ADR-003, ADR-004 and ADR-006.
- **Phase 7 in milestones.** The roadmap gave Phase 7 as one list. It is now seven milestones, in this order:
  - M7.1 Financial audit.
  - M7.2 Security review against SECURITY_REQUIREMENTS.
  - M7.3 Performance audit.
  - M7.4 Backup and recovery drills.
  - M7.5 Platform test passes. These need devices and people; Claude prepares the checklists.
  - M7.6 Signing and production keys: the Android keystore, the Windows MSIX certificate, the production entitlement key and the hosted Supabase project. These need the product owner's accounts and secrets.
  - M7.7 Store listings, privacy policy, Data safety and release docs.
- **Why another check.** The existing parity tests (M2.4, M3.3, M4.5) compare the app's SQL figures with the engine's own Dart aggregation over the same postings. If the write path posts something wrong, both sides read the same wrong postings and agree. Examples: a transfer the wrong way round, spending under the wrong category, a debt repayment that moves interest into what is owed. The integrity check doesn't catch these either, because the ledger still balances.
- **The audit book** (`test/audit/audit_book.dart`) is written from FINANCIAL_ENGINE.md alone. It imports nothing from the engine or the app:
  - Dates are `yyyymmdd` integers.
  - Amounts are integers of minor units, with its own table of exponents.
  - Rates are exact `BigInt` fractions, with its own half-away-from-zero rounding.
  - It records each action in the person's terms: money held in an asset, the amount owed on a liability, spending per expense category, earnings per income category, and what each debt lent, repaid and paid in interest. It knows nothing of the debit-positive convention.
  - From that it recomputes, by FINANCIAL_ENGINE §6: balances (current and projected), assets, owed, available, net worth, other currencies with no rate, the month's income and spending, where it went, budget lines (subtrees, other currencies), goal progress, debt progress, card statements and due dates, monthly and yearly reports at each period's rate date, and the rate an exchange implies.
- **The run** (`test/audit/audit_run.dart`) records every action through the services the screens call: `LedgerService`, `AccountService`, `DebtService`, `CurrencyExchangeService`, the rate, goal, budget and recurring repositories, and `RecurringService.generateDue`. It records the same action in the book. The book never reads the database. The run reads it only for the ids of what the app created, and for the dates automatic bills were recorded on, which are then compared.
- **Datasets** (`test/audit/audit_personas.dart`): three seeded people over about two years, January 2025 to three weeks after "today" (21 November 2026):
  - **A student:** cash and an e-wallet; a parent category; a bill on the 31st; budgets; both kinds of goal; a friend who overpays.
  - **A household:** two credit cards with statement days 25 and 31 paid from the bank; a cash advance; a car loan from before Centsy with interest; a friend who borrows more; an investment kept out of net worth; two automatic bills.
  - **Someone abroad:** PHP, USD, JPY and KWD (exponents 2, 0 and 3); typed rates; yen rates stored the other way round; dinar rates known only from exchanges; months with no rate at all; a dollar card.

  Every person also edits, deletes, undoes and refunds, sets balances, and records dated ahead.
- **What is compared** (`test/audit/financial_audit_test.dart`): every figure of the screens' own providers on the audit day, so it covers the code the screens run, and the integrity check:
  - the dashboard, every account's balance and its register's running balances;
  - cards: owed, available credit, statement, credited, left to pay and due date;
  - every month of the budget, goals and debts;
  - every month of Analytics with its categories and last month;
  - the 2025 and 2026 year reports: the whole year, so far, each month and categories;
  - the CSV export: each account's rows add up to its balance.

  Seed 7 is in the gate: three people, 2,200 transactions and about 4,700 figures, in under five seconds. `CENTSY_AUDIT_SEEDS=1,2,3` runs more.
- **The audit is itself tested.** Two tests tamper with a ledger in ways that keep it balanced and the integrity check healthy: a transfer reversed, and spending moved to another category. Each must produce differences, and the right ones: balances and registers, or Analytics and no balance.
- **Result** (2026-11-29). Seeds 1–20 for each person, 60 people with about 44,000 transactions and 94,000 figures, gave **no differences**. Nothing in the app needed fixing.
- **Not covered.** Figures whose rounding the spec leaves open are not compared: percentages and basis points (shares, savings rate, share of a goal saved or a debt paid), and daily averages. They are shown only, never stored, and already have engine tests. Reconciliation and attachments are not part of the datasets: reconciliation changes only status, plus adjustments, which are covered here, and attachments carry no money. Sync, backup and restore come in M7.4.
- **Not chosen.**
  - A second implementation inside the engine package: it would grow next to the code it checks and drift towards it.
  - Snapshot files of expected figures: they would freeze today's answers, including wrong ones.
  - Comparing with a spreadsheet: neither reproducible nor runnable in the gate.


### ADR-063 Security review: one log function that keeps error text out of release logs, release signing from outside the repo, a database privilege sweep
**Status:** Accepted (M7.2). Builds on ADR-014, ADR-033, ADR-043, ADR-044, ADR-052, ADR-056 and ADR-057.
- **How it was reviewed.** Every row of the threat model and every checklist item in SECURITY_REQUIREMENTS was checked against the code, the build files, the migrations and the Edge Functions, not against the documents. The findings and evidence are in SECURITY_REQUIREMENTS §6.
- **Logs (finding, Medium, fixed).** The threat model promised a redacting logger, but there was none. 25 places called `debugPrint` with the raw error, and `debugPrint` writes in release builds too (to logcat on Android). An error's text can carry what it was about: a server's reply, an address, a value a rule refused.
  - `logProblem(what, error, stack)` (`lib/core/logging/problem_log.dart`) is now the only log call. `what` is fixed words. A release build logs `what` and the error's type only; debug and profile builds log everything, as before.
  - A test fails when `print` or `debugPrint` appears anywhere else in `lib/`.
- **Release signing (finding, High for release, fixed in the build).** Release builds were signed with the debug key. `android/app/build.gradle.kts` now signs with the upload key described in `android/key.properties`, which is git-ignored along with `*.jks` and `*.keystore`. Without that file it falls back to the debug key, with a Gradle warning, so `flutter run --release` keeps working; Google Play refuses such a build. Creating the real keystore is M7.6.
  - R8 shrinking and obfuscation (`isMinifyEnabled`, `isShrinkResources`) are now set in the build file. Flutter turned them on already, but only as a default of its plugin.
  - Dart obfuscation needs `--obfuscate --split-debug-info`; the README "Releasing (Android)" section gives the whole store build command.
- **Database privileges (coverage added).** Each migration revoked and granted for its own functions, and each test file checked its own. `supabase/tests/privileges_test.sql` now sweeps the whole database:
  - anon can run none of Centsy's functions;
  - signed-in users can run exactly eight entry points;
  - every security definer function pins its `search_path`;
  - every Centsy table has RLS on and no client role privileges;
  - the API's schema holds no tables, and the backups bucket is private.

  It was checked by planting a careless function and table: four of its tests failed, as they should.
- **Accepted, recorded.**
  - The Play notification URL carries its secret in the query string, because Pub/Sub push can't add headers. It's compared in constant time and allows nothing but a re-read from Play (ADR-057), but platform access logs may record URLs. Pub/Sub's signed push (OIDC) is the better check; it's listed for M7.6, when the hosted project exists. (Low.) *Fixed in M7.6 (ADR-067).*
  - The account deletion function hasn't been reviewed by a third party. (Info; it stays on the checklist.)
  - A release build is only as safe as its build settings: an `https` backend (a plain `http` one is refused) and the production entitlement key, never the development key. (Info; README "Releasing".)
- **Not chosen.**
  - A logging package: one function and a test cover what Centsy needs, without a dependency.
  - Failing every release build without `key.properties`: that would break `flutter run --release` and release-mode tests on the developer's computer. Play's own refusal of debug-signed builds already stops an upload.

### ADR-064 Performance audit: every screen's data timed at 50,000–200,000 transactions; quadratic reads rewritten, long lists paged, start-up writes nothing
**Status:** Accepted (M7.3). Builds on ADR-006, ADR-027 and the PRODUCT_REQUIREMENTS §7 budgets.
- **How it was audited.** `test/performance/performance_audit_test.dart` opens an encrypted file database the production way (key, background isolate) and times start-up and each screen's data through the app's own providers, cold. The gate runs it at 50,000 transactions with host limits well above the measured times, so only a real regression fails. `CENTSY_AUDIT_SIZES=100000,200000` runs larger ledgers, printed without limits. `integration_test/startup_perf_test.dart` measures the same on screen, in profile mode, on a device or desktop.
- **Found and fixed.**
  - **Account register (critical).** `EXISTS (... e.transaction_id = t.id AND e.account_id = ?)` was answered through the account index, reading every posting of the account once per transaction. At 50,000 transactions an account never opened (the test stopped at 20 minutes). A register page now starts from the account's postings: the date of its 150th newest live posting comes from the account's covering index, and only the postings from that date look up their transactions by id (`CROSS JOIN`, so SQLite keeps that order). About 20 ms at any size, for an account holding 30 transactions or 20,000. The debt history reads its account the same way without the cut-off, and the debt interest sum, which had the quadratic shape too, is an `IN` now. The general page query keeps an `IN` for an account combined with a filter or search, which no screen asks for.
  - **Ties have one order.** Lists sort by date, entry time and creation time; rows equal on all three now come newest-entered first (`rowid DESC`) whatever plan SQLite picks, so a page is always the start of the whole list.
  - **Every start rewrote the currency table (1 s at 50,000).** The registry was upserted on each open, and an upsert sets `code`, a parent key, so SQLite searched every referencing table; postings have no index on their currency. Only missing or changed currencies are now written, never the code: an unchanged registry writes nothing (open 1,020 → 48 ms; it grew with the ledger).
  - **Search that finds nothing (2.4 s).** Category and account names were matched by a correlated EXISTS per transaction, and the page query read every match twice (once for the cut-off day). Names are now matched first, their postings found through the category and account indexes, and the page reads its newest rows once, then completes the last day through the date index (56 ms).
  - **Category use for the Add screen (364 ms).** SQLite chose the category index and read each posting row to check `is_live`. The count is now read from the partial covering index of live category postings, named with `INDEXED BY` (14 ms).
  - **The start-up ledger check held the database.** Drift runs one query at a time, and the check's three passes over every transaction or posting were one statement each (up to 1.1 s at 200,000): a screen opened meanwhile waited for all of them (1.3 s for the transaction list at 200,000). Each pass now runs in fixed steps of 20,000 rowids (nothing is read to find a step's end). The balance check (L1) keeps its single sequential read: each step returns only its non-zero sums per transaction and currency, and a transaction cut by a step's edge has its parts added up, so the result is exactly that of one pass. Tested with problems of every kind at every chunk size from 1 up; in one run at 200,000 the chunked check took as long as the whole one. The list opened meanwhile now waits about 0.1 s.
  - **Long lists were built whole.** The account register built every row of the account's history, and a first reconciliation every posting to tick off (4,500 at 50,000; 18,000 at 200,000). The register now loads the newest 150 transactions (whole days) and older ones with "Show earlier transactions"; each row's balance walks back from the current balance, so a page shows the same balances as the whole register (the financial audit checks this). Reconciliation keeps every item for "Tick all" and the figures but builds 150 at a time ("Show more transactions").
- **Within budget at 50,000 (host).** Start-up to the dashboard's figures, every list and report, and memory: see TESTING_STRATEGY §3. The PRD's dashboard budget (150 ms) holds at 200,000 too.
- **Known limits, recorded.**
  - A search finding nothing reads every transaction: 168 ms at 200,000 in a file written in date order, 1.7 s when dates and file order disagree everywhere (the test data's worst case; people mostly enter spending day by day). A search matching a category or account collects all its postings: about 350 ms at 200,000.
  - The full data check before a backup reads everything: 0.7 s at 50,000, 4.3 s at 200,000. It shows progress and runs only when asked.
  - Cold start on a mid-range Android phone (PRD: under 2 s) needs a phone; it is in the M7.5 checklist with the integration test above.
- **Not chosen.**
  - New indexes (on posting currency, or on category with `is_live`): a schema migration for what a rewritten query does without one.
  - A second database connection for the start-up check: it would have to close before a restore replaces the file, and tests use in-memory databases; chunking keeps one connection.
  - Splitting the balance check by ranges of transaction id: exact too, but it walks the index with a row lookup per posting, three times the work in total.
  - Loading the register automatically while scrolling: it sits in one scroll view with the account's summary; a button is predictable and works the same with a keyboard and a screen reader.

### ADR-065 Backup and recovery drills: the M7.1 audit run on what each recovery brings back
**Status:** Accepted (M7.4). Builds on ADR-033 (local backup), ADR-051 (cloud backup), ADR-053 and ADR-054 (sync matrix, full resync) and ADR-062 (financial audit).
- **What a drill is.** `test/audit/recovery_drill_test.dart`:
  1. Take one of the M7.1 people's two years, on an encrypted file database, with automatic bills recorded up to the audit day.
  2. Lose the data one way or another.
  3. Recover it the way a person would, through the app's own `BackupService`, `CloudBackupService` and `SyncService`.
  4. Run the **whole M7.1 audit** on the database that came back.

  Every figure on screen must equal the independent book; a drill that cannot recover must refuse with its reason.
- **What it took.**
  - The audit's comparison moved from the test into `test/audit/audit_check.dart` (`AuditCheck`).
  - `AuditRun.on(db)` points the same book at a copy of the database: a restored file, or another device.
  - The audit now reads the dates of automatic bills from the database instead of from what the run recorded. A bill recorded before a backup comes back with it and is not recorded twice.
- **The drills (seed 7):**
  - **A local backup, plain and with a passphrase.** Each person's backup is restored on a new install (no key yet) and over a device holding other data; the replaced file is kept. On a device whose key was lost, the app refuses to open its own file, and the restore saves a new key. Every figure is equal.
  - **A backup from every earlier schema version (v1–v11).**
    - The person's data is written into the real vN schema (from the Drift snapshots, with vN's triggers and foreign keys), with the tables and columns vN had. Migrations only add tables and nullable columns, so this is exactly what an older app held.
    - The file is restored, migrating forward on the way. Every row comes back column for column.
    - The only figures that differ are those of data vN could not hold: budgets before v2, goals before v3, automatic bills before v4 and debt details before v5. The test asserts each of those differences is seen and that nothing else differs. From v5 on, nothing differs.
    - The person abroad starts at v8: without exchange rates (v8), none of their peso figures can be computed.
  - **Files that cannot be restored**, each refused with its reason:
    - no passphrase, or a wrong one (one letter short, other case, a trailing space);
    - an empty file, or one cut after 22 bytes, halfway, or one byte short;
    - a flipped byte in the stored database (the ZIP's check);
    - encrypted pages changed under a manifest made to match: refused as damaged, by SQLite's integrity check, not as a wrong passphrase;
    - another backup's database under this manifest, or row counts from another backup;
    - a backup from a newer Centsy.

    After each refusal the device's file is byte-identical, nothing is staged, and the device still shows every figure. The right file and passphrase then restore on another device.
  - **The device's own database damaged** (16 KiB of the encrypted file changed): the app notices, and the backup replaces it.
  - **A cloud backup.** The household's backup is uploaded and listed on another device. A wrong passphrase is refused with nothing staged, and the right one restores every figure.
  - **Sync after restore.**
    1. A synced device keeps going after its backup: twelve expenses, an edit, two deletions and an income, all synced.
    2. It is restored from the older backup. The audit then finds the later changes missing.
    3. One sync later every figure equals the book, with nothing queued or held.
    4. A device joining the account afterwards shows the same figures.
- **Result.** Every drill recovers or refuses as described. **No app code changed.** The drills add about 45 s to the gate (they run beside the other test files).
- **Not covered.**
  - A restored device joining an account that holds other data: the M5.5 flows, tested in `join_account_test.dart`.
  - The live Storage bucket: `test/cloud/cloud_backup_live_test.dart`.
  - The system's file pickers and the restore screens on a device: the M7.5 checklists.
  - More seeds: the drills run seed 7. The M7.1 audit covers 20 seeds of the same people.

### ADR-066 Platform test passes: one checklist for the person; every integration test run on Windows, Android emulators and a mid-range phone; the account deck no longer rebuilds its cards while dragging
**Status:** Accepted (M7.5, the part that can be done without a person). Builds on ADR-062 (Phase 7 in milestones: "these need devices and people; Claude prepares the checklists").
- **One checklist.** Device checks left open since M3 were spread over IMPLEMENTATION_STATUS (Pending, Outstanding tests and many "Not done" notes). They are now gathered in `docs/PLATFORM_TEST_CHECKLISTS.md`, written for the person who runs them:
  - the devices to use (a mid-range phone, Android 7–8, a 360 dp phone at 200 %, a tablet, Windows 11 and 10) and the builds;
  - first run and everyday use; the dock and the sidebar; the account deck;
  - TalkBack and Narrator, step by step (the dock's reading order, the deck's adjust actions, amounts read as money);
  - text size, contrast and keyboard (the real shortcuts: Ctrl+N, Ctrl+1–8);
  - app lock, backup and restore with the system dialogs, reminders, attachments, and the backend and Play items (which wait for M7.6);
  - each integration test with its command and what to expect, and a findings table to hand back.
- **Run here** (§8 of the checklist): every behaviour integration test on Windows 11, on an Android 17 emulator (Pixel 10 Pro), for the wide layout and another version on an Android 15 tablet emulator, and on an Android 7.0 emulator (API 24, the lowest supported; its image was downloaded for this). Backup and restore, reminders through the real plugin and the encrypted database across a restart had never run on Android; all pass. In profile on the Pixel emulator: start-up at 50,000 transactions (dashboard 406 ms after the database starts to open), scrolling 50,000 and the process cold start (first frame built at 0.31 s, drawn at 2.6 s with the emulator's GPU).
- **On a physical phone** (TECNO Camon 40 Pro 5G, Android 16, Dimensity 7300, 8 GB, 120 Hz): every behaviour test passes, the encrypted database on an ARM build for the first time. The PRD budgets hold: the process cold start put the first frame on screen at 1.22 s after install and 0.35–0.40 s after that; at 50,000 transactions the dashboard showed 327 ms after the database began to open; scrolling 50,000 had 47 of 2,055 frames over 16 ms.
- **Found and fixed on the phone: the account deck rebuilt every card on every frame of a drag.** Its animation builder called `itemBuilder` for all cards each tick, and a card's wrappers changed shape as it came into or left view, so its element was thrown away and built again. 19 % of drag frames were over 16 ms (build 4.4 ms on average, p90 9.4 ms). Now the cards are built once per `build`, the animation reuses the same instances (Flutter skips them), and the `Opacity` and `Transform` wrappers are always there (a hidden card is still unpainted through `Visibility`). After: 9–10 % over 16 ms, build 3.0 ms (p90 5.5 ms, worst 14 ms); the rest is raster, the cards themselves. A widget test counts the card builds of one drag: 280 before, at most 5 now.
- **Findings: the deck, fixed (above).** On Android 7's short screen (411 × 683) with the keyboard up, the first-transaction test tapped a category through the floating Save bar; the form is right (it scrolls and clears the bar), and the test now scrolls the tile into view first. One harmless debug warning is explained: Drift warns about two `CentsyDatabase` instances during a restore, because the structure check compares the file with an in-memory copy of the app's schema, which has its own connection and is closed at once. The draft checklist's own mistakes (a Ctrl+Enter shortcut that does not exist, a restore offered at onboarding that is not) were corrected against the code.
- **Hands-on pass on the phone** (a release build driven over adb; the person's finger for the fingerprint and the unlock after a restart). Passes: fingerprint unlock (the system's own prompt, the PIN when cancelled), Hide in recent apps (`FLAG_SECURE`: screenshots black, the recents card blank, both back when off), a passphrase backup through the system's save screen, a restore through its open screen (wrong passphrase refused), coming back from those screens without being locked out, a camera photo attached through the system picker and opened again, the notification permission asked on the first reminder and the reminder scheduled with the system. adb cannot make TalkBack's gestures, so screen-reader behaviour was checked in the phone's accessibility tree. Five findings, all fixed:
  - **Buttons TalkBack could not press.** `Semantics(button: true, excludeSemantics: true)` around an `InkWell` drops the InkWell's tap with its other semantics: the node is announced as a button, and TalkBack's double-tap (a click on the node) does nothing. Hit: `CategoryTile` (account types in onboarding and New account, categories in New transaction), the PIN keys, the dashboard's quick actions and a split line's category button, so onboarding, a first expense and unlocking were impossible with TalkBack. Each now passes `onTap` to its `Semantics`. A new guideline in the accessibility sweep, `activatableButtonsGuideline` (`test/support/`), fails any enabled button without a tap action; onboarding and the lock screen are walked with semantics actions alone.
  - **The field being typed in sat behind the floating Save bar** ("Amount you owe now" behind "Add account", on a 393 × 886 dp phone, not only a short screen). A focused field is scrolled to the end of its scroll view, and that view ran under the bar. The four forms with a floating bar (account, debt, recurring, New transaction) had the same layout copied; it is now one `SaveBarScaffold` (`features/shared/presentation/widgets.dart`): the form still scrolls under the glass, but while the keyboard is up the scroll view ends at the bar's top. It reads the keyboard above its own `Scaffold`, whose body no longer sees it.
  - **Restore from Settings stayed on "Opening Centsy"** (the data was restored; a restart showed it). Drift's `close()` ends each query stream and waits until every listener has taken that end; Riverpod pauses providers nothing watches (the screens are gone during the reopen, and behind the app lock), a paused listener takes nothing, so the close never finished and the reopen waited on it. `CentsyDatabase.close()` now closes the connection without that wait (Drift's own close still runs and ends the streams later; closing twice is a no-op). The device test only restored from the start-up error screen, where no database is open; it now also restores from Settings (0.8 s on the phone), and a unit test closes with a paused listener.
  - **Screen-reader wording.** A sheet's backdrop was "Scrim" (Flutter's default); it is "Close" (`sheetBarrierLabel`). A `ListGroup` with one row merged that row with the group's header ("Thu, Nov 19, spent that day …, Meralco …" as one button) inside a list; each row is now its own semantics container. The recurring form's date buttons read "Change starts" and "Set an end ends"; they now say "Change start date", "Set an end date", "Change end date".
  - **Left for the person:** whether TalkBack opens the dropdown fields (Flutter's `DropdownMenu` offers an expand action, not a click); one unexplained sighting of the whole app drawn lighter after an install over the old one (not seen again); and whether the reminder arrives, also after a restart (the phone was restarted; see the status for what the system held afterwards).
- **Names in the phone's accessibility tree.** Every pressable item on Home, Activity, Reports, More and its sections, New transaction and a transaction's sheet has a name; fields are named by their labels. One finding: `InputDecoration.prefixText` is a semantics node of its own, so TalkBack stopped on "₱" before the amount field, which then said "Amount" without the currency. `AmountInput` now draws the symbol inside `ExcludeSemantics` as `prefix` and gives its label a `semanticsLabel` with the currency's name ("Amount, Philippine Peso"; without a label, a `Semantics` with the name). A wrapping `Semantics(label:)` alone would put the currency first, as a parent's label is read before its child's (`amount_input_semantics_test`). Figures are spoken as money; sentences built with `MoneyFormatter` carry the symbol ("Average spending ₱61.82 a day"), heard with TalkBack: read properly, so they stay.
- **Toasts with Undo timed out under TalkBack.** Heard on the phone: "Transaction deleted" was announced, then went after 4 s before TalkBack reached Undo, and two deletes meant to be undone stayed. Flutter keeps a SnackBar only when `persist` (by default, when it has a `SnackBarAction`); the toast draws its action as a `TextButton` in the glass card, so it timed out. `showToastWith` now sets `persist` when the toast has an action and `MediaQuery.accessibleNavigationOf` is true: it stays until used, dismissed (the SnackBar's semantics dismiss action, in TalkBack's actions menu) or replaced. Without a screen reader nothing changes. Also heard: Reports' insights and "Last 6 months" chart, the fixed amount field. Not reproduced: a transaction deleted and restored with Undo, then missing after a restart (the same steps over adb keep it; likely the "Expense saved" toast's Undo, which deletes the new transaction, reached among replaced toasts).
- **Everyday use on the phone** (§1, driven over adb after clearing the data): an account, an income, a transfer and a split expense agree on Home, Accounts, the account page (its running balance) and Activity; an edit, a delete and its Undo; close and reopen; rotation and Don't keep activities keep a half-filled form; the back button closes the sheet, then the section, then the app; the theme follows the system, and Light / Dark keep the status bar readable on either system theme. One finding: an account page's running balance caption "bal." was read aloud as written; it has `semanticsLabel` "balance after" ("owed after" on cards and loans). Noted for a product decision: Back on a filled form closes it without asking.
- **The dock, the deck, and large text on a narrow phone** (§2, §3, §5, over adb). The dock and the deck pass: the dock clears gesture and 3-button navigation; one card per drag, a short drag springs back, a hard fling moves one card, a drag beside the deck scrolls the page. At 200 % text and the largest display size (about 302 dp) labels broke inside words ("Net / wor / th", "Expen / se") and dock labels were cut ("Activ…"). Decision: **a word is never split across lines.** `TrailingRow` (a render object) puts a figure beside its label, or under it when the label's widest word would not fit, measured from intrinsic widths (`wrapsTrailing` for a label and a value that wraps); `Ellipsizes` stops one-line text reporting its full length as its minimum width; `WholeWordsText` shrinks text until its widest word fits and answers intrinsics as full-size text; one-line labels in fixed slots use a scaling-down `FittedBox`; the category tile's 10 px floor is on the drawn size. Rejected: capping the text scale (it undoes what the person chose) and ellipsis (it hides words). The accessibility sweep now fails on any word split across lines at 200 % on 300 px, 360 px, 488 px and desktop; at normal sizes two goldens shift by a pixel. DESIGN_SYSTEM §31.
- **Settings, the lock and files on the phone** (§5, §6a, §6b, over adb). Pass: Reduce transparency and Remove animations; wrong PINs warn at the third and fourth and wait 28 s after the fifth; Lock when away at 1 minute stays open after 30 s and locks after 70 s; 80 s in Restore's open screen does not lock (its own pickers get the 10-minute grace); Hide in recent apps blanks the Recents card and blocks screenshots, and off, both come back; a file that is not a backup is refused with "This isn't a Centsy backup" and nothing changes; Export CSV saves through the system save screen and every row checks against Home (still to open in a spreadsheet app). Refusing notification permission (Android 17 emulator) saves the item and the toast explains. **A 360 dp phone at 200 % text** (the Android 17 emulator at density 569, standing in for A3): Home, Add, Activity, an account page, Budgets, Goals, Recurring, Reports and Settings looked at. Found and fixed: (1) category names still broke ("Transportatio / n", "Shoppin / g") or were cut ("Housi…", "categori…"): the tile shrank the font size, and Android's non-linear table enlarges a smaller size by more (12 → 24 but 14 → 26), so the drawn word stayed too wide; text now shrinks by its drawn size (`ShrunkTextScaler`, shared with `WholeWordsText`). The sweep's scaler doubled everything up to 14 sp and so passed; it is now Android's own table, and it failed on the tiles before the fix. (2) Activity's rows read "Sal…", "Tran…": `Ellipsizes` reported no minimum width, so the amount never moved under the name; it now reports the name's first word. (3) Reports and Settings were not in the sweep; added, it found Settings rows splitting words ("trans / parency", now `WholeWordsText`) and the Reports month bars announced as buttons with no tap action (TalkBack could not choose a month; the tap is now on their semantics). **Android 7.0 (A2, emulator):** the lock screen in its fallback theme, no notification prompt, a reminder delivered at 9:00 and opened by a tap. Found and fixed: the reminder's small icon was a grey square (Android draws a small icon as a silhouette, and it was the full-colour launcher icon); it is now a white mark, `drawable/ic_notification`, generated from the mark geometry by `test/brand/brand_assets_test.dart` and listed in `res/raw/keep.xml`. Not settled: local_auth reported no biometrics on that emulator with a fingerprint enrolled, so the fingerprint switch did not show; a real Android 7–8 phone has to say whether that is the emulator. Activity's type filter scrolls sideways at this size by design ("Inco…" at the edge). That emulator, after hours up, drew Centsy black (release and debug alike, the launcher fine) until a cold boot; an emulator graphics fault, not the app. **Tablet (A4, Medium Tablet emulator, Android 15):** the sidebar in landscape, the labelled rail in portrait, the sidebar at 200 % text, and at 853 × 533 dp with 200 % text the rail scrolls and Settings opens. Found and fixed: scrolled, the rail slid under the status bar (`NavigationRail` pads itself for the status bar, and that padding was inside the shell's scroll view); a `SafeArea` now wraps the scroll view, tested at both rail widths. After the emulator was killed mid-run, the debug build stopped at the splash ("Could not prepare isolate", its extracted Dart code damaged); reinstalling fixed it, and release builds carry compiled code, not extracted files.
- **Not done, so M7.5 stays open:** the person's passes in the checklist. Android 8–14, a second phone, TalkBack's restore dialog (the rest of TalkBack passes by ear on the phone), Narrator by ear, Windows Hello, Windows 10, a delivered reminder, and Play Billing with a licence tester.

### ADR-067 Release signing: an upload key outside the repo for Android; MSIX through the Microsoft Store for Windows, with a local test certificate until then
**Status:** Accepted (M7.6, in progress). Builds on ADR-063 (finding F2: signing from `android/key.properties`).
- **Android upload key.** The product owner made a keystore for Centsy alone (not shared with another app, so a leak or an app transfer touches one app), kept outside the repo with its password in a password manager. `android/key.properties` (git-ignored) points to it. A release APK built with it was checked with `apksigner`: the signer's SHA-256 equals the keystore's `upload` entry, not the debug key. Google Play Console, and with it Play App Signing, waits for a developer account.
  - A release build signed this way can't update a debug-signed install: Android asks to uninstall first, which deletes the data. Phones under test keep debug-signed builds until a fresh install is the test.
- **Windows: MSIX through the Microsoft Store.** The product owner chose the Store, which signs Store packages, so no code-signing certificate is bought. `msix` (dev dependency) packages the release build; `tool/build_msix.ps1` runs `flutter build windows` with the release flags first (obfuscation, symbols in `build/symbols/windows`), since `msix:create` would build without them.
  - **Identity:** Partner Center's Product identity for the reserved name: `FRNZ.Centsy`, publisher `CN=E04D42EB-CA15-4849-A86B-5F3C17558F05`, shown as FRNZ. Not secret; it is in every package.
  - `-Test` signs with a self-signed certificate made by `tool/msix_test_certificate.ps1`, whose subject is that same publisher (read from pubspec.yaml), so a test install is the app the Store will later update (code signing only, two years) and trusted in Local Machine > Trusted People on this computer only. Its `.pfx` is outside the repo with the person's password. msix's bundled test certificate was not used: its private key and password are public, and trusting it would let anyone sign packages this computer accepts.
  - `-Store` builds the unsigned upload and refuses unless `msix_config: publisher` is a Partner Center publisher (`CN=<GUID>`).
  - **Reminders keep working packaged.** With package identity Windows activates the app through a COM toast activator, so `toast_activator` declares one whose CLSID is the notification guid in `notification_reminder_scheduler.dart` (the two must stay equal). Without package identity, as before, the plugin registers itself.
  - **Logo.** `windows/runner/resources/msix_logo.png` (512 px, rounded like the .ico) is rendered with the other brand assets in `brand_assets_test.dart`; msix makes every tile size from it.
  - Capabilities: `internetClient` (sync, cloud backup and Pro in builds with a backend) and msix's `runFullTrust`. Version: pubspec's major.minor.patch with 0 last, as the Store requires.
- **Tried on this computer:** the signed test package (signature valid, `FRNZ.Centsy` 0.1.0.0, family `FRNZ.Centsy_s5essqw5evpye`) installs with `Add-AppxPackage` and opens on onboarding from `C:\Program Files\WindowsApps`. Double-clicking the .msix did not open App Installer here; `Add-AppxPackage -Path build\msix\centsy.msix` does the same install.
  - **Where the data goes.** Windows lets a packaged app keep writing to an `%APPDATA%` folder that existed before it was installed: here `%APPDATA%\Centsy\Centsy`, left by unpackaged runs, holds the packaged app's database too. On a computer without that folder, Windows puts it in the package's own `%LOCALAPPDATA%\Packages\FRNZ.Centsy_s5essqw5evpye\LocalCache\Roaming\Centsy\Centsy`, which uninstalling deletes, as on Android. A backup file is what survives an uninstall either way.
- **Production entitlement key.** `tool/entitlement_production_key.dart` makes it as the local key is made (Ed25519, ADR-056), with key id `prod-2026-12`, and writes the private JWK to `%USERPROFILE%\keys\centsy-entitlement-production.env` in the form `supabase secrets set --env-file` takes, so it reaches the hosted project without being typed or pasted. It prints only the public key, now in the README's release commands and `tool/build_msix.ps1`. Run again, it keeps the key: released apps trust only the keys they were built with, so a second key would silently break them. Rotation is a new id, apps built to trust both (the define is a list), then the server switches.
- **Hosted project** `centsy-finance-tracking` (ref `johokflcfwtuvttsgrui`, Singapore, free plan; it had paused unused and was restored). Found empty (no Centsy schemas, users or buckets), then:
  - the six migrations pushed (`supabase db push --remote`, dry run first);
  - the pgTAP suite run against it (`supabase test db --remote`): 234 tests pass, and nothing is left behind (no users, no objects, only the private `backups` bucket). The hosted test login is a member of `postgres` that does not inherit its rights, and `reset role` returned to it, so the tests now `set local role postgres` at the start and after each switch; locally that is the session user already, and the suite passes there too. `sync_digest_test` also gained its missing `rollback`;
  - the entitlement key set from its file (`supabase secrets set --env-file`) and `entitlement` deployed; called with no user it answers 401 `signed_out`. `billing-play` and `billing-play-rtdn` wait for Play: they answer 503 `not_configured` without its settings, and F3 changes the second anyway;
  - **sign-in settings not pushed.** `supabase config push` would set 6-digit codes (hosted default 8), the code email templates, no separate confirmation, TOTP off. Test-only values stay local through `remotes.production` in config.jsonc (no 127.0.0.1 redirect, one email a minute, no vector buckets). Supabase refused the push: a free project on its built-in email cannot change templates. It goes through once the project sends mail through custom SMTP, which real users need anyway (the built-in sender allows a few emails an hour).
  - Linking writes the hosted service versions to `supabase/.temp`; `rest-version` `v17.1` names no image, so `supabase start` fails while it is there (set it aside to start locally).
- **Sign-in email through Gmail SMTP.** No domain yet, so Resend (needs one) was out; Brevo's sender check never arrived. Gmail with an app password (about 500 emails a day) sends the codes, from the product owner's own address. The product owner decided (2026-12-12) to keep it for release and not to get a domain; moving to a transactional sender later changes only the SMTP settings. Its limit is about 500 emails a day. The app password went into the dashboard only. A first try failed with Gmail's `535 Username and Password not accepted` (found in `supabase logs --remote --service auth`); a new app password fixed it. The sign-in settings were then pushed and checked up to date.
- **End to end on Windows** (release build, hosted URL, anon key, production public key): the 6-digit code email arrived, the code signed in, and the app's plan check two seconds later got 200 from `entitlement`.
- **Play notifications as Pub/Sub signed push (F3, fixed).** `billing-play-rtdn` no longer takes a secret in the URL, which access logs could keep. A push subscription with authentication sends a Google-signed OIDC token as the bearer, and `_shared/google_push.ts` checks it before anything else:
  - an RS256 signature by a key in Google's published list (fetched from `https://www.googleapis.com/oauth2/v3/certs`, kept an hour, fetched again for an unknown key id at most every 10 seconds, so made-up ids cannot make it fetch more often);
  - issuer `accounts.google.com`, audience `CENTSY_PLAY_PUSH_AUDIENCE` (set on the subscription), email `CENTSY_PLAY_PUSH_ACCOUNT` (the service account the subscription pushes as) and verified, not expired, with a minute's clock leeway;
  - anything else answers 401 before Play is asked; Google's list unreachable answers 503, so Pub/Sub sends again; without the two settings, 503 `not_configured` as before.
  - **Tests.** The fake Google in `test/cloud/fake_google_play.dart` now publishes a throwaway RSA key (made with openssl, a new key id each start, as Google never reuses one) and signs push tokens. `play_billing_live_test.dart` sends every notification signed and adds nine refusals: no token, not a token, a key Google does not publish, an unknown key id, another audience, another account, an unverified email, another issuer, expired; each is refused with nothing read from Play. The cloud suite passes twice in a row (43 tests). A first full run failed the signed notifications: the fake reused one key id across runs, so the function's cached list held the previous run's key; real ids are unique, and the fake's are now. The local edge runtime also kept serving older code after an edit until its container restarted.
  - `tool/entitlement_dev_key.dart` adds the local push account, audience and the fake's key list URL to an existing `supabase/functions/.env` and drops the old secret.
- **Android application ID `com.frnz.centsy` (D-5 decided).** The product owner has a Play developer account but no domain, so the id follows the publisher name, as the Windows identity does (`FRNZ.Centsy`); Play only needs it unique, and it can never change after the first upload. `namespace`, `applicationId`, `MainActivity`'s package and the privacy channel (`com.frnz.centsy/privacy`) moved; `CENTSY_PLAY_PACKAGE` and the fake Google Play use it. An install of the old `app.centsy` is a different app to Android: a new build installs beside it, and its data moves only by backup and restore.
- **Still to do in M7.6:** the Play (once the developer account is verified) billing settings, the push subscription with authentication and deploying the billing functions, with Play Console.
### ADR-068 Financial intelligence: rules in the engine, figures typed, insights recomputed and never stored
**Status:** Accepted (2026-12-12, M8.1a). Plan: docs/FINANCIAL_INTELLIGENCE_GAP_ANALYSIS.md (decisions D-FI-1…8).
- **Where.** A library inside `centsy_engine` (`lib/src/insights/`, exported by `package:centsy_engine/insights.dart`, apart from `centsy_engine.dart` so its names stay out of the core API), not a new package and not app code: CLAUDE.md puts all financial logic in the engine, and it inherits the gate (no `double`, ≥ 95% coverage). It reads the engine's own results (`CashFlow`, `BudgetProgress`) and re-derives no balance or total.
- **Typed figures, the app's words.** Each rule returns a subtype of the sealed `Insight` with `Money`, basis points and ids. Sentences are built in presentation, as Reports' are, so wording can change or be translated without changing what was detected.
- **Recomputed, not stored.** The same inputs and day give the same list, in the same order (severity, rule, key). An insight's `key` names the observation without figures (`kind:subject[:period]`); only the user's response to a key will be stored (M8.1b), so a dismissed insight stays dismissed and nothing repeats on each open. A standing trait (irregular income) has a key without a period.
- **Explainable, conservative rules.** Medians and median absolute deviation on whole minor units (a single odd month or purchase cannot move them much), exact basis points rounded half away from zero. Each rule has a minimum of data (3 earlier months, 7 days of a period, 8 earlier expenses) and an absolute floor (100 units of the currency) below which it says nothing. Month comparisons use complete months only, so an insight about November stays the same all December. "Unusual" never says fraud.
- **Months before the user started** (no income or spending at all) are dropped from the front, so a new user is never compared with empty months; an empty month after the start counts.
- **Named `InsightMonth`**, not `MonthFlow`: the report code already has a `MonthFlow`.
- **Rejected:** a separate `centsy_intelligence` package (a second coverage gate and money scan for no isolation gain); storing insights (redundant figures that go stale after an edit); means and standard deviations (one large purchase skews them, and they need fractions); comparing a month under way with whole months (the M3.7 report already avoids that).
### ADR-069 Cloud backup space: 3 kept backups, 100 MiB an account, and a stop at 800 MiB for the whole free Storage
**Status:** Accepted (2026-12-12, M7.6, D-FI-8); on the hosted project the same day (246 server checks pass there). Fixes FINANCIAL_INTELLIGENCE_GAP_ANALYSIS §6.4 Q-1. Changes ADR-051's retention and limits.
- **Why.** The backend stays on Supabase's free plan, whose 1 GB of Storage is shared by every account's cloud backups. With 7 daily and 4 weekly backups kept (and 30 allowed), about five Pro users with 20 MB databases would fill it. Paid Storage is ruled out by the brief.
- **What the app keeps** (`CloudBackupRetention`): the newest backup of each of the 2 latest days with one, then the newest of the week before those, so 3 at most. Then, oldest first and never the newest, kept backups go while they add up to more than 100 MiB.
- **Before an upload** (`CloudBackupRetention.toMakeRoom`, called by `CloudBackupService.backUp`): old backups are deleted first when the account would have no room for the new one, by count or by bytes with the new file counted. Never the newest, so a refused upload still leaves the last good backup. This also clears an account left full by failed deletes.
- **What the server enforces** (`supabase/migrations/20261212000000_backup_quota.sql`, the insert policy on `storage.objects`): an upload is refused when the account holds 5 backups, when its backups already add up to 100 MiB, or when every account's backups together reach 800 MiB. The sizes are Storage's own (`metadata->>'size'` of finished uploads); the policy cannot see the new file's size, so an account can reach just under 100 MiB plus one 50 MiB file at most. The 200 MiB left under 1 GiB covers uploads in flight.
  - The limits are in `centsy_storage.limits()`; `centsy_storage.space_refusal()` (security definer, the only new function signed-in users can call besides the RPC) names the limit hit.
  - **`public.backup_quota()`** tells the app which limit refused an upload: `not_included` (the plan), `count` or `bytes` (the account) or `server_full`. Storage answers all of them with the same row-level security error. It shows one total for all accounts as a yes or no, never another account's files or sizes. If the question fails, the refusal is taken as a full account; offline and signed out say so.
- **For the user.** A new `CloudBackupProblem.serverFull`: "Cloud backup is out of space for now"; the backups already in the account are safe, and a file backup still works. `full` now names both limits. Listing, restoring and deleting are never limited.
- **Capacity.** A typical ledger (a few MB, attachments aside) uses about 3 × its size; 800 MiB is then roughly 50 accounts at 5 MB, or 8 at the full 100 MiB. Watching Storage use is a release item in IMPLEMENTATION_STATUS (Pending); when it nears the stop, the choices are smaller limits, fewer backups, or the product owner deciding on paid Storage. Receipt images never go to the cloud separately (D-FI-6); inside the database they count against the account's 100 MiB like everything else.
- **Rejected:** a per-file limit below 50 MiB (a large ledger could not back up at all); counting bytes in the app only (any client could ignore it); paid Storage (the brief's free-tier rule).

## Dependency log
| Package | Version | Licence | Added in | Justification |
|---|---|---|---|---|
| `test` (dev, engine) | ^1.31.0 | BSD-3 | M2.0 | Official Dart test runner for the pure-Dart engine package |
| `lints` (dev, engine) | ^6.0.0 | BSD-3 | M2.0 | Official Dart lint set (flutter_lints equivalent for non-Flutter packages) |
| `drift` | 2.34.0 (pinned, ADR-017) | MIT | M2.1 | Typed SQLite access, streams, migrations tooling (ADR in SYSTEM_ARCHITECTURE §4) |
| `drift_dev` (pinned 2.34.0), `build_runner` (dev) | 2.34.0, ^2.15.1 | MIT, BSD-3 | M2.1 | Drift code generation and schema snapshots |
| `sqlite3` | ^3.5.2 | MIT | M2.1 | FFI bindings. Build hook bundles sqlite3mc binaries (downloaded from GitHub releases, sha256-verified, SLSA L3 attested) |
| SQLite3 Multiple Ciphers (native, via hook) | 2.5.0 | MIT | M2.1 | Encryption at rest (ADR-014) |
| `flutter_secure_storage` | ^11.2.0 | BSD-3 | M2.1 | DB key storage (Keystore / Credential Manager + AES-GCM) |
| `path_provider`, `path` | ^2.1.6, ^1.9.1 | BSD-3 | M2.1 | App support directory, path handling |
| `integration_test` (dev, SDK) | SDK | BSD-3 | M2.1 | On-device tests (Android + Windows) |
| `coverage` (dev, engine) | ^1.15.1 | BSD-3 | M2.3 | Line coverage for the engine. The gate enforces >= 95% |
| `flutter_riverpod` | ^3.5.0 | MIT | M1.1 | State management / composition root (ADR-023) |
| `go_router` | ^18.1.4 | BSD-3 | M1.1 | Declarative routing, `StatefulShellRoute` keeps per-section state |
| `material_ui` | ^1.2.0 | BSD-3 | M1.1 | Material library, decoupled from the SDK (ADR-022) |
| ~~Inter font (asset)~~ | 4.1 | SIL OFL 1.1 | M1.2 | **Removed in redesign R1** (replaced by Montserrat) |
| ~~Montserrat font (asset)~~ | 7.222 | SIL OFL 1.1 | R1 | **Removed in redesign v2** (replaced by Manrope). Was the brand typeface (product-owner decision). From the official JulietaUla/Montserrat repository, tag v7.222; Regular/Medium/SemiBold sha256 `6eabd0fb…`, `7ce96811…`, `49fbfce0…` |
| Manrope font (asset) | Google Fonts v23 | SIL OFL 1.1 | v2 D1 | Brand typeface (Direction A, ADR-058). Static instances 400/500/600/700 from the Google Fonts API (fonts.gstatic.com); tabular figures, ₱ and the true minus checked on these files; Regular/Medium/SemiBold/Bold sha256 `ed335894…`, `437dc9f9…`, `68ed4be4…`, `ea1f2640…` |
| `material_symbols_icons` | ^4.2960.0 | Apache 2.0 | R1 | Material Symbols Rounded (ADR-029). Release builds tree-shake the 34 MB of fonts to about 203 KB |
| `intl` | ^0.20.2 | BSD-3 | M1.4 | Date labels now (planned for M1.1, needed from M1.4); ARB localisation later. Was already a transitive dependency |
| `archive` | ^4.7.1 | MIT | M3.8 | Reads and writes the ZIP container of backups (streams large files). Pure Dart (ADR-033) |
| `crypto` | ^3.0.8 | BSD-3 | M3.8 | SHA-256 of the database in a backup. Official Dart package; was already a transitive dependency |
| `file_picker` | ^13.4.1 | MIT | M3.8b | System open/save dialogs for backups and CSV exports (SAF on Android, no storage permission; common dialogs on Windows). Brings its federated platform packages and `cross_file` (ADR-034) |
| `crypto` (engine) | ^3.0.6 | BSD-3 | M3.6a | SHA-1 for UUIDv5 recurring occurrence ids (ADR-008, ADR-030). Official dart-lang package, pure Dart; was already a transitive dependency |
| `flutter_local_notifications` | ^22.3.3 | BSD-3 | M3.6c | Local notifications for recurring reminders on Android and Windows (ADR-031). Pinned below 23, which needs AGP 9.1.1, Gradle 9.3.1, compileSdk 37 |
| `timezone` | ^0.11.2 | BSD-2 | M3.6c | `TZDateTime` required by the plugin's scheduling API; only its built-in UTC is used (no time zone database) |
| `desugar_jdk_libs` (Android, Gradle) | 2.1.4 | GPL-2.0 with Classpath Exception | M3.6c | Core library desugaring required by `flutter_local_notifications` |
| `local_auth` | ^3.0.2 | BSD-3 | M3.9b | App lock: fingerprint or face (BiometricPrompt) and the device's screen lock on Android, Windows Hello on Windows (ADR-036). Official flutter.dev plugin; brings its federated platform packages and `androidx.biometric` |
| `androidx.appcompat` (Android, Gradle) | 1.7.1 | Apache 2.0 | M3.9b | AppCompat launch themes, which `local_auth` needs to avoid a crash on Android 7–8 (ADR-036) |
| `gotrue` | ^2.27.3 | MIT | M5.1a | Supabase's pure-Dart auth client: emailed-code sign-in, token refresh, sign-out (ADR-043). Brings `dart_jsonwebtoken`, `supabase_common` and `logging` |
| `http` | ^1.6.0 | BSD-3 | M5.1a | Direct dependency for `package:http/testing.dart` in tests and the client `gotrue` uses (already transitive) |
| `cryptography` | ^2.9.0 | Apache-2.0 | M6.2 | Pure-Dart Ed25519 to verify entitlement tokens on Android and Windows alike, and to make the local signing key (ADR-056). Uses `DartEd25519` only, no platform code. Brings `ffi` (already transitive) and nothing new else of note |
| `in_app_purchase` | ^3.3.1 | BSD-3 | M6.3 | Official flutter.dev plugin for Google Play Billing (ADR-057). Only called on Android; Windows has no store until M6.4. Brings `in_app_purchase_android` (Play Billing Library 9.1.0, minSdk 23), `in_app_purchase_storekit` (unused) and the platform interface. Play Billing sends Google its own usage logs while connected (Google's `datatransport`); the app connects only when signed in with a backend (ADR-057 N5 note) |
| `msix` (dev) | ^3.18.0 | MIT | M7.6 | Packages the Windows release build as MSIX for the Microsoft Store and test installs, including the toast activator reminders need under package identity (ADR-067). Build-time only; nothing ships in the app. Brings `image`, `console`, `get_it` |
| `in_app_purchase_android` | ^0.5.5 | BSD-3 | M6.5 | Already brought by `in_app_purchase`; now named directly because switching between monthly and yearly needs its Android-only types (`GooglePlayPurchaseParam`, `ChangeSubscriptionParam`, `ReplacementMode`, ADR-061). Same version as before, nothing new downloaded |
