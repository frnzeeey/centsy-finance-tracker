# Centsy — Testing Strategy

## 1. Layers

| Layer | Tooling | Runs |
|---|---|---|
| Engine unit + property tests | `package:test` in `packages/centsy_engine` | Every change (seconds) |
| Repository/DB tests | Drift in-memory `NativeDatabase.memory()` | Every change |
| Migration tests | `drift_dev` schema snapshots + generated verifier, fixture DBs per version | Every schema change |
| Widget + golden tests | `flutter_test`, goldens per theme × width (compact/expanded) | Every change |
| Integration | `integration_test` on Android emulator **and** Windows desktop, separately | Per milestone + before release |
| Sync server tests | Local Supabase (Docker) + Deno tests for edge functions; Dart client against it | Phase 5+ |
| Manual exploratory | Checklists per milestone | Per milestone |

> On Android, `flutter test integration_test` **uninstalls the app after the run by default**, which wipes its data. Persistence tests across launches must pass `--no-uninstall` (found in M2.1).

Gate for every change: `dart format --set-exit-if-changed`, `flutter analyze` (zero warnings), all tests green. **A failing financial or migration test blocks progress** (no skipping).

## 2. Financial tests (engine)

- Table-driven: every scenario in FINANCIAL_ENGINE §3 asserts postings, account balances, income, expense, cash flow, net worth.
- **Property-based** (random op sequences, seeded and reproducible): after any sequence of create/edit/delete/transfer/refund/split, (1) L1 holds, (2) Σ category postings = −Σ account postings for non-equity flows, (3) reports equal recomputation from scratch, (4) transfers never change income/expense.
- Money: parse/format round-trip for exponents 0/2/3, rejection of excess decimals, overflow detection, negative zero, large values.
- Allocation: largest remainder sums exactly. Deterministic remainder distribution.
- FX: conversion rounding, missing rate → per-currency totals. Rates (M4.4a): exact inverse, the rate an exchange implied (6 decimals, half away from zero), the most recent rate on or before a day in either direction (never a later one, never 1:1), a partly converted total lists the rest; every rate the engine accepts satisfies the table CHECK (random); an exchange and its kept rate are written together or not at all. On screen (M4.4b): an exchange from Add keeps its rate only when asked; screens that total accounts or a day's spending never add currencies together (Accounts converts at rates and names the rest; day headers total per currency).
- Reports over any period (M4.5a): the plan's dates (month ends, leap years, ranges under way, invariants over random periods); every figure of a period report, its comparisons and chart pieces equal the engine over raw postings (random data); figures convert at the rate on their last day, live when a rate is saved; a year report at 50k transactions within 500 ms (benchmark). On screen (M4.5b): every comparison sentence, label and category caption is pinned (under way, over, not started, empty, refunds, date styles); Year and Custom on the sample data, last year with data (like for like, then whole years), the chart's spoken bars and tapping a month, typed dates in the picker and cancelling it, the locked card when enforced (Month stays), and the wide layout; goldens of Year and Custom on phone and desktop, light and dark.
- Attachments (M4.6a): the schema refuses paths, control characters, unknown types, wrong sizes and hashes, files on deleted or foreign transactions, changed content and rewritten bytes; types come from the bytes (misnamed, script, archive and AVIF files); names are cleaned and cut keeping the extension and whole emoji; limits at the boundary (10 MiB, 10 per transaction); a SHA-256 mismatch or missing bytes read as damaged; removing deletes the bytes; deleted transactions keep theirs for undo and lose them after 30 days, not before; the data check finds missing and leftover bytes; random files read back byte for byte; a passphrase backup carries them unreadably and restores them intact.
- Attachments on screen (M4.6b, `attachments_screen_test.dart`): attach from details (listed with size, a paperclip on the row), cancel, refusals with their reasons (not a photo or PDF, over 10 MB, unreadable, ten already), rename (cleaned; blank refused), remove (Cancel keeps it), save a copy (exact bytes, extension added, cancel quiet); the viewer for a PDF and a photo, rename and remove from it, damaged bytes; a new expense attaches its picked files only once saved (path dropped from the name); the editor of a saved transaction; the start-up purge (old deleted transactions only). Size labels and copy names are unit-tested.
- Credit card: purchase + repayment = one expense. Refund after repayment. Statement balance/due date across month ends (28/29/30/31).
- Debts: interest split, partial repayments, overpayment flips sign (warning).
- Reconciliation: completes only when the cleared balance (reconciled + cleared on or before the statement) equals the statement balance, or with an approved adjustment for the difference; liability signs as on the statement; undo and unlock put entries back to cleared; edits keep a cleared posting only for the same account and amount. On screen (M4.3b): finishing with a difference always asks first and names the adjustment; changing or deleting a reconciled transaction asks first wherever it is offered (details, editor, debt payments).
- Budgets: parent/child rollup, refunds reduce utilization, month boundaries, leap year.
- Recurring: monthly on 31st (clamps to month end), deterministic IDs, double generation produces no duplicates, DST-independence (date-only).
- SQL-vs-Dart parity: the same dataset computed by SQL aggregates and by pure engine yields identical figures.

## 3. Database tests

Foreign keys enforced. Rollback on mid-write exception leaves no partial transaction. Unique constraints (occurrence key). Soft-delete exclusion. Each migration path vN→latest on fixtures, with integrity check afterwards. Backup→restore round-trip equality (row-by-row). Corrupted/newer-version backup rejected with the current DB intact.

Widget tests that drive file I/O or open a database on a background isolate (backup, restore) must start that work outside the fake clock: tap inside `tester.runAsync` and poll with short real delays between pumps (`your_data_screen_test.dart`). Opening a Drift background connection from inside the fake-async zone spins microtasks forever, so `pump` never returns.

## 4. Guest-mode tests

Integration test with **networking disabled**: onboarding → accounts → transactions → budget → backup → wipe → restore → restart preserves everything. Assert zero network sockets opened (test HTTP override throws on any call).

## 5. Cloud tests (Phase 5)

Full matrix in CLOUD_SYNC_ARCHITECTURE §10, plus migration idempotency (kill at every step, rerun, compare digests).

Tests against a running server are tagged `cloud` (`dart_test.yaml`). The gate leaves them out, and they skip themselves unless `CENTSY_SUPABASE_URL` and `CENTSY_SUPABASE_ANON_KEY` are set. Run them with `npx supabase start`, then `flutter test --tags cloud`. They read emailed codes from the local mail catcher (Mailpit, port 54324). Since M5.1a: `test/cloud/auth_live_test.dart` (sign-in, refresh after restart, sign-out revokes). Since M5.2: `test/cloud/sync_live_test.dart` (push, retry, pull, conflict and isolation through the API with real tokens; closed when signed out; 8 simultaneous pushes get distinct versions in order); since M5.3a it also syncs two local databases on one account through the server (the client end to end), and since M5.5a a device with its own ledger merges into the account and uploads through it; shared set-up in `test/cloud/cloud_support.dart`.

The sync rules themselves are tested inside the database with pgTAP: `supabase/tests/sync_server_test.sql` (74 checks: versions and conflicts, idempotent retries, L1 and every rejection reason, delete and restore, pages, resync, isolation between users, privileges, pruning, account deletion). Run with `npx supabase test db`; each run is one transaction rolled back at the end. Everything else about the auth client is tested against a stand-in server (`MockClient`) in the normal suite.

The sync client (M5.3a) is tested in the normal suite against `test/support/fake_sync_server.dart`, the server's rules in memory (versions, conflicts, duplicates, tombstones, L1, resync, a lost answer, offline): `test/features/sync/sync_test.dart` turns sync on for a full ledger with one record of every synced kind and checks an empty second device ends up with exactly the same rows, then edits, deletes and restores both ways, a conflict held with both sides, a rejected change, a pulled record the local schema refuses (`apply_failed`), and the refusals (another profile on the account, another account, signed out, resync). `sync_api_test.dart` covers the HTTP client with `MockClient`. The capture triggers are also checked by the v9 → v10 migration test. Since M5.3b, `sync_screen_test.dart` runs the app against the same fake: turning on (after the dialog, and refused when the account holds another profile), Sync now offline then online, an edit pushed after the pause and not before, syncing on start, resume and every 5 minutes, nothing while signed out, turning off, data linked to another account, and the wording helpers. `appOverrides` takes a `syncApi`. Since M5.4a, `conflict_test.dart` (15) covers the conflict rules (ADR-047) between two devices: a category and an account settled by the later edit (either way, logged), profile settings merged per setting, an account deleted on one device while used on the other ending archived on both, a record that could not be written written once what it points at arrives, and the user's choices on a transaction (keep mine, keep theirs, keep both, edit against delete both ways, a lost answer whose server copy is pulled again), a rejected change retried, dismissed and fixed, and refused choices. The live test (`test/cloud/sync_live_test.dart`) adds a later-edit category and keep both through the real server. Since M5.4b, `sync_item_text_test.dart` checks held records in words (names, money in its currency, hidden ids, deleted and missing references, differing lines, refusal reasons) and `sync_review_test.dart` runs the review page in the app with a second device on the fake server: keep both, keep mine after a cancelled dialog, keep theirs, the log reached from the Sync card, a refused change dismissed, the side-by-side layout and the accessibility guidelines. Since M5.4c, `field_merge_test.dart` (11) checks the three-way merge on plain records (one side, both sides, null as a change, `updated_at`, a newer app's column, budget lines by id, comparison ignoring key order), `conflict_test.dart` adds six tests: different fields of a category combined on both devices and logged, a field changed on both, no agreed version falling back to the whole record, agreed versions saved, moved and forgotten, budget lines combined, and a merge refused by a local rule falling back. `sync_review_test.dart` checks the log wording, and the live test combines a category through the real server's JSON. Since M5.5a, `guest_migration_test.dart` (12) joins a device with its own full sample ledger to an account holding another: what is matched (starter and equity categories by themselves, same-name accounts and custom categories offered, a subcategory only under a matched parent, accounts with a debt record left out), merge both (a combined account adds up both balances, every other balance kept, one profile, uploaded with nothing refused, the account's device ends with the same rows), settings (the account's win, this device's fill the gaps, device settings kept), an exchange rate for the same day not copied, use cloud data, and on real encrypted files: built beside the database, swapped in on the next open with the replaced copy under `backups/`, a failed data check blocking the merge, discarding, and refusals (signed out, another account). One mutation was checked: with one posting left out of the copy, the balance check refuses the new database.

## 6. Monetization tests (Phase 6)

Fake billing adapter + fake verifier: free limits at boundary (5th vs 6th account), downgrade keeps data editable, expiry + grace, offline token validity, tampered token rejected, restore purchases, lifetime vs cloud scope, refund revocation.

## 7. Platform

Android and Windows each run the integration suite. Windows-specific: window resize across breakpoints, keyboard shortcuts, file dialogs, high-DPI (150%/200%), secure storage. Android-specific: back gesture, notification permission (13+), process death restoration, small screen (360 dp) at 200% font.

## 8. Coverage targets

Engine ≥ 95% lines (100% of posting builders), **enforced by `tool/check.ps1`** since M2.3 (currently 99.3%; `journal_builder.dart` 100%). Data layer ≥ 85%, **enforced by the gate** since M2.5 (lib/ excluding generated code, the Drift table DSL and main.dart; currently 95.6%). UI: goldens for every core component + key screens.

**Timed tests** (wall-clock limits such as PRD §7's dashboard in < 150 ms at 50,000 transactions) are tagged `benchmark` (`dart_test.yaml`). The gate leaves them out of the parallel run and runs them alone afterwards (`flutter test --tags benchmark --concurrency=1`), with the same limits: inside the parallel run they measured CPU contention, not the code (M4.2b: 159–164 ms in the suite, 91–95 ms alone).
