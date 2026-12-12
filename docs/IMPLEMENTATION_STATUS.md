# Centsy — Implementation Status

**Last updated:** 2026-12-12
**Current phase:** Phase 7 in progress; Phase 8 (financial intelligence) planned and approved, its first engine-only step M8.1a built (docs/FINANCIAL_INTELLIGENCE_GAP_ANALYSIS.md, ADR-068). Phase 7 detail: (M7.1 financial audit done: every figure on screen equals an independent recomputation on 60 seeded people; M7.2 security review done: every requirement checked, no open High finding; M7.3 performance audit done: every screen timed at 50,000–200,000 transactions, PRD budgets met on the host; M7.4 backup and recovery drills done: every recovery brings back the same figures or refuses with its reason; M7.5 platform test passes: checklists ready and every integration test run on Windows, Android 7, 15 and 17 emulators and a mid-range phone, the deck's drag fixed, the person's device passes remain). Phase 6 is built (M6.1 entitlements and Free limits and M6.2 server-signed plan tokens and M6.3 Play Billing and M6.4 Windows Pro through the account and M6.5 upgrade sheet, cloud-paused banner and monthly ↔ yearly switch done; limits and the cloud gate switch on at release; Phase 6 milestones are all built, release steps remain). Phase 5 is complete (M5.1 sign-in with emailed codes, M5.2 sync server and M5.3 sync client with its screen and automatic syncing, M5.4 conflict rules with their review screen and field-by-field merge, M5.5 joining an account with another device's data (data layer and screens), M5.6 cloud backup (data layer, screens and the daily backup) and M5.7 account deletion and M5.8 the sync test matrix, full resync and integrity digests done). Phase 4 is complete. **Phase 3 is complete**: the Free product works fully offline (M3.1–M3.9: accounts, transactions, dashboard, budgets, savings goals, recurring with reminders, analytics, backup and restore, settings, app lock; Android device passes outstanding). **M4.1 complete:** debts, as data (M4.1a: schema v5, engine, services) and on screen inside Accounts (M4.1b). **M4.2 complete:** credit card statements, payment reminders and available credit, as data (M4.2a: schema v6) and on the card page and form (M4.2b). **M4.3 (reconciliation), M4.4 (multi-currency) and M4.5 (reports) complete.** **M4.6 (local attachments) complete:** as data (M4.6a, schema v9) and on screen (M4.6b).

## Completed

### M7.7 — Store listings, privacy policy, Data safety, release docs 🟡 (drafts ready; the product owner's decisions remain)
- **Drafts in `docs/release/`**, from the code as of 2026-12-12:
  - `PRIVACY_POLICY.md`: what stays on the device, what an account keeps, sync (readable on the server), cloud backup (end-to-end with the passphrase), purchases, processors (Supabase in Singapore, Gmail, Google Play), retention, deletion and RA 10173 rights.
  - `PLAY_DATA_SAFETY.md`: the form's answers (email, purchase history and synced financial info, all optional and not shared; encrypted in transit; deletion), permissions, category, financial-features and content-rating answers.
  - `ACCOUNT_DELETION_PAGE.md`: the web page Play requires for deletion outside the app.
  - `STORE_LISTINGS.md`: Play and Microsoft Store text (only 1.0 features), graphics list.
  - `RELEASE_CHECKLIST.md`: what is left before submitting, the facts each privacy statement rests on, and what to watch after release.
- **Fixed in the app:** the sign-in privacy notice said codes are sent through Supabase; since M7.6 they go through Gmail. It now says so, and mentions Google Play's own usage data when buying Pro on Android (N5).
- **Found while checking:** deleting an account also deletes its purchase records (`on delete cascade`), so nothing is kept after deletion; the texts say so.
- **Waiting for the product owner:** public contact email, publisher name, where the pages are published, minimum age, final prices (D-3), and the three open points in `PLAY_DATA_SAFETY.md` §3.

### M7.6 (part) — Cloud backup space (D-FI-8) ✅ (local and hosted)
- **Why:** the free plan's 1 GB of Storage is shared by every account's backups; with 11 kept backups an account, about five Pro users could fill it (FINANCIAL_INTELLIGENCE_GAP_ANALYSIS §6.4 Q-1). ADR-069.
- **App:** `CloudBackupRetention` keeps 3 (2 daily, 1 weekly) and drops the oldest kept ones while they add up to more than 100 MiB; `toMakeRoom` deletes old backups before an upload when the account would have no room, never the newest. `CloudBackupApi.maxCount` 30 → 5, new `maxAccountBytes` (100 MiB). A refused upload asks `backup_quota` why: the plan, a full account, or the new `CloudBackupProblem.serverFull`, with its message.
- **Server:** migration `20261212000000_backup_quota.sql`: the insert policy refuses at 5 backups, 100 MiB in the account, or 800 MiB across all accounts; `public.backup_quota()` for the app.
- **Tests:** pgTAP `cloud_backup_test.sql` (34 checks; count, bytes and server limits, what `backup_quota` says) and `privileges_test.sql` (the new callable functions): the local suite passes, 246 checks. `cloud_backup_test.dart` (29): retention, byte trimming, making room, the quota answers mapped, the service against the fake's new limits and a full server. `cloud_backup_live_test.dart` adds the account limits through the real Storage API (5 backups, then two 50 MiB files); the whole cloud suite passes on the local stack (44).
- **Hosted (2026-12-12, with the product owner's go-ahead):** `supabase db push --remote` after a dry run listing only this migration; `supabase test db --remote` passes all 246 checks there.

### M8.1a — Insight rules in the engine ✅ (Phase 8 starts; no schema, screen or dependency)
- **Phase 8 approved (2026-12-12).** The audit and plan are `docs/FINANCIAL_INTELLIGENCE_GAP_ANALYSIS.md`; the product owner approved its recommendations D-FI-1…8 (Decisions below). Phase 8 proper waits for 1.0; M8.1a went ahead because it touches only the engine.
- **`package:centsy_engine/insights.dart`** (ADR-068), a library inside the engine under the same gate (no `double`, ≥ 95% coverage):
  - `Insight`, a sealed type with one subtype per rule. Each carries typed figures (`Money`, basis points, ids), a severity (info, notice, attention), its basis (months and samples used), the day it was computed for, and a `key` naming the observation without figures (`category_rising:groceries:2026-11`), against which M8.1b will keep the user's dismissals.
  - `InsightCalculator` with its rules: category clearly up or down against the median of up to 6 earlier months; budget line on pace to pass its limit (from day 7); over budget in 2 of the last 3 periods; irregular income (median absolute deviation ≥ 25% of the median), or else an income drop; a drop in what was kept; a recurring item's latest amount above the one before; a recent expense far above its category (median + 6 × MAD, at least twice the median, 8+ earlier expenses); two recent expenses that look alike. Every rule stays silent below its minimum data, and changes under 100 units of the currency (₱100) are not mentioned.
  - `IntegerStats` (median, MAD, change and ratio in basis points, scale; BigInt, half away from zero) and `payeeKey` (conservative payee grouping).
- **Tests:** 44 in `packages/centsy_engine/test/insights/`: each rule's positive case with its figures, its thresholds and its insufficient-data cases; months that are not consecutive, complete or whole are refused; empty months before the user started don't count as history; the same inputs in any order give the same insights; the eggs example (₱180 → ₱205 = +13.89%).
- **Not built (next, M8.1b, after 1.0 per D-FI-1):** `InsightService` reading the app's services, `insight_states` (schema v13), the Insights page and dashboard card, and moving Reports' sentences onto the model.

### M7.6 — Signing and production keys 🟡 (Android key and Windows packaging done; keys and accounts remain)
- **Android upload key** (ADR-067): a keystore for Centsy alone, outside the repo; `android/key.properties` points to it. A release APK verified with `apksigner`: signed by the upload key (SHA-256 `CB:B2:E2:6A…3E:00:44`), not the debug key. Play Console waits for a developer account.
- **Windows MSIX** (Microsoft Store chosen; the Store signs): `msix` config in pubspec.yaml, `tool/build_msix.ps1` (`-Test` / `-Store`), `tool/msix_test_certificate.ps1`, the logo rendered with the brand assets. A trial package was built and its manifest checked: version 0.1.0.0, the toast activator on the notification guid, tiles from the logo. Partner Center's identity is in place (`FRNZ.Centsy`, publisher `CN=E04D42EB-…`, FRNZ); the test certificate takes the same publisher.
- **Test package installed on this computer** (the person's certificate, `Add-AppxPackage`): opens on onboarding from WindowsApps. Data: an `%APPDATA%\Centsy\Centsy` that existed before install keeps being used; otherwise the package's own LocalCache folder, deleted on uninstall (ADR-067).
- **Production entitlement key** (`prod-2026-12`): made by `tool/entitlement_production_key.dart`, private half outside the repo for `supabase secrets set --env-file`, public half in the README release commands.
- **Hosted Supabase** (`centsy-finance-tracking`, Singapore): migrations pushed; 234 server tests pass against it (tests now take the postgres role explicitly, ADR-067); entitlement key set and `entitlement` deployed (401 `signed_out` with no user). Sign-in email through Gmail SMTP (kept for release by the product owner, no domain); the 6-digit code settings pushed; signed in from Windows with a real code, and the plan check got 200 from `entitlement`.
- **Android application ID `com.frnz.centsy`** (D-5 decided): build, `MainActivity`, privacy channel, Play package setting and fake Play moved. An `app.centsy` install is a separate app; data moves by backup and restore.
- **Not done:** a reminder toast clicked under package identity; Play billing settings (once the Play developer account is verified), the authenticated push subscription and the billing functions deployed, with Play Console.
- **Signed push (F3, fixed):** `billing-play-rtdn` checks Pub/Sub's Google-signed token (`_shared/google_push.ts`) instead of a URL secret; the fake Google signs and publishes test keys; nine refusal cases added; the cloud suite passes twice in a row (43). ADR-067.

### M7.5 — Platform test passes 🟡 (checklists ready; the person's passes remain)
**On a physical mid-range phone** (TECNO Camon 40 Pro 5G, Android 16, Dimensity 7300, 8 GB, 120 Hz): every behaviour test passes, the PRD budgets hold, and the account deck was found rebuilding every card on every drag frame, now fixed. **A hands-on pass on the same phone** (release build) found and fixed buttons TalkBack could not press, the typed-in field hidden behind the floating Save bar, a restore from Settings that never reopened, and screen-reader wording (below).
The device checks left open since M3 are gathered in one checklist for the person, `docs/PLATFORM_TEST_CHECKLISTS.md` (ADR-066). Everything that runs without a person was run on Windows, Android 7, 15 and 17 emulators and a physical phone. **One app change: the account deck no longer rebuilds its cards while dragging (below).**
- **Run here, all passing** (the checklist's §8 has the numbers):
  - Windows 11: shell, first transaction (3.8 s), encrypted database across a restart, backup and restore with a lost key, reminders through the real plugin, the account deck.
  - Android 17 emulator (Pixel 10 Pro, API 37): the same six. Backup and restore, reminders and the encrypted database ran on Android for the first time.
  - Android 15 tablet emulator (Medium Tablet, API 35, 1280 × 800): shell (sidebar), first transaction, backup and restore, reminders.
  - Android 7.0 emulator (API 24, the lowest supported, 411 × 683; image downloaded for this): shell, first transaction, encrypted database across a restart, backup and restore, reminders, the account deck.
  - Profile on the Pixel emulator: start-up at 50,000 transactions (dashboard 406 ms after the database starts to open, register 225 ms, reconciliation 638 ms), scrolling 50,000 (build 1.6 ms a frame; slow frames are raster, the emulator's GPU) and the process cold start (first frame built at 0.31 s, drawn at 2.6 s).
- **Test fixed:** on Android 7's short screen with the keyboard up, `first_transaction_test` tapped "Food" through the floating Save bar. The form is right (it scrolls and clears the bar); the test now scrolls the tile into view first. Passes on Android 7 and Windows again.
- **On the phone** (checklist §8): cold start 1.22 s to the first frame after install, 0.35–0.40 s after; at 50,000 transactions the dashboard 327 ms after the database starts to open, register 309 ms, reconciliation 802 ms; at 200,000 the dashboard 1.56 s; scrolling 50,000 with 47 of 2,055 frames over 16 ms; glass and opaque the same.
- **Fixed: the account deck rebuilt every card on every frame of a drag** (`CardStack`): 19 % of drag frames over 16 ms on the phone, build 4.4 ms (p90 9.4 ms). The cards are now built once per build and the animation only moves and fades the same instances, with wrappers that keep their shape. After: 9–10 %, build 3.0 ms (p90 5.5 ms); the rest is raster.
- **Hands-on on the phone** (release build over adb; checklist §8): fingerprint unlock, Hide in recent apps (`FLAG_SECURE`), backup through the system's save screen, restore through its open screen, no lock-out after those screens, a camera photo attached and opened, the notification permission on the first reminder and the reminder scheduled with the system all pass. TalkBack's gestures cannot be made over adb, so the phone's accessibility tree was checked. Fixed (ADR-066):
  - **Buttons TalkBack could not press:** `CategoryTile`, the PIN keys, the dashboard's quick actions and a split line's category button had `Semantics(button, excludeSemantics)` with no `onTap`, so double-tap did nothing (onboarding, the first expense and unlocking were impossible). Each passes its tap now; the accessibility sweep gains `activatableButtonsGuideline` (any enabled button without a tap action fails), and onboarding and the lock screen are walked with semantics actions only.
  - **The field being typed in behind the floating Save bar** (393 × 886 dp, keyboard up). The four forms' copied layout is now `SaveBarScaffold`: the form scrolls under the glass, but stops at the bar while the keyboard is up.
  - **Restore from Settings stayed on "Opening Centsy"** (data restored; seen after a restart). Drift's close waited for query-stream listeners Riverpod had paused. `CentsyDatabase.close()` closes the connection without that wait. `backup_restore_test` now restores from Settings too (0.8 s on the phone); `database_close_test` closes with a paused listener.
  - **Wording:** a sheet's backdrop "Scrim" is now "Close"; a list group's lone row no longer merges with its header; the recurring form's "Change starts" / "Set an end ends" are "Change start date" / "Set an end date".
  - **Reminders on this phone:** after a restart the boot receiver ran (29 minutes after boot; the system delivers that broadcast to each app in turn), but the phone's power manager (Transsion "Usf_Hiber") freezes Centsy in the background and holds its alarms aside ("proxy alarm"): counted as pending, missing from the system's list, back while Centsy is open. Whether the 9:00 reminder still arrives with Centsy in the background is the open test (checklist §8). **2026-12-12:** the Wi-Fi bill's reminder arrived at 9:00 on this phone (product owner); tapping it and a restart before 9:00 remain. If it does not, the choice is the product owner's: tell people on such phones to let Centsy run in the background, or ask Android to exempt it from battery optimisation (which Play restricts).
- **Explained, not a bug:** a debug-only Drift warning about two database instances during a restore (the structure check's in-memory reference copy).
- **Remaining for M7.5, needs the person and devices:** the checklist's passes (§1 everyday use, §2 the dock and §3 the deck passed on the phone, apart from airplane mode on a fresh install and the timed first expense; Reduce transparency, Remove animations, wrong PIN, Lock when away, a file picker against the lock, Hide in recent apps, Export CSV (to open in a spreadsheet app) and refusing a file that is not a backup passed on the phone; §5 at 200 % text and the largest display size found words split across lines, fixed; on a 360 dp emulator at 200 % category names, Activity's rows and Settings rows still broke or were cut, fixed, and Reports' month bars could not be chosen with TalkBack, fixed; on Android 7.0 (emulator) no permission prompt and a reminder delivered and opened, its grey-square icon fixed, while the fingerprint switch did not show (local_auth found no biometrics there; needs a real Android 7–8 phone); on a tablet emulator the sidebar, rail and short-window scrolling pass, the scrolled rail sliding under the status bar fixed; to look at again on the phone and on A3): Android 8–14, TalkBack's restore dialog (the rest of TalkBack was heard on the phone and passes: onboarding and a first expense by TalkBack alone, names, the dock, the deck, dropdowns, amounts, charts, toasts, the PIN pad; two findings fixed, the amount field's lone "₱" stop and toasts whose Undo went before it was reached; the sign-in code dialog waits for M7.6), Narrator by ear, Windows Hello, a reminder delivered (also after a restart), HEIC on a phone that saves it, Windows 10. The backend and Play items wait for M7.6. Findings come back in the checklist's table to be fixed.
- **Tests:** `integration_test/first_transaction_test.dart` scrolls the category into view before tapping; `card_stack_test` counts the card builds of one drag (280 before the fix, at most 5 now); `activatable_buttons_guideline.dart` in the accessibility sweep, onboarding and app-lock tests driven by semantics actions; `save_bar_scaffold_test`; `database_close_test`; `backup_restore_test` restores from Settings; `sheet_barrier_test`; `list_group_semantics_test`; the recurring form's date button names.
- **Docs:** ADR-066; PLATFORM_TEST_CHECKLISTS (new; dock order corrected to Reports, a dropdown item added); MASTER_ROADMAP (M7.5 🟡); TESTING_STRATEGY §7; DESIGN_SYSTEM; CHANGELOG.

### M7.4 — Backup and recovery drills ✅
Each drill takes an M7.1 person's two years, loses the data, recovers it through the app's own services and runs the whole M7.1 audit on what came back (ADR-065). Every drill recovers every figure, or refuses with its reason and leaves the device as it was. **No app code changed.**
- **Local backup:**
  - Plain and with a passphrase, for all three people.
  - Restored on a new install, over a device holding other data (the replaced file kept), and on a device whose key was lost (the restore saves a new key).
- **Every earlier schema version (v1–v11):**
  - The person's data is written into the real vN schema, as far as vN could hold it, and restored with the migrations on the way. Every row comes back column for column.
  - Only figures of data the version could not hold differ: budgets before v2, goals before v3, automatic bills before v4, debt details before v5. From v5 on, nothing differs.
  - The person abroad starts at v8, where exchange rates arrive.
- **Refused, device untouched:**
  - The passphrase: none, or a wrong one.
  - Broken files: empty, cut at three points, a flipped byte.
  - Changed contents: encrypted pages changed under a matching manifest (reported as damaged, not as a wrong passphrase), another backup's database or row counts, a newer Centsy.
  - After each refusal the device still shows every figure, and the right file still restores.
- **The device's own database damaged:** the damage is noticed and the backup replaces it.
- **Cloud backup:** restored on another device; a wrong passphrase is refused.
- **Sync after restore:**
  - A synced device is restored from a backup older than its last changes. Before syncing, the audit finds those changes missing; one sync brings them back and every figure is equal, with nothing queued or held.
  - A device joining afterwards shows the same figures.
- **Tests:** `test/audit/recovery_drill_test.dart` (11 drills, about 45 s in the gate).
  - The audit's comparison moved to `test/audit/audit_check.dart` (`AuditCheck`).
  - `AuditRun` runs on a given database and can point its book at a copy (`on`).
  - The audit reads automatic bills' dates from the database.
  - The M7.1 audit is unchanged: 3 people, 0 differences.
- **Not covered:** a restored device joining an account that holds other data (M5.5 tests); the live Storage bucket (cloud live tests); file pickers and restore screens on devices (M7.5).
- **Docs:** ADR-065; MASTER_ROADMAP (M7.4 ✅); TESTING_STRATEGY §3; RISK_ASSESSMENT R-07; CHANGELOG.

### M7.3 — Performance audit ✅
Start-up and every screen's data timed at 50,000, 100,000 and 200,000 transactions on an encrypted file database through the app's providers, and on screen on Windows (ADR-064; figures in TESTING_STRATEGY §3).
- **Account register never opened at 50,000** (critical): a correlated `EXISTS` read every posting of the account once per transaction. A register page now starts from the account's postings (date cut-off from its covering index): about 20 ms at any size. Debt history and the debt interest sum had the same shape; fixed.
- **Every start rewrote the currency table:** the upsert set a parent key, so SQLite searched every referencing table (1 s at 50,000, growing). Only missing or changed currencies are written now; an unchanged registry writes nothing (open 48 ms).
- **Search that finds nothing:** 2.4 s → 56 ms at 50,000 (names matched first, matches read once). At 200,000: 168 ms in date order, 1.7 s in random order (recorded limit).
- **Category use (Add screen):** 364 → 14 ms, from the covering index (`INDEXED BY`).
- **Start-up ledger check:** its three whole-ledger passes run in fixed rowid steps (exact: the balance check adds up partial sums), so a screen opened meanwhile waits about 0.1 s instead of 1.3 s at 200,000; same total time.
- **Long lists:** the register shows the newest 150 transactions (whole days) with **Show earlier transactions**; reconciliation builds 150 items at a time with **Show more transactions** ("Tick all" and the figures still cover all). Rows tied on date and times are ordered newest-entered first everywhere.
- **Tests:** `test/performance/performance_audit_test.dart` (limits at 50,000 in the gate, larger sizes on request); `integration_test/startup_perf_test.dart` (on screen, profile mode); the financial audit checks a register page equals the start of the whole register; tests for the account filter, name search, category use, register pages, chunked checks at every chunk size, the currency sync writing nothing, and both "Show" buttons. `seedLargeLedger` can write in date order.
- **Not measured:** process cold start and any phone (PRD: under 2 s on a mid-range Android phone) — for the person, with the integration test (M7.5).

### M7.2 — Security review ✅
Every threat-model row and checklist item in SECURITY_REQUIREMENTS checked in the code, build files, migrations and Edge Functions (ADR-063; findings and evidence in SECURITY_REQUIREMENTS §6).
- **F1 Logs (Medium, fixed):** 25 `debugPrint` calls logged raw errors, and `debugPrint` writes in release builds (logcat). `lib/core/logging/problem_log.dart`: `logProblem(what, error, stack)` is the only log call now; release lines carry `what` and the error's type, never its text. Debug output is unchanged.
- **F2 Release signing (High for release, fixed in the build):** `android/app/build.gradle.kts` signs release builds from the git-ignored `android/key.properties`, falling back to the debug key with a Gradle warning; R8 (`isMinifyEnabled`, `isShrinkResources`) stated. README "Releasing (Android)" gives the store build command with `--obfuscate --split-debug-info`, an `https` backend and the production entitlement key. A release APK was built (26.2 MB, R8 mapping produced). The keystore itself is M7.6.
- **F3 (Low):** the Play notification secret is in the query string; Pub/Sub signed push (OIDC) in M7.6. *Fixed in M7.6 (ADR-067).*
- **F4 (Info, open):** `delete_account()` reviewed here, not yet by a third party.
- **Database sweep:** `supabase/tests/privileges_test.sql` checks the whole database: function privileges for anon and signed-in users, `search_path` on definer functions, RLS and no client privileges on every Centsy table, no tables in `public`, private backups bucket. Planting a careless function and table made four of its checks fail.
- **Confirmed, no change:** no TLS overrides (Dart's minimum is TLS 1.2); no secrets tracked or ever committed; validation in the engine, CHECK constraints and `sync_push`; generic error messages on screen; permissions `INTERNET`, `POST_NOTIFICATIONS`, `USE_BIOMETRIC`, `RECEIVE_BOOT_COMPLETED`; OS backup off; tokens and keys in secure storage only; PIN hashing; CSV guard; Edge Function auth.
- **Tests:** `test/core/logging/problem_log_test.dart` (4); pgTAP `privileges_test.sql` (10). All 7 database test files pass (234 checks).
- **Docs:** ADR-063; SECURITY_REQUIREMENTS §2, §3 (all items ticked with evidence) and new §6; TESTING_STRATEGY §3; MASTER_ROADMAP (M7.2 ✅); README; CHANGELOG.

### M7.1 — Financial audit ✅
Phase 7 now has seven milestones (MASTER_ROADMAP, ADR-062). M7.1 checks every figure the screens show against an independent recomputation from what the person did, on seeded datasets.
- **Audit book** (`test/audit/audit_book.dart`): written from FINANCIAL_ENGINE.md, importing nothing from the engine or the app. It uses its own dates, its own minor units and exponents, and exact `BigInt` rates with its own rounding. It records each action in the person's terms (money held, amount owed, spending, earnings, debt progress) and recomputes balances, net worth, available, other currencies, cash flow, where it went, budgets, goals, debts, card statements, monthly and yearly reports, and the rate an exchange implies.
- **Run** (`audit_run.dart`): every action goes through the services the screens call, and into the book side by side. The book never reads the database.
- **Datasets** (`audit_personas.dart`), January 2025 to 10 December 2026 with "today" 21 November 2026:
  - a student (about 650 transactions);
  - a household with two cards, a car loan, a friend's debt and an investment outside net worth (about 900);
  - someone abroad in PHP, USD, JPY and KWD, with typed, inverted and exchange-implied rates and months without a rate (about 640).
  - All three edit, delete, undo, refund, set balances, run automatic bills and record dated ahead.
- **Compared** (`financial_audit_test.dart`), all through the screens' providers on the audit day: the dashboard; every account's balance and register; cards (owed, available credit, statement, credited, left to pay, due date); every budget month; goals; debts; every Analytics month with categories and last month; the 2025 and 2026 year reports (year, so far, months, categories); the CSV export; recurring dates; the integrity check.
- **Result:** seed 7 in the gate (3 people, 2,200 transactions, about 4,700 figures, under 5 s). Seeds 1–20 run once on 2026-11-29 (60 people, about 44,000 transactions and 94,000 figures): **no differences. No app code changed.**
- **The audit is tested:** a transfer reversed and spending moved to another category (both still balance and pass the integrity check) are each caught, with the right differences.
- **Not covered:** basis-point shares, the savings rate and daily averages (rounding the spec leaves open; display only, with engine tests); reconciliation (status only) and attachments (no money); backup, restore and sync (M7.4).
- **Docs:** ADR-062; MASTER_ROADMAP (Phase 7 milestones, M7.1 ✅); TESTING_STRATEGY §2; FINANCIAL_ENGINE §9; CHANGELOG.

### M6.5 — Upgrade UX and downgrade behaviour ✅
Where the free plan stops something, the person sees what Pro adds; when a plan with the cloud ends, Home says sync and cloud backup are paused; Pro subscribers switch between monthly and yearly in the app (ADR-061). Product-owner decision of 2026-11-29: the switch is built in the app, not "cancel and buy again".
- **App** (`lib/features/entitlements/`):
  - `presentation/upgrade_sheet.dart`: `showUpgradeSheet(context, reason:)`. It shows the reason, what Pro adds and "Everything you have keeps working on any plan." On Android, signed in, it sells right there (`PlanOffers`, shared with the Plan card). Elsewhere it offers See plans or Sign in to get Pro (Settings → Account).
  - Opened by a refused create or un-archive of an account (the form stays as typed), a refused create or reactivation of a goal, a refused create or resume of a recurring item, the locked reports card (**See Centsy Pro**), and the locked note on the Sync and Cloud backup cards (`PlanNote`). A failed undo still says why in its toast.
  - `presentation/cloud_paused_banner.dart`: `CloudPausedBanner` on Home. It shows while the plan lacks sync or cloud backup and that one is on, and offers Back up to a file and See Centsy Pro. It can be closed for the run, and reads nothing more when the plan includes both.
  - Switching: `BillingStore.switchPlan` (`GooglePlayPurchaseParam` with `ChangeSubscriptionParam`: `chargeFullPrice` to yearly, `deferred` to monthly). `StorePurchase.accountRef` comes from Play's obfuscated account id. `PurchaseController` keeps the account's own subscription (`subscription`, `subscribed`), `switchTo`, the notices `switchedNow` and `switchScheduled`, and `scheduled`. The Plan card says "You pay monthly/yearly.", the switch button, and its cost before the tap.
  - `in_app_purchase_android` ^0.5.5 is now a direct dependency (same version as before; dependency log).
- **Server:** `_shared/play.ts` reads Play's `linkedPurchaseToken`. `billing-play-rtdn` records a subscription no account has recorded when it replaces one that is, for the same account (refused for another account's reference), and acknowledges it, so a deferred switch that starts with the app closed isn't refunded.
- **Docs:** ADR-061 (and notes on ADR-055 and ADR-057); FREEMIUM_STRATEGY §3 and §6; TESTING_STRATEGY; MASTER_ROADMAP; CHANGELOG; the M6.3 device checklist now includes switching.
- **Tests:**
  - `upgrade_test.dart` (9, new): bought from the locked reports in the sheet and the reports open; Windows See plans leads to the Plan card; signed out asks to sign in; the Sync card leads to the sheet; the banner for sync and cloud backup with Back up to a file; sync only with See Centsy Pro and Close; no banner with nothing on, with Pro, or unenforced.
  - `purchase_test.dart`: 8 new switch tests (own subscription found, another account's or lifetime not; Restore finds it; to yearly; to monthly scheduled; canceled; store refuses or throws; nothing to switch from, the same plan or lifetime).
  - `plan_screen_test.dart`: 3 new tests (monthly to yearly with its cost, yearly to monthly scheduled, no switch for another account's purchase).
  - The account, goal and recurring screen tests check the sheet at each refusal (1 new recurring test: resuming with 3 of 3 used).
  - Live `play_billing_live_test.dart`: 2 new tests (a replacement recorded and acknowledged from its notification alone, then followed like any purchase; one made for another account left alone). The "nobody" test now allows the one Play read. Entitlement and Play Billing live tests: 21 of 21.
- Gate: engine 363 + app 1,632 tests (2 skipped, as before); engine coverage 99.5 %, app coverage 95.2 %; benchmarks alone: dashboard 58 ms (budget 150), year report 88 ms (budget 500). All checks passed (Supabase stopped).
- **Not done / found:**
  - **Not verified on a device**: the Play switch flow, which token Play returns for a deferred switch, and the linked token in a real notification. They are covered with a fake store and a fake Google Play only, and are on the M6.3 licence-tester checklist.
  - After a switch to monthly, "Pro monthly starts when your paid year ends." is remembered only for the run. After a restart the card may offer the switch again; what Play does with a second request is not verified.
  - The sheet shows the last purchase notice, even one from earlier in the run.
  - The free limits are still off until release, so the sheet and the banner don't appear in today's builds.

### M6.4 — Windows entitlement through the account ✅
Windows has no store in Centsy for now. Pro and lifetime are bought in Centsy for Android with a Centsy account and reach Windows through the account's signed plan token. Microsoft Store purchases come later (ADR-060; R-08 settled with FREEMIUM §7 option 3). Product-owner decision of 2026-11-29: the plan is re-checked when the Account screen opens, not at app start or on a timer.
- **App** (`lib/features/entitlements/`):
  - `PlanController.checkIfStale()` (in `application/plan_providers.dart`): asks the server when the last check, answered or not, is at least an hour old (`staleAfter`) and the device has no Pro yet, or when a paid plan's token is due. It waits for the kept token to be read first, doesn't repeat the first check after signing in, and does nothing when signed out or without a backend. A failed check counts as asked.
  - `PlanSection` (Account → Plan) calls it when it opens. On a device with no store it says how to get Pro ("Buy Centsy Pro in Centsy for Android with this account. This device picks it up from your account, or tap Check again."), and with Pro, where to manage or cancel it (Google Play on the Android device it was bought on).
- **Server:** no change. The plan token was already platform-neutral (ADR-056).
- **Docs:** ADR-060; FREEMIUM_STRATEGY §7; RISK_ASSESSMENT R-08; ACCOUNT_AND_AUTHENTICATION; MASTER_ROADMAP; CHANGELOG.
- **Tests:**
  - `plan_test.dart`: 7 new tests (opening Account: an hour-old Free plan is asked and Pro arrives, under an hour is not asked, lifetime is asked, Pro not yet due is not asked, the first check isn't repeated, a failed check waits an hour, signed out or without a backend is never asked).
  - `plan_screen_test.dart`: 2 new tests (Pro bought on Android picked up on opening Account, with the Windows manage note; a check within the hour isn't repeated). The "ended Pro plan" test now covers the offline case, since opening Account checks again.
  - Live `play_billing_live_test.dart`: 1 new test. Bought on the phone, recorded by the server, then Pro in a second session of the same account with no store, kept and trusted offline. Entitlement and Play Billing live tests: 19 of 19.
- Gate: engine 363 + app 1,612 tests (2 skipped, as before); engine coverage 99.5 %, app coverage 95.1 %; benchmarks alone: dashboard 136 ms (budget 150), year report 157 ms (budget 500). All checks passed.
  - A first run made with the local Supabase containers still up failed only the dashboard timing (171 ms against 150). The rerun with them stopped passed. M6.4 doesn't touch the dashboard.
- **Not done / found:**
  - **Not tried by hand on Windows.** The cross-device path is tested in the live test against the local server; a real purchase still needs Play Console (M6.3 "Before release").
  - A Windows-only person cannot buy Pro until Microsoft Store purchases exist (needs Store distribution and a Partner Center account).
  - A plan bought within an hour of the last check shows on the next visit after that hour, or immediately with Check again.
  - The local edge runtime container exited (code 255) on `supabase start` and had to be started again with `docker start`; the live tests passed after that.

### M6.3 — Play Billing: subscriptions and lifetime, restore, grace and notifications ✅
Pro and lifetime can be bought in the Android app. A purchase counts once the server has read it from Google Play and recorded it for the signed-in account. Play's notifications keep it current (ADR-057). Product-owner decisions of 2026-11-28: buying needs an account, and the limits and the server's cloud gate switch on at release.
- **Server:**
  - `supabase/migrations/20261202000000_play_billing.sql`: entitlement rows per store purchase (`store_ref` = SHA-256 of the purchase token; `store_state`, `verified_at`). The M6.2 unique key became two partial unique indexes (store purchases, and operator grants per account and product). `billing_record_play`, `billing_play_owner` and `billing_revoke_play` can be run by the service role only. A purchase belongs to the first account that records it, and a refund is final.
  - `supabase/functions/_shared/play.ts`: the product catalog (`centsy_pro_monthly`, `centsy_pro_yearly`, `centsy_lifetime`), the service-account sign-in (RS256 JWT bearer through WebCrypto), reading purchases (`subscriptionsv2`, `products`) and turning Play's state into a row, acknowledging, and the database calls.
  - `billing-play`: verifies a purchase for the caller (Auth API), refuses another account's reference or a purchase another account recorded first, records it and acknowledges it. Pending payments are not recorded.
  - `billing-play-rtdn`: Pub/Sub push with a secret in the URL (since M7.6 Pub/Sub signed push, ADR-067). It reads the purchase from Play again for subscription and one-time notifications, revokes voided and revoked purchases, ignores unknown purchases, tests and other packages, and answers 503 so Pub/Sub sends again.
  - `config.jsonc`: both functions with `verify_jwt` off (they check the caller themselves).
  - `tool/entitlement_dev_key.dart` also writes the local Play settings: a throwaway service account and the notification secret, pointing at a fake Google Play on port 54390.
- **App** (`lib/features/entitlements/`):
  - `data/billing_store.dart`: `StoreItem`, and `BillingStore` with `PlayBillingStore` over `in_app_purchase` (Android only).
  - `data/billing_api.dart`: `SupabaseBillingApi` (failures by kind) and `accountRef` (the SHA-256 of the user id, Play's obfuscated account id).
  - `application/purchase_providers.dart`: `PurchaseController`. It buys, confirms with the server, finishes with the store only once recorded, then checks the plan. It quietly confirms unfinished purchases at start and runs Restore purchases.
  - `presentation/purchase_runner.dart` keeps the controller listening while the app is open.
  - **Plan card:** buy buttons with the store's prices (lifetime users still see the subscriptions), Restore purchases, what happened in words, and the Windows note ("buy on Android with this account, then Check again").
- **Dependency:** `in_app_purchase` ^3.3.1 (BSD-3, Play Billing Library 9.1.0).
- **Docs:** ADR-057 (and ADR-056's switch note); FREEMIUM_STRATEGY §6; DATABASE_SCHEMA; SECURITY_REQUIREMENTS; RISK_ASSESSMENT R-06 and R-08; ACCOUNT_AND_AUTHENTICATION; SYSTEM_ARCHITECTURE; TESTING_STRATEGY; MASTER_ROADMAP; CHANGELOG.
- **Tests:**
  - App: `purchase_test.dart` (25), `billing_api_test.dart` (5) and `plan_screen_test.dart` (+6), with `test/support/fake_billing.dart`.
  - pgTAP `play_billing_test.sql` (31); all server tests pass, 224 of 224.
  - Live `play_billing_live_test.dart` (13) against `test/cloud/fake_google_play.dart`. All live tests: 32 of 32 with `--concurrency=1`. The Android debug APK builds with the plugin.
- Gate: engine 363 + app 1416 tests (2 skipped, as before); engine coverage 99.5%, app coverage 94.9%; benchmarks alone: dashboard 126 ms (budget 150), year report 189 ms (budget 500). Both are slower than M6.2's 61 and 86 ms, measured with the local Supabase containers running; nothing in M6.3 touches those paths. All checks passed.
- **Before release** (needs the Play Console account; none of it can be done here):
  1. Create the products `centsy_pro_monthly`, `centsy_pro_yearly` (subscriptions, one base plan each, with a billing grace period) and `centsy_lifetime` (one-time) at the chosen prices (FREEMIUM §4).
  2. Create a Google Cloud service account, link it in Play Console with "View financial data" and "Manage orders", and set its JSON key as `CENTSY_PLAY_SERVICE_ACCOUNT`, together with `CENTSY_PLAY_PACKAGE` (`com.frnz.centsy` since M7.6; D-5), on the hosted project (`supabase secrets set`).
  3. Create a Pub/Sub topic and give Play's publisher (google-play-developer-notifications@system.gserviceaccount.com) the right to publish to it. Add a push subscription to `…/functions/v1/billing-play-rtdn` **with authentication on**: a service account of your own as its identity and an audience of your choice; set those as `CENTSY_PLAY_PUSH_ACCOUNT` and `CENTSY_PLAY_PUSH_AUDIENCE` (M7.6, ADR-067), deploy `billing-play` and `billing-play-rtdn`, set the topic in Play Console (Monetization setup), and send a test notification.
  4. Make the production signing key (M6.2) and build it into the release app.
  5. Build the release with `--dart-define=CENTSY_ENFORCE_LIMITS=true` and set `centsy_billing.settings.enforce_cloud = true`, both at the same time.
  6. Test on a device with a licence tester: buy each product, cancel, let a test subscription lapse into grace and hold, refund it, and restore on a second device. Switch monthly to yearly and yearly to monthly (M6.5): check the charge Play shows, that Pro never lapses, and that the deferred monthly purchase is recorded when it starts with the app closed.
- **Not done / found:**
  - **`PlayBillingStore` is untested on a device**: no Play Console account or licence tester here. Everything around it is tested with a fake store, and the server side runs against a fake Google Play that follows the API's documented shapes.
  - **Guest purchases are not built** (deferred by the product owner).
  - **Windows cannot buy** (M6.4), but a plan bought on Android reaches Windows through the account: since M6.4 it arrives when Account is opened (ADR-060), or with Check again.
  - **Billing grace:** Pro is extended 7 days from each read while Play reports grace. If every notification were lost, a subscription in grace could stay Pro up to 7 days after its grace ended.
  - **Monthly ↔ yearly changes** record the new purchase as its own row, and the old one expires by its own notification. Since M6.5 they are made in the app, and a replacement is recorded from its notification too (ADR-061).
  - The Free limits and the server gate are **still off** until release (decision above). PlanNote still says "Open to everyone until Pro is available", which is accurate for builds without enforcement.
  - The notification endpoint trusts a URL secret, not Pub/Sub's OIDC token. A forged notification can only cause a re-read from Play. *(M7.6: it checks the OIDC token now.)*
  - There is no rate limit on `billing-play` beyond the platform's own.

### Phase 0 — Discovery & Planning ✅ (approved 2026-11-21)
Documentation set in `docs/`. Recommendations for D-1…D-8 approved, except D-5 (see below).

### M1.0 — Repo hygiene ✅
Verified 2026-11-21:
- Git repository initialized (nothing committed yet).
- Removed `ios/`, `linux/`, `macos/`, `web/` (D-4).
- Android `namespace`/`applicationId` → `app.centsy` (**placeholder**, D-5 still open; `com.frnz.centsy` since M7.6). `MainActivity` moved to `app.centsy`. Label "Centsy".
- Windows: binary `centsy.exe`, window title and version resources "Centsy".
- Strict analyzer settings (strict casts/inference/raw types + extra lints) for the app and the engine.
- Pub workspace with `packages/centsy_engine`. The app depends on it by path.
- `tool/check.ps1` quality gate: pub get, format check, analyze (`--fatal-infos`) for app + engine, engine tests, app tests, no-floating-point scan of the engine.
- `flutter build windows --debug` ✅ → `build/windows/x64/runner/Debug/centsy.exe`
- `flutter build apk --debug` ✅ → `build/app/outputs/flutter-apk/app-debug.apk`

### M2.0 — Engine money core ✅
`packages/centsy_engine/lib/src/money/`:
- `Currency` + `Currencies` registry (23 currencies, exponents 0/2/3, PHP default base).
- `Money`: int64 minor units. Checked add/subtract/negate/times (throws `MoneyOverflowException`, never wraps). Mixing currencies throws `CurrencyMismatchException`. Exact parsing that **rejects** excess precision rather than rounding. `toDecimalString` for export.
- `allocate` / `split`: largest-remainder, deterministic, always sums exactly, sign-preserving.
- `MoneyFormatter`: symbol, grouping, sign modes, typographic minus, configurable separators.
- `roundDivide`: BigInt rational rounding (half-away-from-zero, half-even, down).
- `ExchangeRate`: decimal-text rates, exact BigInt conversion across differing exponents.
- **Tests: 99 passing** (table-driven + seeded property tests over 3 seeds × 2,000 iterations: allocation sums, split spread ≤ 1, format↔parse round-trip for every currency, additive identities, FX vs independent BigInt reference).

### M2.1 — Encrypted database spike ✅ (D-2 resolved: encrypt, using sqlite3mc)
Verified 2026-11-21 on **Windows 11 (desktop)** and **Android 17 emulator (Pixel 10 Pro, x86_64)**:
- `lib/core/database/`: `configureEncryptedConnection`, `resolveDatabaseKey` (no-data-loss key rules), `openEncryptedDatabase`, `SecureStorageDatabaseKeyStore`, typed `DatabaseOpenException`s. Details in DATABASE_SCHEMA §5.
- Host tests (15, Windows): cipher present, no plaintext in DB or WAL bytes, wrong key rejected with file untouched, keyless open can't read, malformed key rejected, FKs + WAL on, missing-key-with-existing-file refuses without writing, dropped-write keystore refuses before creating a DB, Drift write/close/reopen, transaction rollback on FK failure, 64-bit integer round-trip.
- Device tests (`integration_test/database_spike_test.dart`), two separate launches on each platform: run 2 read run 1's data with the key from real secure storage; on-disk header not plaintext.
- Release builds: `app-release.apk` contains `libsqlite3mc.so` for arm64-v8a, armeabi-v7a, x86_64. Windows Release bundles `sqlite3mc.dll`.
- Perf sample (10k inserts / SUM): Windows ~105 ms / ~6 ms. Android emulator ~160 ms / ~7–14 ms.
- Android Auto Backup and device transfer disabled (non-transferable Keystore key).
- Spike-only Drift schema lives in `test/support/spike_database.dart` (not production).

### M2.2 — Schema v1 + migration framework ✅
Verified 2026-11-21:
- `CentsyDatabase` (schema v1): currencies, profiles, accounts, categories, transactions, ledger_entries, app_settings. about 40 CHECK constraints, 8 triggers, FKs (entries cascade with their transaction; accounts/categories with entries cannot be hard-deleted). See DATABASE_SCHEMA.md.
- Engine domain enums with frozen persisted codes (`ledger_enums.dart`, 4 tests).
- Currencies table kept equal to the engine registry on every open.
- Migration framework: `drift_schemas/centsy/drift_schema_v1.json` snapshot + generated verifier helpers. Preflight guard (refuse newer schema, integrity check + encrypted pre-migration backup for older, keep 3). Post-migration integrity + FK check. Typed errors thrown from `CentsyDatabase.open`.
- **Bugs caught by the new tests before shipping:** (1) date/time CHECKs let garbage through because `date()` returns NULL and a NULL CHECK passes; fixed with `IS`. (2) SQLite `time()` accepts `24:00`; added an upper bound. (3) Drift's schema validator ignores CHECKs and triggers; added a stricter SQL comparison, mutation-tested. (4) drift_dev cannot generate tests for a column named `class`; renamed to `account_class`.
- Tests: 39 new host tests (schema_v1 32, schema_guard 7). Gate: engine 103 + app 55, all passing.
- Device: `integration_test/database_test.dart` on the real schema, two launches each on Windows and the Android 17 emulator: persistence ✅, encrypted file ✅, wrong-currency trigger fires ✅. Insert 5k txns / 10k entries: 194–208 ms (Windows), 201–311 ms (emulator). Balance query with join over 10k entries: 7–12 ms.

### M2.3 — Write path (posting builders + use cases) ✅
Verified 2026-11-21:
- Engine: `CalendarDate`, `ClockTime`, `Clock`, `UuidV7Generator`, `TransactionDraft` (8 kinds), `JournalBuilder`, `JournalEntry` (balanced by construction), `LedgerRefs`, `LedgerViolation`. Details in FINANCIAL_ENGINE §10.
- App: `LedgerService` (record / edit / delete / restore / adjustBalanceTo), `LedgerRepository` (sole writer, SQL re-check of L1), `ProfileRepository` (profile + system categories), minimal `AccountRepository.create`.
- Every FINANCIAL_ENGINE §3 row has a test asserting exact postings (21 cases), plus 32 validation cases.
- Property tests: engine (3 seeds × 3,000 random drafts vs an independent model) and **database** (3 seeds × 250 random record/edit/delete/restore steps with a clock that also goes backwards; stored balances must equal the model and every live transaction must balance after every step). A planted bug (balance query not excluding deleted rows) was caught at step 1–22.
- Rollback: an FK failure or currency trigger mid-write leaves no rows. A failed edit leaves the old postings and version intact.
- Coverage tooling added. **Engine 99.3% line coverage** (journal_builder 100%), enforced ≥ 95% by the gate.
- Gate: engine 190 + app 78 tests passing.

### M2.4 — Calculation services ✅
Verified 2026-11-21:
- Engine: `LedgerAggregator` (reference), `FinancialCalculator` (shared rules), `BalanceSheet`, `CashFlow`, `CurrencyTotals` with safe conversion, `DatePeriod`. 16 tests, including a hand-computed month and the net-worth identity.
- App: `LedgerQueryRepository` (SQL aggregates), `FinancialSummaryService`.
- **Parity:** SQL ≡ engine on 10,000 random transactions through the real service (deletes, edits, future dates, FX, nested categories, flags). A planted off-by-one-day bug was caught.
- **Benchmark failed first, then fixed (ADR-020):** balance sheet ~1.1 s at 100k postings → 19 ms (host) after trigger-maintained date/live copies on postings, partial covering indexes, a covering-friendly query, and an 8 MB page cache. A plan test guards index use without ANALYZE stats.
- Device (two launches each): Windows 19–20 ms + 2–3 ms; Android 17 emulator 40–78 ms + 17–20 ms (budget 150 ms combined).
- Gate: engine 206 tests (99.6% coverage) + app 83 tests.

### M2.5 — Integrity checker + category management ✅
Verified 2026-11-21:
- `LedgerIntegrityService`: 12 issue kinds and two depths (`ledgerOnly` for background start-up; `full` before backup, restore, migration and upload). Reports contain ids only, are capped per kind, and never trigger a repair. Each kind is tested against a deliberately corrupted database, including a physically damaged file (reported, not thrown).
- Integrity is also asserted after the 10k-transaction parity run, after every randomized property run, and on the 100k benchmark.
- Tuned by measurement: full check 3.7 s → 1.3 s on the host at 100k postings. Device: Windows full 0.67 s / ledger-only 0.25 s; Android emulator 0.8–1.4 s / 0.23–0.52 s.
- `CategoryRepository` + `DefaultCategories` (16 expense with 9 sub-categories, 8 income): seed (idempotent, selectable), create, update/move, archive (cascades to children), delete (unused only). 14 tests.
- **App coverage measured and enforced: 95.6%** (gate ≥ 85%). Engine 99.6% (gate ≥ 95%).
- Gate: engine 206 + app 114 tests passing.

### M1.1 — App shell ✅
Verified 2026-11-21:
- `lib/main.dart` → `ProviderScope` + `CentsyApp` (`MaterialApp.router`, temporary seed theme until M1.2). Counter template removed.
- go_router `StatefulShellRoute` with one branch per section (state kept per branch); `/add` opens above the shell as a full-screen dialog (placeholder until M3.2).
- `AdaptiveShell` picks the layout by width: < 600 bottom bar Home · Transactions · ＋ · Reports · More (More = sheet with the other five sections, and the slot shows the current one); 600–1023 navigation rail + add button; ≥ 1024 extended sidebar + "New transaction".
- Android back: from any section returns to Dashboard, then exits; closes the add screen first.
- Keyboard: `Ctrl+N` (no duplicate add screens), `Ctrl+1…8` sections, installed above the router (ADR-024).
- Windows: minimum window 400×560 logical (DPI-scaled, so the phone layout is reachable), default 1280×800.
- Decisions: `material_ui` instead of SDK Material (ADR-022), Riverpod without codegen (ADR-023). `intl` from the roadmap line is not added yet: nothing needs it until dates are formatted (M3).
- Tests: 11 widget tests (each width, More sheet, add, back incl. exit, shortcuts, live resize desktop → tablet → phone → desktop keeping the section). Device smoke test: Windows window 1264×761 → sidebar; Android emulator 427×952 → bottom bar; navigation works on both. Release builds OK.
- Gate: engine 206 + app 123 tests; app coverage 96.4%.

### M1.2 — Design system ✅
Verified 2026-11-21:
- Tokens (`CentsyColors` light/dark, spacing, radii, motion), explicit Material colour scheme (no seed), Inter 4.1 bundled (400/500/600), money styles with tabular figures, component themes.
- Components: `MoneyText`, `AmountInput`, `BudgetProgressBar`, `SectionCard`, `StatTile`, `EmptyState`, `ProBadge`. Debug-only design gallery (Settings → "Design system (debug)").
- **Contrast test enforces WCAG AA** for every token pairing in both themes (53 checks). It changed 5 proposal colours (BRAND_IDENTITY §4b).
- Tests: component tests, 4 golden images (phone/desktop × light/dark, real fonts), layout regression test.
- **Bug found on device, not by goldens:** the gallery crashed on the Android emulator (first layout pass at width 0 → negative `SizedBox` width). Fixed with a clamp, plus a regression test confirmed to fail without the fix.
- Verified on the Android emulator (screenshot: gallery, themed bottom bar).
- Gate: engine 206 + app 209 tests; app coverage 95.1%.

### M1.3 — Logo and app icons ✅
Verified 2026-11-21:
- Three "Balanced C" concepts rendered and compared at launcher sizes and real 16–48 px (`docs/brand/logo_concepts.png`). **Product owner chose B, "Two-tone C + cent", on Sage 700.**
- Mark geometry in code (`lib/design_system/brand/centsy_mark.dart`) with `CentsyMark`, `CentsyLogo` (mark + wordmark) and theme-aware colours.
- Generated assets: Android adaptive icon (vector foreground + monochrome for Android 13 themed icons + Sage background), legacy PNGs for Android 7, Windows `app_icon.ico` (16–256), SVGs, light/dark lockups, Play Store 512 px icon (`docs/brand/`).
- A 512 px render showed a lopsided bulge at the colour joint. Fixed with a butt joint plus round mouth caps.
- Drift check: 9 always-on tests compare committed asset files with the geometry and check the safe zone.
- **On device:** Android app drawer shows the new icon (circle mask). The icon extracted from the Windows release `centsy.exe` is the Centsy mark.
- Iconography decision: Material Icons, not Material Symbols (ADR-027).
- Gate: engine 206 + app 222 tests; app coverage 95.4%.

### M1.4 — Prototype screens (built; awaiting sign-off)
Verified 2026-11-21:
- Real screens on sample data, via providers (ADR-028): Dashboard, Transactions (+ details sheet/pane), Accounts + Account detail, Budgets, Add transaction. Remaining sections stay placeholders (Analytics M3.7, Goals M3.5, Recurring M3.6, Settings M3.9).
- New components: `TransactionTile`, `CategoryBreakdownBar` (stacked bar + legend with integer % that sum to 100), `StatGroup`, category icon map.
- Review of 8 goldens at 390 px found 6 defects (truncated amounts ×2, wrapping nav label, non-scrollable-looking strip, misaligned titles, truncated register subtitles). All fixed; see DESIGN_SYSTEM §11.
- **Accessibility bug found and fixed:** `SectionCard` merged whole sections into one screen-reader label. Regression test confirmed to fail without the fix.
- Tests: 17 prototype screen tests (navigation, search/filters, master–detail, validation, hand-checked register balances), StatGroup and semantics regressions, 8 goldens. Gate: engine 206 + app 250 tests; app coverage 94.8%.
- On device: Android emulator dashboard renders as in the goldens. A black screen seen first was the emulator's state (hours of uptime, heavy swapping, crashing system services); after a reboot the same build rendered correctly.

### Redesign R1 — Tokens v2, Montserrat, Material Symbols ✅
Verified 2026-11-21:
- Phase 1 audit and plan: `docs/REDESIGN_AUDIT.md`. Product-owner decisions: Montserrat everywhere, expenses stay neutral (red for problems), M1.4 committed as baseline (`d6e1cff`).
- **Montserrat 7.222** replaces Inter (OFL, official repository). Gate passed before adoption: font tables have `tnum`, `lnum`, ₱ and −; rendered-width test proves tabular digits are active.
- **Material Symbols Rounded** replaces Material Icons in all 59 uses; selected states via `fill: 1`. Release APK measurement: 34 MB of Symbols fonts tree-shaken to about 203 KB.
- Tokens v2: savings colour, glass tint/border/shadow, on-glass text colours, blur, xl radius, motion (exit, page, reduced motion), icon sizes, heights, shadows. Contrast test extended: savings, and text on glass over black and white (all pass).
- Montserrat is wider: `StatGroup` threshold 170 px, so paired figures stack on phones; goldens now include 360 px (dashboard, add). Hero and credit card summaries use `StatGroup`.
- Brand lockups regenerated with the Montserrat wordmark.
- Gate: engine 206 + app 270 tests; app coverage 94.5%.

### Redesign R2 — Glass and feedback components ✅
Verified 2026-11-21:
- `GlassSurface` (blur σ 18, 86 % tint, edge highlight, shadow painted only outside the shape so the glass never looks grey). Opaque fallback under `GlassScope(reduceTransparency: true)` or platform high contrast; the in-app switch arrived with Settings (M3.9a).
- Phone navigation is now a **floating glass bar** (`FloatingGlassBar` around the unchanged Material `NavigationBar`, 64 px, inset 12 px, above the gesture area). The shell uses `extendBody`; `PageBody` and the transactions list add the bar's height to their bottom padding (shell test proves the last card ends above the bar).
- `showCentsySheet` (glass for navigation/choices, opaque for content with amounts), `GlassDialog` + `showGlassDialog`, `GlassToolbar`, glass toasts (`showToast`, tones info/success/problem, optional action) replacing snack bars; More sheet is glass, transaction details stay opaque.
- `CategoryIcon` (tinted rounded container), `Skeleton`/`SkeletonBox`/`SkeletonRows` (one "Loading" for screen readers, still under reduced motion), `ErrorState` (live region, optional retry). `EmptyState` moved to `feedback.dart` (same API).
- Contrast: success/error icons on glass ≥ 3:1 over black and white; every tint colour ≥ 3:1 on its container. Drag handle changed from `borderStrong` (2.3:1 on glass) to `onGlassSecondary` after the test caught it.
- Gallery shows the real glass components over stripes, blurred and reduced, plus a Feedback section. Fixed a gallery bug (stripes rendered at zero height since R1). New goldens: More sheet light/dark, toast over content.
- On device (Android emulator, release build): bar floats with content blurring underneath; More sheet frosted and readable.
- Not measured yet: frame times of the blur while scrolling on a mid-range device (moved to R6/R7 profiling).
- Gate: engine 206 + app 299 tests; app coverage 94.7%.

### Redesign R3 — Dashboard ✅
Verified 2026-11-21:
- Hierarchy: one dominant balance (new `MoneySize.hero`, 40/48, shrinks to fit instead of being cut off) on a borderless surface; net worth and owed beneath it; quick actions; this month; then accounts, recent, budgets, coming up. Larger gaps between sections (24 px) than inside groups (12 px).
- Quick actions (Expense, Income, Transfer) open Add preset to the type via `/add?kind=…` (`addTransactionLocation`, `addKindFromQuery`; unknown values and refunds fall back to expense).
- This month: income/spent pair plus a cash-flow line that says the result in words and colour ("Spent more than came in" with the problem colour when negative).
- Coming up uses `CategoryIcon`. Recent rows keep their round badges until R4 rebuilds transaction rows.
- Layout: one column < 900 px, two columns to 1150 px, three zones (overview · activity · accounts and budgets) from 1150 px, i.e. a ≥ 1440 px window with the sidebar.
- Tests: quick actions preset each type, query parsing, hero shrink-to-fit; desktop test now scrolls Recent into view (pushed down by quick actions, behaviour unchanged). New golden: three-zone desktop at 1600 px.
- On device: dashboard as in the goldens; Income quick action opens Add with Income selected.
- Gate: engine 206 + app 303 tests; app coverage 94.8%.

### Redesign R4 — Transactions and Add ✅
Verified 2026-11-21:
- Transaction rows use `CategoryIcon`; the tint shows the type (neutral spending, green money in, grey transfers), alongside the amount's sign.
- Day headers are stronger (title weight) and show what was spent that day (`spentOn`: expenses less refunds; income and transfers excluded).
- Filters are `FilterPills` (filled primary when active, bolder label; scroll sideways if needed) instead of input-like chips.
- Add: category grid (`CategoryTile`, `CategoryGrid`) shows two rows of the most-used categories (`categoriesByUse`, children count for their parent) plus "All categories", which opens a glass sheet with the full list. A category picked there takes the last visible slot. Save sits in a floating glass bar (`GlassToolbar(expand: true)`) that rides above the keyboard; the form scrolls under it.
- Tile names never break inside a word: the font shrinks for long single words (min 10 px). Found in golden review ("Transportatio/n").
- Tests: usage ordering, sheet pick-and-save, daily totals against a hand computation, tile label and selection semantics, transfer tint contrast. New golden: All categories sheet.
- On device: Add screen with keyboard open shows the save bar above it.
- Gate: engine 206 + app 309 tests; app coverage 95.0%.

### Redesign R5 — Accounts and budgets ✅
Verified 2026-11-21:
- `WalletCard`: each account is a softly tinted card (tint per account type, `accountKindTint`; the type is always written too) with name, balance, type, and a credit-used bar for cards. Used on the Accounts screen (two per row on phones) and the dashboard strip; the desktop dashboard list uses tinted `CategoryIcon`s. Account helpers moved to `features/shared/presentation/account_style.dart`.
- Accounts: groups "What you have" / "What you owe" with totals; side by side from 900 px.
- Account detail: tinted header (type · institution, balance, credit summary); actions below it on the plain background; history beside the summary from 900 px.
- Budgets: `BudgetRing` (share of the month's budget spent, same 80 % / 100 % bands as the bars, percentage written inside and spoken), budgeted/spent/left, and status counts ("1 over · 1 close to limit · 3 on track"); categories use `CategoryIcon`; summary beside categories from 900 px. `budgetStatusColor` shared by bars, ring, wallet cards and pills.
- Contrast: text (primary and secondary) on every tint container ≥ 4.5:1 in both themes.
- Tests: wallet grid columns and desktop groups, detail and budgets two-column layouts, ring labels and colours per band, status counts against sample data. New goldens: accounts phone and desktop, card detail desktop, budgets desktop.
- On device: Accounts screen matches the goldens.
- Gate: engine 206 + app 320 tests; app coverage 95.3%.

### Redesign R6 — Motion and accessibility ✅
Verified 2026-11-21:
- **Motion** (`design_system/motion.dart`): page transitions are a 260 ms fade-and-rise (160 ms back) on every platform, replacing Material's 450 ms default; dashboard sections fade up once (staggered, all within 300 ms); headline figures crossfade when they change (`MoneyText(animate: true)`: hero balance, budget totals); the budget ring sweeps to new values. Everything is instant under reduced motion. A test asserts no transition exceeds 300 ms; mutation checks confirmed the reduced-motion tests fail when either path is removed. (Flutter also shortens animations to 5 % under reduced motion, so the page test inspects the first frame.)
- **Accessibility sweep** (`test/app/accessibility_test.dart`) over Dashboard, Transactions, Accounts, card detail, Budgets and Add at phone and desktop sizes: labelled tap targets, 48 px targets, 200 % text without overflow and with no amount cut off, both linear and Android 14-style non-linear scaling, and a screen-reader walk-through (headings in reading order, labels before amounts).
- **Found and fixed by the sweep and the emulator:**
  - Budget bars overflowed at 200 % (17 places): the amounts line now stays on one row when it fits and stacks when it does not.
  - Dashboard hero label and the wallet strip (fixed 136 px height) overflowed; the strip now takes its tallest card's height and widens cards with text size.
  - On the emulator at 200 %, paired figures were cut off although tests passed: layout thresholds were scaled like font sizes, which Android 14 enlarges non-linearly. New `textGrowth(context)` measures growth at body size; the sweep now includes a non-linear scaler at the emulator's width (mutation-checked: the old code reproduces the device failure).
  - Large amounts (`display`, `hero`) shrink to fit instead of fading.
- Not used: Flutter's pixel-sampling `textContrastGuideline` measures anti-aliased edge pixels of Montserrat (reported near-black text as 1.4:1). Exact colour pairs remain enforced in `contrast_test.dart`.
- Not done: a full TalkBack session by a person and blur frame-time profiling (R7).
- Gate: engine 206 + app 370 tests; app coverage 96.7%.

### Redesign R7 — QA and functionality preservation report ✅
Verified 2026-11-21. Scope: R1–R6 (`9c76ec4` … `6e15035`) plus R7 fixes, against the M1.4 baseline `d6e1cff`.

**Functionality preserved**
- **No non-UI code changed.** `git diff d6e1cff..HEAD` is empty for `packages/centsy_engine`, `lib/core`, `drift_schemas` and every `lib/features/*/{data,application,domain}`. The money engine, encrypted database, ledger write path, integrity checker and categories are byte-for-byte the baseline.
- **Every baseline test still runs and passes.** Engine 206 → 206; app 250 → 370. Of the 23 lines removed from existing tests, all are like-for-like replacements: Material Icons → Symbols, Inter → Montserrat, `ChoiceChip` → `CategoryTile` finder for the new category grid, larger gallery golden sizes, and " left"/" over" fragments → full-phrase checks ("₱550.00 left"). No assertion was dropped; one desktop test scrolls Recent into view (moved down by quick actions).
- Behaviour still covered by those tests: adaptive navigation and resizing, Android back, Ctrl+N / Ctrl+1–8, search and filters, day grouping, master–detail, Add validation and transfer rules, account register running balances, credit summary, budget month navigation, sample-data consistency.

**Added behaviour (all tested):** quick actions preset Add's type; most-used categories first with an "All categories" sheet; daily spending in day headers; budget ring and status counts; glass toasts with actions; skeleton and error states (ready for Phase 3 data loading).

**Visual review:** 23 goldens (12 at baseline), each reviewed when changed: phone 360/390 and desktop 1280/1600, light and dark, glass overlays (More sheet, toast, All categories), gallery with blurred and reduced-transparency glass.

**Accessibility**
- Automated sweep on every implemented screen (phone and desktop): labelled 48 px tap targets; 200 % text with no overflow and no amount cut off, under linear and Android 14-style non-linear scaling (including the emulator's 488 dp width); screen-reader walk-through (headings in order, labels before amounts, paired figures and legend rows as single units); text and icon contrast on every token pairing, glass and tint container in both themes; reduced motion.
- **Android accessibility tree checked on the emulator** (`uiautomator dump`): labels reach TalkBack's layer; amounts are spoken in words ("minus 18,776.00 Philippine Peso").
- **Found in R7 and fixed:** side-by-side figures were read as "Net worth, Owed on cards & loans, 43,260.00, 8,740.00" (labels first, then amounts). Each `StatGroup` item and each breakdown legend row is now one merged unit ("Net worth, 43,260.00 Philippine Peso"); confirmed in the device dump; regression test fails without the fix.

**Performance (Android emulator, profile build, `integration_test/scroll_perf_test.dart`)**

| Dashboard scroll, 831–835 frames | Build avg / p90 | Raster avg / p90 / p99 |
|---|---|---|
| Glass bar (blur) | 1.5 / 2.2 ms | 13.2 / 17.2 / 18.9 ms |
| Opaque bar (reduce transparency) | 1.3 / 2.2 ms | 13.6 / 17.3 / 19.3 ms |

The blur adds no measurable cost on the emulator. The emulator's GPU is itself slow (about 42 % of frames over 16 ms in both modes), so absolute numbers say nothing about real phones. Release APK 56.5 MB (fat, 3 ABIs; 56.2 MB before the redesign); icon fonts tree-shaken to about 203 KB.

**Platforms:** Android emulator (release build: dashboard, Add with keyboard, More sheet, Accounts, 200 % text) and Windows (release build, 1500 × 950: three-zone dashboard, follows system dark mode).

**Not done / known limitations**
- Frame times on a real mid-range Android phone (needs hardware).
- A hands-on TalkBack and Windows Narrator session by a person; the automated checks and the Android tree dump do not replace it.
- Flutter's pixel-sampling contrast check is not usable with Montserrat (measures anti-aliased edges); exact token pairs are tested instead.
- An account named after its type shows the word twice on its wallet card ("Cash · Cash").
- Screens still show labelled sample data; real data arrives in Phase 3 (M3.1–M3.3), where the skeleton and error states get used.
- Gate: engine 206 + app 370 tests; engine coverage 99.6 %, app coverage 96.7 %.

### M3.1a — Account management and live queries (data layer) ✅
Verified 2026-11-21. First step of M3.1 (onboarding + accounts on the real database). No schema change.
- `AccountService.create`: account plus opening balance (display balance: money held, possibly negative, or amount owed) in **one database transaction**; zero opening balance records nothing; currency mismatch refused. Proven atomic: a failing ledger write leaves no account behind.
- `AccountRepository`: `update` (name, institution, spendable, net worth, card details; kind and currency fixed), `setArchived`, `delete` (only when no posting refers to the account, live **or deleted-but-restorable**; otherwise `AccountViolation.inUse` and the UI offers archive), `isUsed`. Typed `AccountValidationException` replaces `ArgumentError` (one existing test now asserts the specific violation). New accounts go to the end of the sort order.
- `ActivityQueryRepository` (Drift watch streams): `watchAccounts` (display balances from one query with a correlated sum on the covering index) and `watchActivity` (live transactions newest first, with account and category names, filtered by account, limited).
- `SettingsRepository` (`app_settings`; `onboarding.complete`), `ProfileRepository.primaryProfileId`.
- Product decision (2026-11-21): once real data is in use, features without a data source yet (budgets M3.4, upcoming bills M3.6, reports) show honest empty states; sample data stays only in tests, goldens and the design gallery.
- Tests: 13 (opening balances for asset/overdrawn/liability and their absence from cash flow, atomicity, edit/archive/delete rules, activity order/filter/limit, streams re-emitting on change, settings, profile).
- Gate: engine 206 + app 383 tests; app coverage 96.8%.

### M3.1b — Startup, onboarding, Accounts on the real database ✅
Verified 2026-11-21.
- **Startup gate** (`CentsyApp`): opens the encrypted database (`databaseProvider`, `centsy.db` in app support, key in platform secure storage), then onboarding on first run, then the app. Open failures show `StartupErrorScreen`: plain explanation per failure (key missing, key mismatch, newer version, corrupt, other), always stating nothing was deleted, with Try again. No automatic retries (Riverpod 3 retries failing providers by default; these failures do not fix themselves).
- **Session and data providers** (`lib/app/data_providers.dart`): clock, ids, today, repositories, services, `sessionProvider` (profile + onboarded), `profileIdProvider`.
- **Onboarding** (DESIGN_SYSTEM §6): currency (23, searchable, PHP default) → first account (type, name, balance or amount owed) → starter categories → done; every step skippable, no sign-up. `OnboardingService` writes profile, categories, first account (or a zero-balance "Cash" wallet if skipped) and the completion flag in **one database transaction**. "Add your first transaction" opens Add straight after.
- **Accounts on real data**: list (live balances, Archived section, empty state), account detail with register and running balances, actions menu (Edit, Archive/Unarchive with Undo, Delete only when unused, otherwise a dialog offering Archive), `AccountFormScreen` (create with opening balance; edit name, provider, card limit and due day; type and currency fixed). Routes `/accounts/new`, `/accounts/:id/edit`. Dashboard account cards now link to real accounts.
- `TxKind.balance` for opening balances and adjustments (neutral in lists; never income or spending).
- **Found on the emulator and fixed:** onboarding category chips looked the same selected and unselected (two similar fills, no checkmark). Selected now shows a check, unselected an outline and its icon; regression test added.
- **Tests:** test database seeded with the sample dataset through the real services (opening balances chosen so balances match); it reproduces every sample balance, row and due date, and the card register's hand-computed running balances. Onboarding (8: full path, skip all, validation and back, add-first-transaction exit, finished setup skipped on restart, startup errors and retry), account screens (7: add, card fields, name required, edit, archive/undo, delete refused with archive offered, delete unused), mapping (5). Existing app tests run through the startup gate on the seeded database; test databases close streams synchronously (Drift otherwise leaves a zero-length timer that widget tests report).
- **On device** (Android emulator, release build): encrypted database created on first launch; full onboarding; data survives force-stop and relaunch; onboarding not shown again; Accounts shows the real account.
- Still sample until M3.1c: dashboard figures, Transactions, Budgets, Add (does not save yet).
- Gate: engine 206 + app 403 tests; app coverage 95.9%.

### M3.1c — Every screen on the real database; Add saves ✅ (M3.1 complete)
Verified 2026-11-21.
- **Dashboard** reads the engine (FinancialSummaryService): available to spend, net worth, owed, the month's money in and spending (net of refunds), "Where it went" rolled up to parent categories (top four, then Other), Recent from the ledger. Recomputed live after any change. Budgets and Coming up are hidden until M3.4/M3.6 (product decision 2026-11-21). Empty states: "No transactions yet", "Nothing spent yet this month."
- **Transactions** lists every live transaction (day groups, filters, search, details as before), with loading, error and empty states. Not paged yet: paging for very long histories is part of M3.2.
- **Budgets** shows an honest empty state ("Budgets are on the way"); the budget components stay in the design system for M3.4.
- **Add saves** expenses, income and transfers through LedgerService (balanced by construction, re-checked in SQL). Categories come from the database (onboarding's choices respected, most-used first, children count for their parent); accounts are the live, unarchived ones (default: first spendable); the amount uses the account's currency; transfers across currencies are refused until FX (M4.4). The saved toast offers Undo (deletes the transaction). Without accounts, Add asks for one first.
- **No sample data in the app:** the sample providers and "Sample data" tag are gone; `SampleData` moved to `test/support/` (tests, goldens).
- **Acceptance (MASTER_ROADMAP M3.1): first transaction under 60 s from install, offline.** `integration_test/first_transaction_test.dart` (own database file and key): fresh install → skip setup → Expense → 250 → Food → Save → shown on the dashboard. Measured: **Windows 3.6 s, Android emulator 6.2 s** (debug builds, automated taps). No networking package in the dependencies.
- **Tests:** dashboard figures checked against the engine (spent ₱7,314.75 = seven expenses less the ₱499 refund), saving with undo, empty states for a new user (3), accessibility and motion tests on real data (they now wait for the dashboard to load). 
- **On device** (release build): new-user dashboard at zero; an expense recorded through the UI survives force-stop and relaunch; negative cash and "Spent more than came in" shown correctly.
- **Test-tool hazard (not an app bug):** running `flutter test integration_test/... -d <device>` installs a debug build over the release build, which replaces the app and **wipes its data on that device** (data recorded earlier on the emulator was lost this way). Use a separate device or emulator for integration runs.
- Gate: engine 206 + app 404 tests; app coverage 94.7%.

### M3.2a — Edit, delete with undo, payee, startup data check ✅
Verified 2026-11-21.
- **Edit**: transaction details → Edit opens the Add form prefilled (`/transactions/:id/edit`) and saves with `LedgerService.edit` (validated and balanced like a new entry; reconciled transactions stay locked by the ledger). Editable now: expenses, income and transfers with one category. Opening balances, adjustments, refunds and splits are not opened in the editor (splits and refunds: M3.2b). A subcategory (e.g. "Dining Out") is shown selected while editing instead of being silently replaced by its parent (mutation-checked).
- **Delete with undo**: Delete removes the transaction at once (soft delete) and the toast's Undo restores it; reconciled transactions are refused with a plain message. On phones the details sheet closes first (`showToastWith` keeps the toast working after it is gone).
- **Payee**: optional "Payee or description" on Add/Edit; becomes the list title.
- **Startup data check** (product decision 2026-11-21: banner, app stays usable): the ledger-only integrity check runs once per app start in the background. If it finds anything, the dashboard shows "Centsy found a problem in your data. Nothing was changed." with Details (`/data-check`): plain words per kind, counts, record ids for support (never amounts, payees or notes), copy and check again. It never repairs; new writes stay validated.
- Tests: 7 (edit keeps the subcategory and updates everywhere, editor not offered for opening balances, delete + undo, payee title, healthy ledger shows no banner, a reported problem shows banner and details while figures stay usable, every kind has plain words).
- On device: startup check on the real encrypted database: no banner; data recorded earlier still present.
- Gate: engine 206 + app 411 tests; app coverage 94.2%.

### M3.2b — Splits and refunds ✅
Verified 2026-11-21.
- **Splits** (expenses and income): Split turns the category into lines of category + amount (compact `AmountInput`), with add/remove (at least two) and a live status: "Left to assign ₱x", "Over by ₱x" (problem colour) or "All assigned". Saving requires every line complete and the lines to equal the total ("The lines add up to ₱700.00; the total is ₱1,000.00"). "Use one category" goes back. Saved as one transaction with one posting per line; a saved split reopens split in the editor. Categories of every line (subcategories included) stay as they are while editing.
- **Refunds**: an expense's details offer "Record a refund", which opens the form in refund mode: no type switcher, a header "Money back for Shopee · Nov 18 · ₱1,899.00", prefilled account, category (or split lines), amount and payee, "Refunded to". Partial refunds are allowed; more than the original is refused in the form (the ledger itself only checks that the target is a live expense). Saved as a `RefundDraft` linked to the expense; refunds can be edited too. `Activity` now carries `refundOfId`.
- Shared "All categories" sheet (`showCategorySheet`) for the main picker and split lines.
- Tests: 6 (split saved as two postings with live status, incomplete and unbalanced lines refused, a saved split reopens split, refund prefilled and linked, refund cap, refunds offered only for expenses).
- On device: split editor at phone size (first line takes the chosen category, status follows the total).
- Gate: engine 206 + app 417 tests; app coverage 94.3%.

### M3.2c — Long histories: paging, SQL filters, desktop table ✅ (M3.2 complete)
Verified 2026-11-21.
- **Paged list** (`ActivityQueryRepository.watchActivityPage`): the newest N transactions **extended to whole days** (so day totals are never partial), filter by type and search (payee, note, category or account name; `%` and `_` typed literally) done in SQL on the `transactions_profile_date` index; `hasMore`; entry lookup chunked under SQLite's variable limit. The Transactions screen loads 150 rows at a time, asks for more well before the end, builds rows lazily, keeps the previous rows while a bigger page loads, and debounces search (250 ms).
- No screen loads the whole history any more: the editor and the desktop details pane load one transaction by id (`watchActivityById`), and the Add screen's "most used first" comes from per-category posting counts in SQL (`watchCategoryUse`; a subcategory's use counts for its parent).
- **Desktop table** (≥ 900 px): Payee · Category · Account · Amount columns (amount column fixed and scaled with text size, so columns line up and amounts are never cut off at 200 %), arrow keys move the selection, details pane beside it.
- **Acceptance (MASTER_ROADMAP M3.2): 50,000 transactions** (`integration_test/transactions_scroll_test.dart`, profile builds, encrypted file database, own key):

| | Windows | Android emulator |
|---|---|---|
| First rows after opening | 75 ms | 364 ms |
| Income filter applied (only income left) | 35 ms | 107 ms |
| Frames while flinging deep (25 long flings) | 2,093; 1 over 16 ms | 2,113; build p99 7.4 ms, raster avg 13.6 ms |

  Windows scrolls smoothly. On the emulator the app's own work per frame is small (build p99 7.4 ms); the drawing time is the emulator's GPU, the same baseline as the R7 dashboard measurement, so a real mid-range phone is still needed for a verdict.
- `seedLargeLedger` (test support) now shared by the benchmark and the scroll test; benchmark figures unchanged.
- Tests: paging (whole days, more than 500 rows, filters, search, literal `%`/`_`, live updates), screen tests updated for the debounced search and SQL filters.
- Known limitation: an account's own register still loads that account's whole history (its running balances are computed back from the current balance); fine for typical accounts, to be paged when needed.
- Gate: engine 206 + app 422 tests; app coverage 94.2%.

### M3.3 — Dashboard ✅
Verified 2026-11-21.
- **PRD §6 labels:** under "Available to spend", the hero now shows the net-worth equation in reading order:
  - "What you have" (total tracked assets; new);
  - "Owed on cards & loans";
  - "Net worth".

  Phones stack these as rows; wider screens put them side by side. Screen readers read each label with its amount as one unit.
- **Other currencies** are no longer dropped silently. A caption lists them unconverted: "Also held in other currencies (not converted): …". Conversion arrives with multi-currency (M4.4).
- **Fix:** new accounts used the app default (PHP) instead of the base currency chosen in onboarding.
- **Acceptance: parity** (`test/features/dashboard/dashboard_parity_test.dart`).
  - Data: 600 random transactions: expenses (some split), income, refunds, and transfers, including to cards and loans. They span a subcategory, earlier months, future dates, deletions and a USD account.
  - Figures compared: available, assets, owed, net worth, other currencies, the month's income, spending and cash flow, each "Where it went" slice (subcategories rolled up), account cards and the order of recent transactions.
  - Each figure equals an independent reference: raw postings aggregated in Dart (`LedgerAggregator` + `FinancialCalculator`), not SQL.
  - Mutation-checked: switching off the subcategory roll-up makes the test fail.
- **Acceptance: performance** (PRD §7: under 150 ms at 50,000 transactions): the whole dashboard computes in **26–30 ms**, cold, on the host (encrypted in-memory database).
- Goldens regenerated and reviewed: dashboard on phone, at 360 px, dark, desktop and wide desktop, plus the More sheet.
- Tests added: parity; the 50k timing; base currency for new accounts (mutation-checked); the §6 labels, on screen and in the screen-reader walkthrough.
- `integration_test/first_transaction_test.dart` now prints per-step timings. On Windows it passed in 3.9 s and 4.9 s, but two other runs that evening took 87 s and 307 s. In the slow run the app was idle (near-zero CPU), not computing, and the screen was not locked. Cause not found; the step timings are there to catch it next time.
- Gate: engine 206 + app 425 tests; app coverage 94.4%.
- **Open question:** PRD §6 defines an account balance "as of today". Account cards and account pages include future-dated transactions, as before M3.3. With future-dated entries, the cards don't add up to the hero's figures.
- **Not done:** the category breakdown keeps the existing bar and legend; there is no new chart type.

### M3.4a — Budgets: schema v2, engine, data layer ✅
Verified 2026-11-21.
- **Engine** (`BudgetCalculator`, pure Dart):
  - per line: spent in the category and its subcategories, net of refunds; remaining; the share used in whole basis points (no overflow at any amount);
  - status: over only when spent > limit, near the limit from 80 %, otherwise on track;
  - spending in other currencies is reported, not counted;
  - totals per budget;
  - overlapping lines are refused.

  The design system's budget bars and rings now use this rule (`BudgetCalculator.statusOf`), so there is one definition. Visible change: spending exactly the limit now shows "near the limit", not "over". Credit-card usage on wallet cards keeps its percent rule (100 % used = maxed out).
- **Schema v2: the first real migration.** Adds `budgets` and `budget_lines` (indexes, CHECKs, five triggers); it only adds and never rewrites rows. Details in DATABASE_SCHEMA §2–3.
  - Migration tests: Drift's schema check; the upgraded schema SQL equals a fresh install; every v1 row kept byte-for-byte; an encrypted v1 file opened by the app is backed up and then migrated.
  - Mutation check: leaving one trigger out of the step fails three tests.
- **Data layer:**
  - `BudgetRepository` sets a limit (creating the monthly budget in the base currency on first use), changes or removes it (returning the old value, for undo), and revives a removed line.
  - It gives clear errors (invalid limit, invalid category, overlap); triggers enforce the same rules in the database as a backstop.
  - `BudgetRepository.watch`: a live stream of the budget.
  - `BudgetProgressService`: SQL month sums through the engine calculator.
- **Tests:**
  - engine: 14 (subcategory roll-up, refunds, the 80 % / over boundaries, month boundaries including 29 February, other currencies, overlap, overflow);
  - schema: 4 (rules and triggers);
  - migration: 4;
  - data: 10. These include **parity**: SQL budget figures equal the engine reference on 400 random transactions over three months, with refunds, subcategories, deletions and a USD expense.
- `tool/check.ps1` excludes Drift's generated `*.steps.dart` from app coverage, like `*.g.dart`.
- Gate: engine 220 + app 443 tests; engine coverage 99.6%, app coverage 94.5%.
- **First launch after this update:** existing installs (your Windows and emulator data) upgrade to v2 automatically. An encrypted backup is written to `backups/` first.
- **Not kept:** a history of limits. Changing a limit also changes how past months are shown.

### M3.4b — Budgets screen and dashboard section ✅
Verified 2026-11-22.
- **Budgets screen** (replaces the "on the way" placeholder; the R5 prototype layout, now on real data):
  - a month switcher;
  - a summary: ring with the share used, Budgeted / Spent / Left (or Over), and status counts ("1 over · 4 on track");
  - one bar per limited category, sorted by name; spending in other currencies is shown under its bar, not counted;
  - summary and categories side by side from 900 px.
- **Before the budget starts:** earlier months say "No budget for October 2026 · Your budget starts in November 2026." A new user sees "Plan your month" with "Set a limit".
- **Limit sheet:**
  - "Add limit" picks a top-level expense category; categories that already have a limit aren't offered. Then enter the monthly amount.
  - Tapping a category's bar changes or removes its limit.
  - The sheet names the subcategories a limit includes ("Includes Groceries, Dining Out") and says refunds reduce spending.
  - Every save and removal shows a toast with Undo; errors are plain sentences.
  - Limits are set on top-level categories only in the UI; the data layer also supports subcategory limits.
- **Dashboard:** the Budgets card shows this month's limits, most used first (3 on phones, 4 on wider screens). It stays hidden until a limit exists.
- **Live:** figures recompute on every ledger or budget change (tested: a new expense updates its bar at once).
- **Bugs found by the tests and fixed:**
  - editing a limit lost the list of subcategories it includes;
  - Undo used the closed sheet's state and threw.
- **Sample data:** `SeededApp` now sets the sample limits through `BudgetRepository`.
- **Goldens regenerated and reviewed:**
  - Budgets screen on phone (dark) and desktop;
  - dashboards with the Budgets card.
- **Tests:** 7 widget tests (month figures checked against the engine, before-start, add + undo, change + status counts + undo, remove + undo, live update, first limit for a new user), plus an accessibility test for the limit sheet (200 % text, linear and non-linear; tap targets).
- Gate: engine 220 + app 451 tests; app coverage 95.0%.

### M3.4c — Overspend alerts ✅ (M3.4 complete)
Verified 2026-11-22.
- **Engine:** `worsenedBudgetLines(before, after)` returns the lines a change made worse (on track → near the limit, or anything → over). Improvements and unchanged lines are quiet; a line that didn't exist before counts as on track.
- **On save** (expenses and refunds, new or edited): the month's budget is read before and after the save, and the toast says what changed:
  - over (problem tone): "Expense saved. Food is now ₱35.75 over budget.";
  - near the limit (success tone): "Expense saved. Food has used 81% of its budget.".

  Undo is kept. A limit that is already over doesn't warn again. If the budget can't be read, the save goes ahead with the plain toast: alerts never block a save.
- **Dashboard notice** while any limit is over this month: "Food is ₱35.75 over budget this month." or "2 budgets are over this month: Food, Shopping.", with "See budgets". It disappears when the overspend is undone or the limit raised. Reviewed in a one-off render.
- **Tests:**
  - engine: 3 (worsened lines);
  - widget: 5 (over with problem tone and notice, then undo; near the limit; no repeat warning when already over; small and unbudgeted expenses stay plain; two over with "See budgets");
  - unit: 2 for the wording.

  Mutation check: switching the alert off fails 3 tests.
- **Test robustness:** these tests unmount the app before closing its database. Without that, one failing test stalled every later test in the file until the 5-minute limit. The same pattern is used elsewhere; applying it in the shared helpers is a follow-up.
- **Found while testing:** a save's toast covers the bottom of the screen (including the Add screen's Save bar) for about 4 seconds, so a quick second entry can't reach Save until the toast goes. This predates M3.4; recorded under Known issues.
- **No system notifications yet.** They need notification permissions and arrive with reminders (M3.6).
- Gate: engine 223 + app 458 tests; app coverage 95.0%.

### M3.5a — Savings goals: schema v3, engine, entitlement stub, data layer ✅
Verified 2026-11-22.
- **Engine** (`GoalCalculator`):
  - share saved in basis points, and remaining (zero once reached);
  - per month needed to reach a target date: this month to the target month, both included, rounded up so it's never short;
  - overdue when the date has passed unreached; an overdrawn linked account counts as 0 %.
  - `GoalMode` and `GoalStatus` enums.
- **Schema v3** (additive): `savings_goals` and `goal_allocations` with CHECKs, indexes and five triggers.
  - Rules: a linked account must be a live asset account of the profile, in the goal's currency; set-asides only for set-aside goals; a goal's set-aside total never below zero; mode and currency fixed once money is set aside.
  - New v2 → v3 migration test (every v1 and budget row kept byte-for-byte; goal rules active afterwards). The end-to-end test now opens an encrypted v1 file through two steps (backup `pre-v3-from-v1`).
- **Entitlement stub** (`EntitlementService`, FREEMIUM §6): Free tier; reports 3 active goals but doesn't enforce until billing exists (Phase 6). The repository already asks it; enforcement is tested with a strict instance.
- **`GoalRepository`:**
  - a live list of goals with what's saved;
  - create (linked or set-aside), edit (name, target, date, icon), mark done / archive / reactivate (returning the old status for undo);
  - delete and restore with their set-asides;
  - set aside / take back, and undo a set-aside;
  - clear, typed errors.
- **Bug found in my own code before testing, and fixed:** deleting a goal removed its set-asides in one statement. When a set-aside went before a later take-back, the total dipped below zero and the database refused the delete. Take-backs now go first; a mutation check shows the test catches the wrong order.
- **Tests:**
  - engine: 8;
  - schema: 4;
  - migration: 1 new;
  - data: 10 (set-asides and their history, never below zero, undo dependencies, delete/restore, linked goals following a balance live, account rules, edits, status, the stub and the enforced limit).
- Gate: engine 231 + app 475 tests; app coverage 95.0%.
- **First launch after this update:** existing installs upgrade v2 → v3 (or v1 → v3) automatically, after an encrypted backup.

### M3.5b — Savings Goals screen ✅ (M3.5 complete)
Verified 2026-11-22.
- **Goals list** (`/goals`, replaces the placeholder):
  - free-plan counter: "2 of 3 free goals"; when full, "Mark a goal done or archive it to free a slot."; above the limit (possible while it isn't enforced), "4 active goals. The free plan includes 3 active goals. Extra goals keep working for now.";
  - one card per active goal: `GoalRing` (new design-system component, savings colour, percentage inside, a check once reached), saved of target, and where it stands in words, from the engine: "₱4,000.00 a month until June 2027", "Reached", "Target date passed (Oct 31, 2026)" or "₱8,000.00 to go"; then how it saves ("Follows BPI Savings" / "Set aside by hand");
  - one, two or three columns by width; goals marked done and archived listed below.
- **Goal detail** (`/goals/:id`): large ring, details (still to save, target date, needed a month), and:
  - set-aside goals: Set aside / Take back sheets (amount, optional note) and a history, newest first. Taking back more than is set aside is not offered ("Only ₱18,000.00 is set aside."). The sheets say balances don't change;
  - linked goals: explains that progress follows the account, with "Open account";
  - once reached: "You reached your target", with Mark as done;
  - edit (name, target, date; how it saves is fixed), and a menu: Mark as done, Archive, Make active again, Delete.
- **Every change offers undo**: create, edit, set aside, take back, status changes and delete (restoring its set-asides). An undo that can't be done says so instead of failing silently (for example, undoing a set-aside that a later take-back depends on).
- **Create sheet:** name, "Set aside" or "Follow an account" (only accounts you hold money in; the target takes that account's currency), target, optional date.
- **Tests:**
  - widget: 11 (list figures and words, first goal + undo, linked goal with a date, set aside / take back / history / undo, reaching the target, done / archive / reactivate, delete + undo, edit + undo, above the limit, enforced limit refused with a reason, unknown goal);
  - unit: 2 (status wording, ring percentage);
  - goldens: 5 (list phone light, 360 px dark, desktop; detail light and dark), reviewed;
  - accessibility: the list and detail joined the sweep (labelled 48 dp tap targets; 200 % text, linear and non-linear, phone and desktop), plus the new-goal and set-aside sheets at 200 % text.

  Mutation check: allowing a take-back above what is set aside fails the take-back test.
- **Flaky test fixed (from M3.5a):** a data test failed about half the time. Its two set-asides got the same timestamp from the frozen test clock, so "newest first" fell back to random ids. The test clock now moves on between writes. The app is unaffected: real timestamps differ.
- **Not done here:** no goals card on the dashboard (not in the roadmap; can be added later), and no icon picker (goals use the savings icon).
- Gate: engine 231 + app 511 tests; app coverage 95.2%.

### M3.6a — Recurring transactions: schema v4, engine, generation ✅
Verified 2026-11-22.
- **Engine:**
  - `CalendarDate` date arithmetic (`epochDay`, `addDays`, `weekday`, `daysUntil`): pure integers, checked against `DateTime` for every day 1900–2100;
  - `uuidV5` (RFC 9562), checked against reference vectors; uses the official `crypto` package (engine's first dependency, pure Dart);
  - `RecurrenceRule`: the RRULE subset (`FREQ` daily/weekly/monthly/yearly, `INTERVAL`, `BYMONTHDAY`, `BYDAY`), canonical text round trip, strict parsing. The 31st falls on Feb 28 then Mar 31 again (no drift); Feb 29 yearly falls on Feb 28; dates only, so daylight saving cannot skip or repeat a day;
  - `RecurringSchedule` and `RecurringCalculator`: occurrences due from the cursor up to today (at most 100 per run), first due (never fills in the past), reminder day, occurrence id and key.
- **Schema v4** (additive): `recurring_templates` (one line in user terms: expense, income or transfer) and two nullable `transactions` columns with a UNIQUE occurrence key; four triggers. v3 → v4 migration test (every earlier row kept; the new rules active).
- **Design change from the original docs (ADR-030):** no `recurring_template_lines` table, and no "pending" transactions. Balances count every live posting whatever its status, so a pending occurrence would change balances before being confirmed. Templates that don't record automatically keep their next occurrence as due until recorded or skipped.
- **`RecurringRepository`:** live list with account/category names (and whether one was deleted), create, edit, pause/resume, delete, and one undo for all of them (`restore` a snapshot). Templates are validated the way they will be recorded: the engine builds the first occurrence. Free limit 3 active templates via the entitlement stub, reported but not enforced.
- **`RecurringService`:** `generateDue` records due occurrences of automatic templates, one database transaction per template, so one with a deleted category is reported and keeps its due date while the others record. `recordNext` (another amount or date allowed, also early), `skipNext`, `undoRecord` (recording again restores the same row).
- **`LedgerService.recordOccurrence`:** writes under the deterministic id and key; an existing occurrence, live or deleted, is never written again.
- **Tests:**
  - engine: 20 (dates, UUIDv5, rule text, clamping, weekly/daily/yearly, 400 random rules against brute force, calculator);
  - migration: 1 new, plus the v1 data check now requires the new columns to be null;
  - data: 16 (records once and again adds nothing; a stale cursor after a "crash" and two overlapping runs make no duplicates; a deleted occurrence stays deleted; transfers and income; a deleted category; record with another amount, undo and record again; skip; the last occurrence ends a template; edit keeps or restarts the cursor without duplicating a recorded day; pause and resume; delete/restore; the limit stub and enforced limit; database triggers).
- **Mutation checks:** turning off "restore a deleted occurrence when recording again", and writing reference columns on every update (which blocked pausing a template whose category was deleted), each fail a test. Leaving out the re-read inside the generation transaction is not caught: the deterministic ids already prevent duplicates, so that re-read is only defence in depth.
- **Not yet:** app start/resume doesn't run generation yet, and there is no screen (M3.6b). Reminders and notifications are M3.6c.
- Gate: engine 251 + app 531 tests; app coverage 95.3%.
- **First launch after this update:** existing installs upgrade to v4 automatically, after an encrypted backup.

### M3.6b — Recurring screen, generation on start and resume, dashboard "Coming up" ✅
Verified 2026-11-22.
- **Recurring list** (`/recurring`, replaces the placeholder):
  - free-plan counter ("2 of 3 free recurring items"; when full, "Pause or delete one to free a slot."; above the limit, "Extra ones keep working for now"), not enforced;
  - grouped by what each one needs: **Due** (due today or earlier and waiting: Record and Skip right in the row), **Coming up**, **Paused**, **Ended**;
  - each row: icon, name, the schedule in words with the account ("Monthly on the 20th · BPI Savings", "Every 2 weeks on Mon, Sat", "Monthly on the 31st (last day in shorter months)"), when it is next due ("Due Nov 20 · yesterday", "Records Nov 25 · in 4 days" for automatic ones), and the amount. One whose account or category was deleted says "Needs a fix" in the error colour and offers no Record button.
- **Details** (`/recurring/:id`): amount, schedule, next due; Record (or "Record early") and Skip; type, accounts, category, payee, how it records, start and end; the next five dates; what it has recorded (taps through to Transactions); edit, and a menu with Pause / Resume / Delete.
- **Record sheet:** the amount and date can differ for this one (a bill that varies); the next ones keep the template's amount. Dated on the due day, or today when recorded early.
- **Form** (`/recurring/new`, `/recurring/:id/edit`, full screen like the account form): expense / income / transfer, name, amount in the account's currency, category (most used first, the Add screen's picker), accounts, payee, repeats (daily / weekly on chosen days / monthly on a day / yearly, every 1–99), start, optional end, "Record automatically" (off by default: it shows as due and you confirm), note. Shows the schedule in words and the next three dates as you change it. Editing the amount or details keeps the next due date; changing the schedule restarts it from today.
- **Every change offers undo:** add, edit, record, skip, pause, resume and delete. Deleting keeps what it recorded.
- **Generation runs on app start and each time the app comes back to the foreground** (`RecurringRunner`, no OS background jobs). It says what happened: "1 recurring transaction recorded" (See → Transactions), or "Couldn't record Netflix: an account or category was deleted" (Open → Recurring). A failed run changes nothing and logs the error; the next start or resume tries again. **On resume, "today" is refreshed**, so a date change while the app was in the background (overnight) now updates every screen; before, "today" stayed as it was at launch.
- **Dashboard "Coming up"** now has real data: the next occurrence of each active template due within 14 days (overdue ones included, highlighted), next first, at most five; tap one for its details, "See all" for the list. Hidden when nothing is coming up.
- **Small changes elsewhere:** the Add screen's category picker is now shared (`CategoryPicker`); the activity query can filter by recurring template; `UpcomingBill` gained optional fields (the prototype data and its goldens are unchanged).
- **Tests:**
  - widget: 12 (grouped list and counter; record a due one for another amount, undo, record again; skip and undo; a new user adds a weekly transfer, with the missing destination reported first; automatic ones recorded at start; one with a deleted category reports and others still record; resume records what came due meanwhile; details, next dates past February, pause / delete with undo; resume starts from today; record early; edit keeps the next date, with undo; dashboard "Coming up" opens the details);
  - unit: 10 (ordinals, schedule in words for each frequency, next-due wording, grouping and limit, "Coming up" window edge / order / limit / kind / icon, start-up messages).
  - accessibility: the list, details and form joined the sweep (labelled 48 dp tap targets; 200 % text, linear and non-linear, phone and desktop), plus the record sheet at 200 % text. The dashboard walk-through now expects "Coming up" after Budgets (sample recurring items are seeded).

  Mutation checks: not running generation on resume, and not filtering a template's history, each fail a test.
- **Not done here:**
  - an automatic one that is due today when you create it (or edit its schedule) records at the next start or resume, not instantly; until then it shows "Records today" with Record and Skip;
  - no reminder setting yet: reminders and notifications come with M3.6c (stored values are kept when editing);
  - no Recurring goldens yet (planned with M3.6c).
- Gate: engine 251 + app 576 tests; app coverage 94.7%.

### M3.6c — Reminders, reminder setting, Recurring goldens ✅ (M3.6 complete)
Verified 2026-11-22.
- **Reminders as local notifications on Android and Windows** (ADR-031). Each recurring item can remind on the due date, 1, 2 or 3 days before, or a week before, at 9:00 AM. Examples:
  - "PLDT Fibr: ₱1,699.00 will be recorded tomorrow" (automatic);
  - "Rent: ₱8,000.00 due today";
  - "Salary: ₱36,500.00 expected on Mon, Nov 30" (income).

  Tapping one opens that item, whether Centsy was running or not.
- **How they are scheduled:**
  - On every start, resume and change (add, edit, record, skip, pause, delete) the app replans the reminders for the next 35 days (at most 48, nearest first) and hands them to the operating system, which delivers them even with Centsy closed. No background jobs.
  - Each occurrence has a stable notification id, so replanning replaces rather than duplicates.
  - A reminder whose day or time has passed is dropped; the app shows due items itself.
  - The plan logic is a pure engine function (`ReminderPlanner`).
- **Permissions:**
  - Android 13+ asks to allow notifications when you save a recurring item that has a reminder; nothing is asked before that.
  - If notifications are not allowed, the item is still saved and the toast says reminders won't show until notifications are allowed in system settings.
  - Android delivery is inexact (no exact-alarm permission), and the lock screen hides the content.
  - Reminders survive a reboot (the plugin reschedules them).
- **Form and details:** the form has a "Remind me" menu ("Off" by default; a stored value the menu doesn't list stays selectable), and the details screen shows the reminder.
- **Plugin:** `flutter_local_notifications` 22.3.3. Version 23 would need AGP 9.1.1, Gradle 9.3.1 and compileSdk 37; I tried that upgrade and reverted it. The Android build now uses core library desugaring, and the manifest has the two permissions and the plugin's receivers.
- **Fixed along the way (found by the new goldens):**
  - Opening Edit on a recurring item or a transaction before the account list was loaded (for example straight after start) left "Paid from" blank. The saved account was kept, but not shown. Both forms now rebuild that menu once the accounts arrive.
  - The details screen's facts are now consistently right-aligned.
  - "Next dates" no longer says "Yesterday · yesterday".
- **Tests:**
  - engine: 10 (window, on-the-day and passed reminders, a years-overdue daily item without walking the past, end dates, order and cap, ids: stable, FNV-1a reference value, no collisions in 5,000 occurrences);
  - unit: 7 for the wording and plan, and 7 for the notification wrapper against a fake plugin (UTC instants, replacing pending ones, an identical plan not resent, failures swallowed and retried, Android and Windows permission, taps, launch);
  - widget: 8 (planned at start; pausing drops its reminders and undo restores them; setting a reminder asks for permission and is saved and planned; refusal still saves and the toast explains; turning one off asks nothing; an unlisted stored value; a tapped reminder opens its item; a reminder that launched the app opens its item), plus 2 regression tests for the blank account menu;
  - goldens: 6 (list on phone light, 360 dp dark and desktop; details light and dark; the form);
  - on device, Windows: `integration_test/reminders_test.dart` schedules through the real plugin, replans and clears, and checks the operating system's pending list each time.

  Mutation checks: not replanning on change fails 3 tests; ignoring taps fails 1; skipping the permission request fails 2; removing the account-menu fix fails both regression tests.
- **Not verified:**
  - **Android on a device or emulator.** None was available: the APK builds with the plugin, but delivery, the permission prompt and rescheduling after a reboot are untested there (Outstanding tests).
  - On Windows, a toast actually appearing at 9:00 and opening the app from it were not observed: the test schedules days ahead so nothing pops up while it runs.
- **Limits, by design:**
  - Someone who doesn't open Centsy for five weeks stops getting reminders until they do.
  - Reminders follow the time zone the app last saw.
  - There is no global "notifications off" switch yet: that comes with Settings (M3.9).
- Gate: engine 261 + app 605 tests; engine coverage 99.5%, app 94.9%.

### M3.7 — Analytics and the monthly report ✅
Verified 2026-11-22.
- **The Analytics section is real** (it was a placeholder; "Reports" in the phone bar). For any month, with a month switcher:
  - **Summary:** money in, spent and cash flow, then the month in a few sentences: "You kept 50% of what came in", "Average spending ₱588.39 a day" ("so far" while the month is under way), "Spending: ₱3,060.00 less than September (−14%)", "Income: the same as September", and amounts in other currencies (listed, not converted).
  - **Last 6 months:** paired bars of money in and spent; tap a month to open it. Each month is read out with its figures, so the chart is not needed to get them.
  - **Where it went / Where it came from:** top-level categories (subcategories rolled up), largest first, with their share ("37% of spending", adding up to 100 %) and last month ("₱710.00 less than Sep", "none in Oct").
  - A month under way is compared with *all* of the month before, without a percentage ("Spending so far: ₱10,925.25 less than all of October"; category rows show "Oct: ₱3,300.00"), so part of a month is never presented as a drop.
  - Empty states: a new user is shown how to start (leads to Add); an empty past month says "Nothing recorded in October 2026."; a month that hasn't started says so.
  - Desktop: summary and trend on the left, categories on the right (two columns at 900 px).
- **Engine:** `ReportCalculator` builds the report from the engine's `cashFlow`, so the totals are the dashboard's and budgets' by construction (ADR-032). Shares, savings rate and changes are integer basis points; the daily average is rounded half away from zero.
- **App:** `ReportService` (the six months' cash flow, in parallel), `analyticsMonthProvider` (live: re-runs on any ledger change), `AnalyticsViewModel` (names, icons and sentences), `CashFlowChart` (design system), and `MonthSwitcher`, now shared with Budgets (its goldens are unchanged).
- **Tests:**
  - engine: 15 (totals and trend months; a year boundary; a single month; daily average for past, current and future months; other currencies; an empty month; shares adding up to 100 %, refunds larger than spending, ties; savings rate; change; days counted; and the acceptance property: on 50 random ledgers, every report's totals and category sums equal `FinancialCalculator` over the raw postings);
  - app parity (acceptance, "month totals equal engine"): on 400 random transactions (expenses, income, refunds, transfers, a subcategory, a USD account, deletions), every month May–December and every trend month equals the engine over raw postings summed in Dart; categories equal the engine's rolled-up totals; November equals the dashboard's figures;
  - widget: 7 (the sample month; October's totals, sentences, 31-day average and a refund rolled into Food; tapping a month in the chart; a future month; an empty past month; live update after recording; a new user's empty state leading to Add), plus 2 view-model tests for the wording and percentages;
  - goldens: 5 (phone light, 360 dp dark, October on phone, desktop light, desktop dark), on five months of history added for tests (`test/support/sample_history.dart`).
- **Not built (Pro, PRD §5):** year-over-year, custom periods, insights, advanced reports and PDF export. CSV export is M3.8.
- Gate: engine 276 + app 620 tests; engine coverage 99.6%, app 95.0%.

### M3.8a — Backup, restore and CSV export (service layer) ✅
Verified 2026-11-22. Nothing new on screen yet: the screens are M3.8b.
- **Backups** (`BackupService.create`, ADR-033): a `.centsy` file (ZIP: `manifest.json` + `centsy.db`).
  - Before: a full data check; problems stop the backup unless the user chooses to go ahead.
  - The database inside is either encrypted with a passphrase (sqlite3mc ChaCha20-Poly1305, PBKDF2-SHA256 at 600,000 iterations, 8+ characters) or plain SQLite by explicit choice. Never with the device key.
  - The finished file is read back and checked before success is reported.
- **Restore** is checked completely before the current database is touched (`stage`):
  - size limits;
  - manifest (newer backups refused);
  - SHA-256;
  - passphrase;
  - SQLite integrity, version and row counts;
  - migrated forward if older;
  - structure identical to the app's (no extra triggers, tables or views);
  - data check (problems reported, not refused).

  After that, `commit` marks the copy ready. It is swapped in the next time the database opens (`applyPendingRestore`, now called by `databaseProvider`). The replaced file is kept in `backups/` (the newest 3), so a crash leaves the old database or the complete new one.
- **A locked device** (key lost after a system reset) can restore: a new key is saved for the restored copy, and the locked file is kept.
- **CSV export** (`CsvExportService`):
  - one row per money movement: splits are separate rows; transfers are two rows naming the other account;
  - amounts are signed from the account's side and written as plain numbers;
  - a byte order mark for Excel, and protection against spreadsheet formulas (engine `CsvWriter`).
- **Other changes:** `schemaFingerprint` moved from the migration test to `lib/` and is shared by both; `app_info.dart` holds the app version, which is checked against pubspec; `SeededApp.create(into:)`.
- **Dependencies:** `archive` (ZIP) and `crypto` (SHA-256); `crypto` was already transitive.
- **Tests:**
  - engine `CsvWriter`: 6;
  - backup: 19, on real encrypted files:
    - round trips plain and with a passphrase restore the backed-up state exactly, table by table;
    - an encrypted backup contains no readable names;
    - a v1 backup migrates forward;
    - refused before anything changes: not a ZIP, a missing file, no manifest or database, 10 malformed manifests (including SQL in a table name and a path in the file name), newer schema or format, a changed byte, size, counts or table, damaged pages with a matching hash (found a raw `SqliteException` escaping; fixed), an extra trigger, table or view, a dropped trigger, a wrong `user_version`, and an encrypted file whose manifest says plain;
    - data-check problems;
    - a locked device, and a key that cannot be saved;
    - `-wal` moved with the replaced file, and pruning;
  - CSV: 5, the key one being that each account's rows add up to its ledger balance (with a split and a deleted transaction);
  - app version: 1.
- **Measured:** re-keying with 600,000 iterations takes about 0.2 s on the Windows host. Not yet measured on a phone.
- Gate: engine 282 + app 645 tests; engine coverage 99.6%, app 95%.

### M3.8b — Settings → Your data; restore from the start-up error screen ✅
Verified 2026-11-22 on Windows. **M3.8 complete**, except the Android device pass (no device or emulator was available).
- **Your data** (`/settings/data`, linked from the Settings placeholder):
  - *Back up now*: a sheet asks for a passphrase (twice, 8+ characters) or, with the switch off, warns that anyone with the file can read it. The backup is made and read back behind a progress dialog, then the system save dialog opens. If the data check finds problems: Back up anyway, Details (the data check page) or Cancel.
  - *Restore from a backup*: system file dialog → passphrase if needed (a wrong one says so and asks again) → full check → "Replace your data with this backup?" with when it was made and how many accounts and transactions it holds (counts include deleted records, so worded "up to"), and a warning if the backup's data check found problems → the app shows the splash, closes the database, swaps the copy in, reopens and says "Backup restored".
  - *Export transactions*: all, this month, last month, this year or last year; nothing to export says so without opening a dialog.
  - Failures are explained in plain words (`backupFailureMessage`) and always say nothing was changed.
- **Start-up error screen:** "Restore from a backup" for a lost or wrong key or a damaged file, using the same flow. Not offered for a newer database (updating the app is the fix).
- **Plumbing** (ADR-034):
  - `DataFileDialogs` over `file_picker`: SAF on Android (no storage permission; verified in the merged manifest), common dialogs on Windows. A picked backup is copied into the app's folder, with the 1 GiB limit enforced while copying.
  - `DataTransferService`: makes files in the app's folder, hands them to the dialog, removes the working copies.
  - `DatabaseReopening` (splash while the database closes and reopens; the next open waits for the old connection to close) and `appNoticeProvider` (a toast once the app is back).
  - `CsvExportService.transactionsExport` also returns the row count.
  - `showCentsySheet(useRootNavigator:)`: the backup and export sheets open above the shell. Found by the integration test: on a wide window the floating "New transaction" button covered the sheet's Back up button.
  - Android: `kotlin.incremental=false`, because the plugin's Kotlin sources are on another drive than the project.
- **Tests:**
  - `data_transfer_service_test.dart`: 5. Saved backups verify; cancelled or failed backups leave nothing behind; picked copies are cleared; CSV rows are counted and an empty period opens no dialog.
  - `your_data_screen_test.dart`: 11, on real encrypted files with fake dialogs:
    - back up with a passphrase (validation, then the saved file verifies);
    - back up without protection (warning; a cancelled save leaves nothing);
    - data-check problems then Back up anyway;
    - export with rows and an empty period;
    - restore with a wrong then the right passphrase replaces the data (the expense recorded after the backup is gone, the replaced file is kept, the notice is posted);
    - a non-backup file and a cancelled confirmation change nothing;
    - the error screen's restore button (offered or not);
    - wording;
    - export periods (January, leap February).
  - `integration_test/backup_restore_test.dart` (Windows, real app, real 600,000-iteration key derivation): data locked (key gone) → restore from the error screen → dashboard with "Backup restored", a new key saved, the backup's transaction count, the locked file kept → a new backup from Your data.
- **Measured on Windows:** backup with a passphrase 1.1 s, full restore check 0.4 s.
- Android: `flutter build apk --debug` succeeds; not run on a device.
- Gate: engine 282 + app 661 tests; engine coverage 99.6%, app 94.9%.

### M3.9a — Settings: appearance, currency, date format, reminders ✅
Verified 2026-11-22. M3.9 is split: the app lock and privacy screen (PIN/biometrics via `local_auth`, auto-lock, hiding the app in the app switcher) are M3.9b.
- **The Settings section is real** (it was the last placeholder; `PlaceholderPage` is removed). Every change is saved at once, with no Save button:
  - **Appearance:** theme Device / Light / Dark; **Reduce transparency** (glass becomes opaque everywhere, through `GlassScope`).
  - **Money and dates:** **Main currency** from a list, then a confirmation that says nothing is converted (accounts, budgets and goals keep their currency; other currencies stay listed apart). **Date format:** "Nov 21, 2026", "21 Nov 2026" or "2026-11-21", shown as today's date in each.
  - **Notifications:** **Reminders for recurring items** on/off. Off cancels every scheduled reminder; items keep their own setting. Turning it on asks for notification permission and, if blocked, says how to allow it. The recurring form says when reminders are off.
  - **Your data:** Back up, restore and export (M3.8b); Check your data.
  - **Privacy:** what Centsy does not do (no account, ads or analytics) and where data goes. No app lock row until it works (M3.9b).
  - Version, and the design system in debug builds.
- **How (ADR-035):** preferences are rows in `app_settings` (no schema change; the date format has profile scope, the rest device scope); `PreferencesNotifier` reads them once the database is open, and unknown values mean the defaults. `CentsyApp` waits for them at start-up, so the app never opens in the device's theme and then switches, and applies theme and glass. Dates go through `DateStyle.current` (process-wide, set by the notifier); on a change every element is rebuilt once, and the dashboard's cached captions recompute. `ProfileRepository.setBaseCurrency`.
- **Tests:**
  - `preferences_test.dart` (9): every helper in each date style (this year, another year, month-day; Today/Yesterday stay words); defaults; every change saved and read back; scopes; damaged values; the currency change (and an unknown profile is an error).
  - `settings_screen_test.dart` (13), in the running app: sections and current values; dark theme at once and saved, back to Device; saved theme from the start; reduce transparency; day-first dates rewritten on screens already built (Transactions day headers, dashboard Coming up); saved ISO format from the start; currency change after confirming (accounts still PHP) and cancel; reminders off cancels the plan and on restores it (permission asked); saved off schedules nothing; blocked notifications explained; recurring form note; opening Your data and Data check.
  - The date-format test fails without the element rebuild and without the dashboard's watch (both checked).
  - Goldens: Settings phone light, 360 dp dark, desktop light. The first render found two defects, both fixed: two cards had their titles flush against the edge, and "Device" wrapped to "Devic/e" at 360 dp (segment icons dropped).
- Not run on a device: the screen has no platform code (the permission request is M3.6c's, already in use).
- Gate: engine 282 + app 686 tests; app coverage 95.2%.

### M3.9b — App lock and privacy ✅
Verified 2026-11-22. **M3.9 complete; Phase 3 is feature-complete offline** (Android device passes outstanding).
- **Settings → Privacy:**
  - **App lock** on/off. Turning it on asks for a 4 to 8 digit PIN twice. Turning it off, or **Change PIN**, asks for the current PIN first.
  - Once on: **Unlock with fingerprint or face** (Windows: Windows Hello), shown only where the device has it and confirmed once when turned on; **Lock when away**: Immediately (default), after 1, 5 or 15 minutes.
  - **Hide in recent apps** (Android only): blank preview in recent apps, screenshots blocked (`FLAG_SECURE`).
  - The note on what Centsy does not do stays.
- **Lock screen:**
  - **Unlocking:** PIN pad (keyboard digits, Backspace and Enter work too); fingerprint or face offered straight away when on.
  - **Wrong PINs:** after five, a counted-down wait (30 s, 1 min, 5 min, then 15 min); the data is never erased.
  - **Forgot PIN?** The device's screen lock confirms it's you, then you choose a new PIN or turn the lock off. This is offered only if the device had a screen lock when the PIN was set; otherwise the screen says plainly that the way back is clearing Centsy's data and restoring a backup.
  - **What the app does underneath:** it stays as it was (same screen, half-filled forms kept) but is not shown, takes no input or shortcuts, is hidden from screen readers, and Back does nothing. Focus returns to it on unlock.
- **How (ADR-036):**
  - **Storage:** lock settings in platform secure storage (`AppLockStore`), never in the database or backups. The PIN is a salted PBKDF2-HMAC-SHA256 record (120,000 iterations, in an isolate).
  - **Logic:** `AppLockNotifier` holds the rules. Auto-lock counts background time on a monotonic stopwatch, and Centsy's own system dialogs (file pickers, notification permission, biometric prompt) get a 10-minute grace through `whileOwnDialog`.
  - **Gate:** `AppLockGate` sits above the keyboard shortcuts in `MaterialApp.builder`. If the lock settings can't be read, the app stays covered with "Try again".
  - **Android:**
    - `MainActivity` is a `FlutterFragmentActivity` with the `app.centsy/privacy` channel (`com.frnz.centsy/privacy` since M7.6);
    - `USE_BIOMETRIC`;
    - AppCompat DayNight themes (`androidx.appcompat` 1.7.1).
  - **New dependency:** `local_auth` 3.0.2.
- **Tests:**
  - `pin_hash_test.dart` (6): RFC 7914 PBKDF2-HMAC-SHA256 vectors; 4–8 digits only; verify; salted and PIN-free records; the real cost; damaged records.
  - `app_lock_test.dart` (15), covering:
    - off by default; every start locked; only a hash stored;
    - waits that grow and survive restarts, and can't be lengthened by moving the clock back;
    - auto-lock times, and the wall clock ignored;
    - the own-dialog grace;
    - biometrics on/off, cancel and lockout;
    - forgotten PIN (new PIN or lock off), and no recovery without a screen lock;
    - change and turn off;
    - unreadable storage is an error.
  - `app_lock_screen_test.dart` (16), in the running app, covering:
    - off and on; wrong then right PIN; the app kept mounted underneath;
    - keyboard entry, with Ctrl+N ignored while locked;
    - shortcuts working after unlock (fails without the focus restore);
    - the counted-down wait with a disabled pad;
    - biometrics: automatic, cancelled then retried, locked out;
    - re-locking on return with the place kept, and Back swallowed (fails without the guard);
    - Lock when away;
    - all forgot-PIN paths;
    - unreadable settings;
    - dark, desktop and 320 dp layouts.
  - `app_lock_settings_test.dart` (13), covering:
    - turning on (too short, mismatch, success), and backing out;
    - turning off with a wrong then the right PIN;
    - Change PIN, and wrong current PINs counting toward the wait;
    - biometrics confirmed and saved, failure, no row without hardware;
    - Lock when away;
    - Hide in recent apps (applied at once, from the start, hidden where unsupported);
    - file dialogs guarded.
  - Goldens: the lock screen phone light, 360 dp dark and desktop. The Settings goldens were regenerated for the Privacy rows.
  - The first full run found that excluding focus while the lock settings loaded broke autofocus and keyboard shortcuts. Fixed: focus is excluded only while locked, and given back on unlock.
- `flutter build apk --debug` succeeds with the new activity, themes and plugin. **Not run on a device:** BiometricPrompt, Windows Hello, `FLAG_SECURE` and the auto-lock timing on real lifecycle events need a device pass.
- Gate: engine 282 + app 739 tests; app coverage 95.1%.

### M4.1a — Debts: schema v5, engine, data layer ✅
Verified 2026-11-22. Not on screen yet (M4.1b).
- **Schema v5:** `debts` (index `debts_profile`, triggers `debts_account_insert` / `_update`). Additive. Existing loan and receivable accounts stay plain accounts. The planned `original_principal_minor` is dropped: every amount comes from the ledger (ADR-037).
- **Engine:**
  - `DebtDirection` (`owed_to_me` → receivable, `i_owe` → loan).
  - `DebtCollectionDraft`: collecting on a receivable, interest as income (the new FINANCIAL_ENGINE §3 row).
  - `DebtCalculator`: outstanding, share paid, settled, overpaid, days to due, overdue, and `overpayment` for the warning before saving.
- **`DebtRepository`:**
  - `watch`, `find`, `findByAccount`, each giving lent or borrowed, repaid and interest from live postings;
  - `findPayment`, to prefill an edit;
  - `create`, `update`, `delete`.
- **`DebtService`** (each call one database transaction):
  - `create`: the account (named after the person, not spendable), the row and the first transaction, either a transfer through an account or an opening balance for a debt from before Centsy;
  - `addMore`;
  - `recordPayment` and `editPayment`, with optional interest;
  - `update` (renames the account);
  - `setArchived`;
  - `delete`, refused with history.
  - Also new: `AccountRepository.rename`. `AccountRepository.delete` now takes the account's debt with it.
- **Tests:**
  - `debt_calculations_test.dart` (10): partial, rounding, settled, overpaid, due dates, invalid input, overpayment.
  - Journal builder: 2 new §3 rows and 9 validation cases. The property test now also draws collections. Draft references; frozen `DebtDirection` codes.
  - `debt_data_test.dart` (16):
    - every §3 debt row through the service, with balances, types, income/expense and net worth;
    - a debt from before Centsy;
    - lend or borrow more, then settled exactly;
    - overpayment;
    - edit, and editing someone else's transaction refused;
    - deleted and restored payments;
    - a fee is not interest;
    - live updates and profile isolation;
    - update and its validation;
    - archive;
    - delete rules;
    - all-or-nothing creation;
    - payment validation.
  - Schema: 3 debts tests (checks, the receivable/loan pairing, one debt per account ever); the trigger count is now 27.
  - Migration: v4 → v5 keeps every earlier row whole, and the new rules are active.
- Gate: engine 305 + app 763 tests; app coverage 95%.

### M4.1b — Debts on screen ✅
Verified 2026-11-22. **M4.1 complete.**
- **Accounts screen:** a Debts section under the account groups. It shows "Owed to you" and "You owe", each with its total (one amount per currency, overpaid debts counting as nothing owed). Each debt card shows what is still owed, a paid-back bar and its status in words: "Due Dec 31, 2026 (in 40 days)", "Overdue since …", "Paid back" or "Overpaid by …". The accounts of open debts are no longer repeated as wallet cards. Archived debts sit with the archived accounts. With no debts, the section explains them and offers "New debt".
- **Debt page:** `/accounts/<account id>` shows the debt when the account holds one, so links from anywhere (dashboard cards, archived list) land on it (ADR-037).
  - Header: what is still owed (or overpaid), the bar, "₱2,000.00 of ₱5,000.00 paid back", and the status.
  - Actions: Record payment / Record money received; Borrow more / Lend more.
  - When it is paid back (or overpaid), a card offers to archive it.
  - Details: lent or borrowed, paid back, interest paid or received, rate, due date, notes.
  - History: every transaction touching the account, newest first, with what was owed after each (Already owed, Lent/Borrowed, Received/Paid back with interest, Adjusted, Added to / Taken off the debt). Payments open for editing.
  - Menu: Edit, Archive / Unarchive, Delete. Delete with history explains why and offers Archive.
- **New debt** (`/accounts/debts/new`, full screen):
  - direction ("Owed to me" / "I owe");
  - who;
  - how it started: "I lent/borrowed it now" through an account (a transfer), or "Owed from before" (an opening balance, no account changes);
  - amount (in the account's currency);
  - date, yearly rate (typed as a percentage, up to 2 decimals, 0–1000 %), due date, notes.
  
  The new debt's page opens after saving.
- **Edit debt** (`/accounts/debts/<id>/edit`): who (the account is renamed with it), rate, due date, notes. Amounts change only through payments and lending or borrowing more, so the history explains every figure.
- **Payment sheet:**
  - shows what is still owed, with a "Pay it all" button;
  - the account the money was paid from or received into;
  - "Includes interest", with an amount and category (the starter interest categories are picked by default; expense when you owe, income when you are owed);
  - date and note.
  
  Paying more than is owed shows a warning with the excess, and the button says "Record anyway". Editing a payment counts the payment itself as owed. A payment can be deleted. New, edited and deleted payments, and lending or borrowing more, offer undo.
- **Account form:** choosing Loan or Owed to you suggests "Add a debt instead".
- **Lists:** debt transactions are named "Lent", "Borrowed", "Debt payment" and "Debt received" instead of "Transfer". A payment with interest shows all the money that moved, not just the principal. Fixed: a loan repayment with interest showed only the principal.
- **Tests:**
  - `debt_view_model_test.dart` (10): rate parsing and formatting (round trip), status words, list grouping and per-currency totals, history in both directions with running amounts, interest categories, debt labels in the lists.
  - `debt_screens_test.dart` (15): the list, the empty state, new debts both ways (validation, rate error, due date, notes), the account form hint, figures and history, the account page as the debt page, payments with interest and undo, the overpayment warning and "Pay it all", editing and deleting a payment with undo, lend more, edit with rename, archive and unarchive, delete refused with history.
  - Goldens: Accounts with debts (phone light, desktop dark) and the debt page (phone light, 360 dp dark, desktop). The two Accounts prototype goldens were regenerated for the new (empty) Debts section.
  - The seed `test/support/sample_debts.dart`.
- Gate: engine 305 + app 793 tests; app coverage 94.8%. One full gate run before the final one had a single failure that did not repeat; its name was not captured.

### M4.2a — Credit card statements and payment reminders: schema v6, engine, data ✅
Verified 2026-11-22. On screen in M4.2b.
- **Engine: `CardCalculator`** (ADR-038, FINANCIAL_ENGINE §6 `creditCardStatus`):
  - statement dates (last on or before today, next after it);
  - a statement's due date (the first due day after it), and the next due day for cards without a statement;
  - every day clamped to the month's end;
  - `status`: owed, available credit, over the limit, share used, the statement (balance, credited since, left to pay, paid in full), the amount due and its due date, days to due, overdue.
- **Schema v6:** `accounts.due_reminder_days`, nullable, cards only, 0–30 (a column CHECK, added with `ALTER TABLE`). Additive.
- **Data:**
  - `ActivityQueryRepository.cardStatus` reads a card's statement from its live postings: owed at the end of the statement day and credits after it, in one index-only read.
  - `cardStatusesProvider`: every card's status today, live.
  - `AccountRepository.create` / `update` and `AccountService.create` take `dueReminderDays`, refused on other accounts and outside 0–30.
- **Reminders:**
  - `cardRemindersFor`: one reminder per card with a reminder set and something due, at 9:00, `dueReminderDays` before the due date. It says what is due: "₱8,800.00 statement balance due tomorrow", "₱5,600.00 left to pay, due on Wed, Nov 25", or "₱4,500.00 owed, due today".
  - The runner plans card and recurring reminders together and replans on any card or ledger change.
  - Payloads `card:<id>` open the card (`reminderLocation`). Recurring payloads are unchanged.
  - `ReminderNotification.templateId` is now `payload`.
  - Settings: "Reminders for recurring items and card payments"; the Android channel is now "Reminders".
- **Tidy-up:** `nextDueDate` (app) is replaced by `CardCalculator.nextDueOn`, with the same rules; its tests moved to the engine.
- **Tests:**
  - Engine `card_calculations_test.dart` (23): month ends 28/29/30/31 and leap years for statement and due dates; partly paid, paid in full, a refund after paying, credit balances, overdue, no statement, over the limit, bad input.
  - App `card_status_test.dart` (7): statements read from a real ledger, including a purchase on the statement day, a deleted payment, a refund and a purchase after the statement. Purchase + payment is one expense, and the payment is a `card_payment` (R-02). Also: month-end statement day, no statement yet, and the reminder setting's rules.
  - App `card_reminders_test.dart` (7): wording, which cards get one, the 9:00 cut-off, ids and payloads, and in the running app: planned at start, replanned when turned off, a tap opens the card.
  - Migration v5 → v6.
  - The Settings goldens were regenerated for the new switch wording.
- Gate: engine 328 + app 811 tests (2 skipped, as before); engine coverage 99.6%, app coverage 94.9%. All checks passed.

### M4.2b — Credit cards on screen ✅
Verified 2026-11-22. **M4.2 complete.**
- **Card page** (`/accounts/<card id>`), in the tinted header under "Amount owed":
  - **Credit:** the used bar, "Available credit" (in the error colour when negative) and "Credit limit"; "Over the limit by ₱…" when over.
  - **Statement:** "Statement balance" and "Left to pay" (error colour when overdue).
  - **Payment line:** "Payment due Nov 25 (in 4 days)", "Paid in full", "Nothing to pay" or "Payment overdue: was due Nov 25". It is statement-aware; a card without a statement shows the next due day, as before.
  - **Caption:** "Statement of Nov 5 · next on Dec 5", or "First statement on Dec 5".
  - Shown for every card with a statement or a limit; figures come from `cardStatusesProvider`.
- **Pay** (any liability, previously a prototype notice) opens Add as a transfer to the account (`payIntoLocation`: `/add?kind=transfer&to=…&amount=…&currency=…`). For a card, what is due is filled in. Saving records a card payment, and the page updates to "Paid in full". The asset accounts' **Transfer** button is still a prototype notice: Add can't preselect the "From" account yet.
- **Account form** (cards, new and edit):
  - "Statement day (optional)", with what it is for, and "Payment due day (optional)". Both offer "None", and days 29–31 say "(or the last day)".
  - "Payment reminder" (Off, on the due date, 1, 2, 3 or 7 days before), enabled once there is a due day. Clearing the due day turns the reminder off.
  - The line under it says what will happen, including when reminders are off in Settings.
  - Setting a new reminder asks for notification permission (Android 13+). If it is refused, the save toast says how to allow it.
- `card_view_model.dart`: `cardPaymentText`, `cardStatementCaption`, `cardPayAmount`.
- **Tests:**
  - `card_screens_test.dart` (9): the wording rules, the pay location (including bad query values), the card page's figures, Pay → a saved card payment → "Paid in full", editing the statement day and reminder (permission asked once), a new card with all three, and clearing the due day.
  - Goldens `cards_golden_test.dart` (4): card page on a phone (light), 360 dp (dark) and desktop, and the card form.
  - Seed `test/support/sample_cards.dart`: Metrobank Visa, ₱8,800 statement, ₱5,800 left, due Nov 25.
- Gate: engine 328 + app 823 tests (2 skipped, as before); engine coverage 99.6%, app coverage 95.0%. All checks passed. The dashboard benchmark (PRD §7, 150 ms) failed twice inside the parallel run (164 ms, 159 ms; 91–95 ms alone), so timed tests are now tagged `benchmark` and the gate runs them alone afterwards, with the same limit (49 ms there). See TESTING_STRATEGY §8.

### M4.3a — Reconciliation: schema v7, engine, data layer ✅
Verified 2026-11-23. On screen in M4.3b (below).
- **Engine:** `ReconciliationStatus` and `ReconciliationProgress` (cleared balance = reconciled + cleared on or before the statement; difference; balanced; the ledger balance on the statement date), ADR-039.
- **Schema v7** (additive, backed up first):
  - a `reconciliations` table (account, statement date and balance, status, completed time), at most one in progress per account;
  - `ledger_entries.reconciliation_id`, set exactly when a posting is `reconciled`;
  - five triggers: a reconciled posting names a live, completed reconciliation of its account dated on or after it, and that reconciliation cannot reopen, move or go away until its postings are cleared again.
- **Data:**
  - `LedgerRepository`: `setCleared`, `markReconciled`, `unmarkReconciled`, `clearTransactionOn`, `reconciliationsOf`. Each bumps the transactions' version for sync. `replace` now refuses reconciled postings too, and keeps a posting `cleared` when the same account keeps the same amount (the old tech-debt item "edits reset to uncleared").
  - `ReconciliationRepository`: rows, the items to tick off (not reconciled, live, on or before the statement, display amounts) and the progress sums in one read.
  - `ReconciliationService`: `start`, `updateStatement`, `items`, `progress`, `setCleared`, `complete` (refused with a difference unless `adjust`: an adjustment on the statement date, reconciled with the rest), `cancel` (keeps the ticks), `undo`, and `editReconciled` / `deleteReconciled` for the confirmed unlock. Statements cannot be in the future or before the last completed one.
  - Deleting an unused account removes its reconciliations. Providers: `reconciliationRepositoryProvider`, `reconciliationServiceProvider`.
- **Tests:**
  - Engine `reconciliation_calculations_test.dart` (5).
  - App `reconciliation_service_test.dart` (19): starting rules, items and progress, completing balanced, a difference refused and then adjusted, a credit card's signs, cleared entries after the statement, the next statement starting from the reconciled balance, ticking only the account's postings, cancel, undo (latest reopens; older or with one open is removed), unlocking edits and deletes (same amount stays cleared, a changed one does not, restore comes back cleared), ordinary edits keeping cleared flags, account deletion. Two mutations checked (edits dropping cleared flags; reconciling past the statement date): both caught.
  - Schema `reconciliations (v7)` group (6), the clear statuses check now with a reconciliation, the trigger count (32), migration v6 → v7 (cleared flags kept).
  - The ledger's lock test now reconciles through the service and checks the repository refuses too.
- **Docs:** the schema workflow in DATABASE_SCHEMA now gives `schema generate` its `--data-classes --companions` flags. Without them, the older generated test schemas are rewritten.
- Gate: engine 333 + app 855 tests (2 skipped, as before); engine coverage 99.6%, app coverage 95.0%; dashboard benchmark 50 ms alone. All checks passed.

### M4.3b — Reconciliation on screen ✅
Verified 2026-11-23. **M4.3 complete.**
- **Account page:** **Reconcile** (previously a prototype notice) opens `/accounts/<id>/reconcile`. It reads "Continue reconciling" while one is in progress. A caption under the actions says "Reconciling to the statement of …" or "Last reconciled: statement of …". Debt accounts show their debt page, as before, without it.
- **Reconcile page** (`reconcile_screen.dart`, a working page above the shell):
  - **No reconciliation in progress:** what reconciling is, the last one with **Undo** (confirmed; reopens it), and the statement form. The date is picked between the last statement and today; the balance is typed positive, with a switch for an overdrawn account or a card in credit. **Start** saves it.
  - **In progress:** the statement figures (statement balance, ticked total, difference in the error colour until zero), the difference in words, "3 of 12 ticked" (and what was reconciled before), **Edit** for the statement (sheet), and **Finish**. Beside them on wide windows (below on phones): the transactions up to the statement date, oldest first, with checkboxes, **Tick all** / **Untick all**. Ticks show at once and are written through `setCleared`.
  - **Finish:** matched → reconciled. With a difference, it asks first ("Finish with an adjustment?", naming the amount and date, and suggesting a check for missing or duplicate transactions), then records the adjustment and reconciles. The toast's **Undo** undoes the reconciliation and deletes the adjustment. Back on the account page.
  - **Stop reconciling** (menu, confirmed) cancels; the ticks stay.
- **Reconciled transactions:** deleting from the transaction details, saving the editor, and editing or deleting a debt payment ask first ("This transaction is reconciled … reopens that reconciliation"). They then go through `ReconciliationService`. New `unlockThen` runs another service's change (the debt payment edit) after unlocking, in one database transaction; if the change fails, nothing is unlocked.
- **Data:** `ReconciliationRepository.watchAccount` (live rows). Providers in `reconcile_providers.dart`: `accountReconciliationProvider` (in progress and last) and `reconcileViewProvider` (the page, live with ticks through the account balances). Rules in `reconcile_view_model.dart`.
- **Tests:**
  - `reconcile_view_model_test.dart` (8): every refusal message, caption and button, below-zero balances, item names and captions, the difference in words for accounts and cards, ticked count, the adjustment message.
  - `reconcile_screens_test.dart` (7): start → tick all → finish (locked, caption); a difference declined, then adjusted, then undone; stop keeps ticks; correcting the statement (negative); undoing the last one; deleting and editing a reconciled transaction (cancel, then confirm).
  - `debt_screens_test.dart`: a reconciled payment edited and deleted after asking. `reconciliation_service_test.dart`: `unlockThen` rolls back on failure.
  - Goldens `reconcile_golden_test.dart` (3): the statement form (phone, light), in progress on a phone (dark) and on desktop. The prototype toast golden now uses the Transfer notice (the last prototype notice), run last in its file: drawing "Transfer" before the Add golden shifted its glyphs by a few pixels.
- Gate: engine 333 + app 875 tests (2 skipped, as before); engine coverage 99.6%, app coverage 94.8% (was 95.0%: the new screens' error paths, such as failed writes, are not driven by tests); dashboard benchmark 52 ms alone. All checks passed.
- **Not done:** the account register does not show which transactions are cleared or reconciled (the Activity model doesn't carry clear status yet).

### M4.4a — Multi-currency: schema v8, exact rates, dated lookup, converted dashboard ✅
Verified 2026-11-23. On screen in M4.4b (next). ADR-040.
- **Engine:**
  - `ExchangeRate` is now an exact `BigInt` fraction: `inverse` (exact), `implied(from, to)` (the rate an exchange used, 6 decimals, half away from zero), value equality, and one spelling of its text (`"058.10"` → `"58.1"`).
  - `RateBook` / `DatedRate`: the most recent rate on or before a day, in either direction (the more recent wins; the direct one on a tie), never a later one, never 1:1; `on(day)` is a `RateProvider`.
  - `ConvertedTotal` adds `known` (base part plus what converts) and `unconverted` (the rest, by currency code).
- **Schema v8** (additive, backed up first): `exchange_rates` (pair, rate text with a one-spelling CHECK, day, source `manual`), one live rate per pair and day (partial unique index). The DATABASE_SCHEMA history now also lists v7.
- **Data:**
  - `ExchangeRateRepository`: `watch`, `all`, `book`, `save` (refuses future days; replaces that day's rate for the pair in either direction; an inverted rate is stored as written), `delete` (soft).
  - `CurrencyExchangeService.record`: an `fx` transaction and, if asked, its implied rate as of its date, in one database transaction (none for a future-dated exchange).
  - Providers: `exchangeRateRepositoryProvider`, `currencyExchangeServiceProvider`, `exchangeRatesProvider`, `rateBookProvider`.
  - **Dashboard:** every figure converts at today's rates. Its "Also held in other currencies (not converted)" caption now lists only amounts without a rate. Before, other currencies were left out of income, spending and the category breakdown without a word; with a rate they now count.
- **Tests:**
  - Engine: `rate_book_test.dart` (7); FX tests for inverse, equality, implied rates and one spelling; partial conversion.
  - App: `exchange_rate_repository_test.dart` (10, including a random check that every rate the engine accepts passes the table CHECK); `currency_exchange_service_test.dart` (6); schema group `exchange rates (v8)` (3); migration v7 → v8; dashboard conversion with and without a rate.
- Gate: engine 347 + app 903 tests (2 skipped, as before); engine coverage 99.5%, app coverage 94.8%; dashboard benchmark 53 ms alone. All checks passed.
- **Not done (M4.4b):**
  - choosing an account's currency in the form (it still uses the base currency);
  - a screen to see, add and delete rates;
  - recording an exchange, with "keep this rate", in Add (cross-currency transfers are still refused there);
  - converting in the monthly report.

  Budgets keep counting their own currency only (ADR-040).

### M4.4b — Multi-currency on screen ✅
Verified 2026-11-23. ADR-040 ("On screen"). **M4.4 complete.**
- **Account form:** a Currency menu for new accounts (the main currency by default). Typed amounts are cleared when it changes, never reinterpreted; it is fixed once created.
- **Add:**
  - A transfer between accounts in different currencies becomes a currency exchange: "Amount sent", "Amount received", the rate it makes, and **Keep this rate** (on by default; turned off and explained for an exchange dated after today).
  - Saved through `CurrencyExchangeService`; undo removes the exchange and its rate.
  - An exchange has no payee field (`FxTransferDraft` carries none); the note is kept.
  - Editing a transfer into another currency is refused with an explanation. Exchanges are not editable, like card payments.
  - Listed as "Currency exchange" (`listItemOf`).
- **Exchange rates screen** (`/settings/rates`, from Settings → Money and dates):
  - Rates grouped by pair, either direction (`rateGroupsOf`), newest first, the first "In use since …".
  - An add sheet: from and to currency (defaults: a currency an account holds, in the main currency), the rate, and the day (today or earlier).
  - Delete with undo.
  - `rateLabel` writes a rate as "1 USD = 58.125 PHP".
- **Fixed (bugs from before this milestone):**
  - The Accounts screen's group totals were added in PHP, so they crashed with an account in another currency, and for any profile whose main currency isn't PHP. They now convert at today's rates and name what has no rate.
  - `spentOn` (the Transactions day headers) had the same fault. It now gives a total per currency.
- **Wording:** the main-currency dialog in Settings and the dashboard caption say that other currencies count once a rate is added.
- **Tests:**
  - `multi_currency_screens_test.dart` (15): a USD account from the form; an exchange with its rate kept, without it, and missing the amount received; a same-currency transfer unchanged; the rates screen empty, adding (with a bad rate refused), the same currency refused, delete and undo; the Settings link; Accounts totals before and after a rate; a day spent in two currencies; `rateGroupsOf`; `rateLabel`.
  - `account_screens_test.dart` finds the opening balance by its amount input (the currency menu adds a text field). `prototype_screens_test.dart`: `spentOn` returns a list. `settings_screen_test.dart`: the new dialog text.
- Goldens: the three Settings goldens regenerated (the new "Exchange rates" row; nothing else moved).
- Gate: engine 347 + app 916 tests (2 skipped, as before); engine coverage 99.5%, app coverage 94.8%; dashboard benchmark 53 ms alone. All checks passed.
- **Not done:**
  - the monthly report doesn't convert (other currencies listed, as before);
  - budgets count their own currency only;
  - exchanges can't be edited (delete and record again).

### M4.5a — Reports over any period (services) ✅
Verified 2026-11-23. ADR-041. The screen follows in M4.5b.
- **Engine (`period_report.dart`):**
  - `ReportPlan.of(period, today)`: the counted part, the period before (whole months step back by months, other ranges by their length in days), the same dates last year (a month end stays a month end), the chart's pieces (`ReportGrouping`: day ≤ 31 days, month ≤ 24 months, year beyond) and each piece a year earlier. While under way, comparisons cover only as much as has passed.
  - `PeriodReportCalculator.build`: `PeriodReport` with the whole period (`current`), the part so far (`soFar`), `previous`, `lastYear`, `buckets` (each with last year), categories (`CategoryChange`: whole period, so far, previous, last year, share), daily average over the days passed, savings rate, and what has no rate.
  - `CurrencyTotals.convertedInto` and `CashFlow.convertedInto`: the converted figure in the base currency, unconverted parts kept. `ReportCalculator.rateDate`: a period's last day, or today while that is ahead.
  - `ReportCalculator.monthly` takes optional `rates`: each trend month converts at its own last day.
- **App:**
  - `FinancialSummaryService.cashFlows`: one read per span, categories read once.
  - `ReportService.period`; `ReportService.monthly` reads through `cashFlows` and takes rates.
  - `periodReportProvider` (family by `DatePeriod`); `analyticsMonthProvider` now passes the rate book, so **the monthly report converts** (the screen's "other currency, not in these totals" note now appears only for currencies without a rate).
  - `Feature.advancedReports` (Pro), `EntitlementService.allows` and `isPro`; not enforced, like the other limits.
- **Tests:**
  - Engine `period_report_test.dart` (15): the plan's dates for a month under way, a past month, month ends and leap years, a year, a quarter, a custom range over and under way, a period not started, long ranges by year, invariants over 2,000 random periods; the report's figures, categories and chart; before it starts; conversion at each figure's last day and without rates; mismatched flows refused; value semantics; `convertedInto`. `report_calculations_test.dart`: the monthly report with rates.
  - App `period_report_data_test.dart` (3 + 1 benchmark): every figure of seven periods (current, so far, previous, last year, each chart piece, categories) equals the engine over raw postings on random data, and November as a period equals the monthly report and the dashboard; conversion before and after saving rates (live), last year converting only once an older rate exists; the entitlement. Benchmark: a year report at 50,000 transactions, 87 ms cold in the gate.
- Gate: engine 363 + app 919 tests (2 skipped, as before); engine coverage 99.5%, app coverage 94.8%; benchmarks alone: dashboard 55 ms, year report 87 ms (181 ms when first run with other work). All checks passed.
- ~~**Not done (M4.5b):** the Analytics screen.~~ Done in M4.5b.

### M4.5b — Year and custom reports on screen ✅
Verified 2026-11-23. ADR-041 (On screen).
- **Screen (`analytics_screen.dart`):**
  - A Month / Year / Custom selector. Month is the M3.7 report, unchanged.
  - Year steps through years (`YearSwitcher`). Custom opens the date range picker and starts on the last three whole months (`defaultCustomPeriod`).
  - Year and Custom show a summary with comparisons in words, `ComparisonChart` (spent or money in, last year beside each piece; tapping a month opens the monthly report, tapping a year opens it), and categories with their change from last year.
  - The PRO badge with "Open to everyone until Pro is available"; `_ProLockedCard` replaces them when `allows(advancedReports)` is false.
  - Shared pieces were pulled out so Month and the period views look the same: `_ReportLayout`, `_CategoryRow`, `_NetRow`, `_Fact`.
- **View model (`period_report_view_model.dart`):**
  - `PeriodReportViewModel`: `comparisons` (last year, then the period before unless it is last year; an empty comparison period is said once), savings and daily average sentences, chart bars.
  - `periodCategoryCaption`, `periodLabel` (in the user's date style), `bucketLabel`, `defaultCustomPeriod`, `ReportRange`.
  - `analyticsPeriodProvider` (family by `DatePeriod`).
- **Design system:** `ComparisonChart` (neutral `textSecondary` bar for last year; labels thin out, every piece keeps its spoken label).
- **Tests:**
  - `period_report_view_model_test.dart` (14): labels in three date styles, comparisons under way, over, not started and empty, captions, bars.
  - `analytics_period_screen_test.dart` (9): Year and Custom on the sample data; last year with data (like for like, then whole years); the chart's spoken bars, the measure switch and opening a month; typed dates and cancelling the picker; the locked card with Month kept; the wide layout.
  - Goldens: 4 new (Year phone light and desktop dark, Custom phone 360 dark, a month by day). The 5 existing Analytics goldens were regenerated for the selector; nothing else moved.
- Gate: engine 363 + app 946 tests (2 skipped, as before); engine coverage 99.5%, app coverage 94.9%; benchmarks: dashboard 53 ms, year report 85 ms. All checks passed.
- **Not done:**
  - Custom dates are not remembered after leaving Analytics; they return to the last three months.
  - The chart shows one measure at a time.
  - Categories compare with last year only (the summary carries the period before).

### M4.6a — Attachments: schema v9, data layer ✅
Verified 2026-11-23. ADR-042. On screen in M4.6b.
- **Schema v9** (additive; the usual pre-migration backup):
  - `attachments`: name, type, size, SHA-256, `remote_key` and `upload_state` for Phase 5.
  - `attachment_contents`: the bytes as a BLOB.
  - CHECKs: a name, never a path; six types; 1 B – 10 MiB; lowercase hex hash; `local` only.
  - Triggers: added to a live transaction of the same profile; content fixed once added (only the name changes); bytes exactly the described size, for a live attachment, written once.
- **Where the files are:** inside the encrypted database, not in files on disk as first designed (DATABASE_SCHEMA's `local_path`, SECURITY_REQUIREMENTS §4's `attachments/` folder). So they are encrypted at rest, carried by backups with nothing new, and written in one transaction with their description.
- **Data:**
  - `AttachmentType`: reads the type from the bytes (JPEG, PNG, WebP, GIF, HEIC, PDF).
  - `cleanAttachmentName`: the last part of a path, no control characters, at most 120 characters with the extension kept.
  - `AttachmentRepository`:
    - `add` (limits: 10 MiB, 10 per transaction; live transactions only);
    - `watchFor` and `watchCounts` (they never read the bytes);
    - `read` (checks size and SHA-256);
    - `rename`;
    - `remove` (deletes the bytes; the description stays marked deleted, for sync);
    - `purgeDeleted` (the files of transactions deleted more than 30 days ago).
  - `attachmentRepositoryProvider`.
  - The data check gains `attachmentWithoutContent` and `orphanAttachmentContent`, with labels on the data check screen.
- **Tests:**
  - `attachment_repository_test.dart` (19): types, names, adding and every refusal, limits at the boundary, listing and counts, streams, rename, remove, undo after deleting a transaction, the 30-day purge (not a millisecond early), damaged bytes, the data check, and random files read back exactly.
  - Schema group `attachments (v9)` (4).
  - Migration v8 → v9, keeping every earlier row including rates.
  - A passphrase backup with an attachment: the body is unreadable inside, and it comes back intact after a restore.
  - The schema trigger count (36), and the "newer than the app" backup test now uses latest + 1.
- Gate: engine 363 + app 979 tests (2 skipped, as before); engine coverage 99.5%, app coverage 94.9%; benchmarks alone: dashboard 54 ms, year report 87 ms. All checks passed.
- **Left for M4.6b (done there):**
  - the screen: attaching from the transaction editor and details (photo or file picker; camera if the picker offers it), viewing photos, opening or saving PDFs, rename, remove with a confirmation, and a mark on rows that have files;
  - calling `purgeDeleted` at start-up (there is nothing to purge until files can be added).
- **Not planned:** shrinking large photos (they are refused above 10 MiB instead); attachments in the CSV export.

### M4.6b — Attachments on screen ✅
Verified 2026-11-23. ADR-042 (addendum "On screen"). **M4.6 is complete.**
- **Details** (pane and phone sheet): a **Files** section lists each file (photo or PDF, size). Tap opens it; the menu renames, saves a copy or removes (asks first). **Attach a photo or PDF** opens the system file dialog; it turns into "Up to 10 files" when full.
- **Editor:** a new transaction (expense, income, transfer, exchange, refund) keeps picked files in memory and attaches them right after it is saved. A file that fails doesn't undo the save: the toast says how many couldn't be attached. An edited transaction shows the same Files section, saved at once.
- **Viewer** (full screen): photos zoomable; PDFs, and photos this device can't decode (HEIC without a system decoder), show what they are and **Save a copy**. A damaged file shows why, with a retry.
- **Picking:** `AttachmentFilePicker` (`file_picker`; Android system picker, Windows open dialog), wrapped so returning from it doesn't lock the app. Bytes are read into memory only, and refused above 10 MiB before being read in full. Each file is checked when picked with `AttachmentRepository.checkFile`, the rules `add` uses. A name that cleans to nothing becomes "Attachment.<ext>".
- **Saving a copy:** the system save dialog (`guardedFileDialogsProvider`, now also used by backups), with the right extension added when the name lacks one.
- **Lists:** Transactions rows (phone and wide table) show a paperclip ("Has files") from `watchCounts`; `TransactionTile` and `TransactionRow` gained `hasFiles`.
- **Start-up:** `purgeDeleted` runs once per start in the background (RecurringRunner); failures are logged and retried next start.
- **Tests:** `attachments_screen_test.dart` (23): labels and copy names; `checkFile`; attach, cancel, every refusal, the 10-file limit; rename (and blank refused); remove (Cancel keeps it); save a copy (and cancelled); the viewer for a PDF, a photo, rename, remove and damaged bytes; a new expense attaching only after saving; the editor of a saved transaction; the start-up purge.
- Gate: engine 363 + app 1002 tests (2 skipped, as before); engine coverage 99.5%, app coverage 94.8%; benchmarks alone: dashboard 55 ms, year report 83 ms. All checks passed.
- Goldens: 4 regenerated, showing only the new attach button (Add, three images) and the Files section in the desktop details pane.
- **Not done:**
  - Taking a photo with the camera from inside Centsy. The Android picker offers recent photos, but there is no capture button. It needs `image_picker` and the camera permission; ask before adding.
  - PDFs are not shown in the app (Save a copy, then open elsewhere). There is no "open in another app" without saving first.
  - The toast for a file that fails to attach after a save is not covered by a widget test (no failure can be arranged through the screen; `add`'s refusals are covered in the repository tests).
  - Account registers and the dashboard's recent list don't show the paperclip (only Transactions does).
  - Not tried on a device: the Android picker with HEIC and PDFs, and the Windows dialogs.

### Phase 5 — Optional Accounts & Cloud ✅

### M5.1a — Sign-in, as code ✅
Decided with the product owner (2026-11-27): a local Supabase for now (a hosted project later), emailed codes only (Google later), privacy wording drafted from the docs for review in M5.1b. Recorded in ADR-043.
- **`lib/features/auth/`:**
  - `AuthService` (interface), `SignedInAccount`, `AuthProblem` / `AuthFailure`, `normalizeEmail`, `normalizeCode`.
  - `GoTrueAuthService` on `gotrue` 2.27.3: send a code, verify it, `restore` (secure storage only, no network), `accessToken` (refreshes only when asked or about to expire; parallel calls share one refresh), `signOut` (clears the device first, then revokes on the server).
  - `SecureSessionStore` (user id, email, refresh token; never the access token) and `MemorySessionStore`.
  - `BackendConfig` from `--dart-define` (`https` only; local `http` only in debug and profile builds).
  - Providers: `backendConfigProvider`, `sessionStoreProvider`, `authServiceProvider` (null without a backend), `signedInAccountProvider`.
- **Local backend:** `supabase/config.jsonc` (Supabase CLI 3.4 via `npx`, Docker): Postgres, Auth, gateway, Mailpit. Realtime, Storage, Edge Functions, Studio and analytics are off. The `supabase/templates/sign_in_code.html` email carries the code, never a link.
- **Tests:**
  - `gotrue_auth_service_test.dart` (22) against a stand-in server: request bodies and headers, every error mapping, verify, restore, refresh with rotation and de-duplication, refusal signs out while offline, rate limiting and server failures keep the sign-in, sign-out online and offline.
  - `auth_basics_test.dart` (15): config parsing, email and code rules, models, the secure store, providers with and without a backend.
  - `test/cloud/auth_live_test.dart` (tag `cloud`, excluded from the gate): passed against the local Supabase on 2026-11-27.
- Gate: engine 363 + app 1041 tests (2 skipped, as before; the `cloud` test is excluded); engine coverage 99.5%, app coverage 94.9%; benchmarks alone: dashboard 97 ms, year report 178 ms (both under their limits). All checks passed.
- **Not done (by design or later):**
  - No screen yet, and no Android `INTERNET` permission in the main manifest (both M5.1b). No signed-in state links or uploads data (M5.5).
  - Sign-out revokes on the server only when the session was used since the app started. Otherwise the refresh token is just deleted from the device and expires on the server by itself.
  - No hosted Supabase project; production SMTP, rate limits and templates are set when one is created.

### M5.1b — Sign-in on screen ✅
- **Settings → Account** (`lib/features/auth/presentation/account_screen.dart`, route `/settings/account`): privacy notice → email → code; signed-in state; sign-out with a confirmation (local data untouched, ACCOUNT_AND_AUTHENTICATION §5 as it applies before sync). A build without a backend shows a one-line page if the address is reached, and Settings hides the way there.
- **Privacy notice** (`privacy_notice.dart`): shown before every sign-in, not only the first (no stored consent flag to keep in step). Drafted from ACCOUNT_AND_AUTHENTICATION and SECURITY_REQUIREMENTS; **approved by the product owner (2026-11-27, with the sync point).**
- **Settings:** an Account section at the top when there is a backend; the privacy text adapts.
- **Android:** `INTERNET` in the main manifest; `src/debug/res/xml/network_security_config.xml` allows cleartext to `10.0.2.2`, `localhost` and `127.0.0.1` in debug builds only.
- **Tests:** `account_screen_test.dart` (13) against `test/support/fake_auth_service.dart`: notice first, address checked before going online, sign-in with a spaced code, wrong code, short code, offline and rate-limit messages, new code and change of address, one tap one code, signed-in page and confirmed sign-out, no-backend page, the Settings section with and without a backend. `appOverrides` takes an `auth` service.
- Gate: engine 363 + app 1054 tests (2 skipped, as before; the `cloud` test is excluded); engine coverage 99.5%, app coverage 94.9%; benchmarks alone: dashboard 52 ms, year report 82 ms. All checks passed.
- **Not done:**
  - The privacy wording is approved (2026-11-27); before a public release it still needs a contact address for data requests. The notice says what is true now (sync was added in M5.3b, cloud backup in M5.6b, account deletion in M5.7).
  - No wait between "Send a new code" taps on the device; the server's rate limit answers with "Too many tries".
  - Not tried by hand against the local Supabase from the running app (the live test covers the same calls); not tried on the emulator.
  - The `INTERNET` permission is present in every Android build, including those without a backend (they still make no connections).

### M5.2 — Sync server ✅
- **Choices (product owner, ADR-044):** one table of JSON records instead of typed mirror tables; Postgres functions through the RPC endpoint instead of Edge Functions. CLOUD_SYNC_ARCHITECTURE §1, §3, §6, §7 and §10 are updated to match.
- **Migration** `supabase/migrations/20261127000000_sync_server.sql`: schema `centsy_sync` (not served by the API, nothing granted to `anon`/`authenticated`, RLS on with owner-only read policies) with `records`, `user_state` and `processed_changes`; `public.sync_push(device_id, schema_version, changes)` and `public.sync_pull(since, page_size)` (`SECURITY DEFINER`, empty `search_path`, signed-in users only); `centsy_sync.prune()` scheduled daily with pg_cron.
- **Rules:** per-user versions handed out under a row lock (in order, never skipped by a pull); conflicts return the server copy; retries answer `duplicate` with the first answer; every invalid change is `rejected` with a reason code; transactions must satisfy L1 per currency in whole minor units (numeric sums, no floats); deletes drop the payload and keep a tombstone for 180 days; a pull behind pruned tombstones or ahead of the server answers `resync_required`; deleting the auth user deletes everything synced.
- **Tests:** `supabase/tests/sync_server_test.sql` (pgTAP, 74 checks, `npx supabase test db`: passed). `test/cloud/sync_live_test.dart` (3 tests through the API with real tokens, including 8 simultaneous pushes) and the refactored `auth_live_test.dart`, sharing `test/cloud/cloud_support.dart`: `flutter test --tags cloud` passed, 4 of 4.
- No app code changed: nothing in the app calls the functions until M5.3.
- Gate: engine 363 + app 1054 tests (2 skipped, as before; `cloud` tests excluded); engine coverage 99.5%, app coverage 94.9%; benchmarks alone: dashboard 53 ms, year report 87 ms. All checks passed.
- **Not done:**
  - Turning a delete of an account or category still used by another device's transaction into an archive (CLOUD_SYNC §5) is conflict policy, left to M5.4. Today the delete is applied like any other.
  - Integrity digests (§8) are not built (built in M5.8b).
  - The server checks the shape of transactions only (L1, amounts, currencies). Other entities are stored as sent, so their rules are enforced by the app that pulls them, not the server.
  - No hosted project yet: the migration has run only on the local Supabase. The server tests are not part of `tool/check.ps1`, since they need Docker; run them by hand as above.
  - No per-user limit on the number or total size of records, or on push frequency, beyond the 200-change and 64 KiB limits (relevant for a hosted project).
  - The local database was reset (`npx supabase db reset`) while developing, which removed earlier local test sign-ins. No real data was involved.

### M5.3a — Sync client, data layer ✅
- **Choices (product owner, ADR-045):** changes captured by SQLite triggers rather than by each repository; M5.3 split into the data layer (M5.3a) and the screens with automatic syncing (M5.3b). CLOUD_SYNC_ARCHITECTURE §2 and §3, DATABASE_SCHEMA, SYSTEM_ARCHITECTURE and TESTING_STRATEGY are updated to match.
- **Schema v10** (additive): `sync_outbox`, `sync_state`, `sync_conflicts` (partial unique index `sync_conflicts_open`) and 30 capture triggers in `lib/core/database/sync_triggers.drift`. Nothing is captured until sync is on for a profile (`profiles.cloud_enabled`).
- **`lib/features/sync/data/sync_store.dart`:** turning sync on (links the account, queues every record once), building changes from the outbox (payload read from the record when sent, resent unchanged until answered), recording answers (applied, duplicate, conflict held with both sides, rejected with the reason), writing pulls (one transaction, things pointed at first, a savepoint per record, `apply_failed` kept instead of stopping, records changed here skipped), a hybrid logical clock, counts for the status.
- **`sync_api.dart`:** `SupabaseSyncApi` calls `sync_push`/`sync_pull` with the user's token and reports failures by kind (offline, signed out, server); never the service key, and no data in error details.
- **`application/sync_service.dart`:** `turnOn` (refuses an account that already holds another profile, which needs M5.5's merge choices, and another account) and `syncNow` (push, pull every page, push again; one at a time; a resync flag stops it).
- **Tests:** `test/features/sync/sync_test.dart` (17) against `test/support/fake_sync_server.dart`, the server's rules in memory: one record of every synced kind reaches an empty second device exactly; edits, deletes and a restore both ways; a held conflict; a lost answer applied once; a rejected change retried after a fix; `apply_failed`; refusals; offline. `sync_api_test.dart` (5, `MockClient`). The v9 → v10 migration test. `test/cloud/sync_live_test.dart` gains two local databases syncing one account through the local Supabase: `flutter test --tags cloud` passed, 5 of 5.
- Gate: engine 363 + app 1086 tests (2 skipped, as before; `cloud` tests excluded); engine coverage 99.5%, app coverage 95.0%; benchmarks alone: dashboard 52 ms, year report 84 ms. All checks passed.
- **Not done:**
  - Nothing on screen and nothing syncs automatically: turning sync on, Sync now, status, syncing on start, resume and after edits, and the privacy wording for sync are M5.3b. The app never calls the sync code yet.
  - Conflicts are only held (both sides kept, the local one shown); reviewing them is M5.4. A record with a held conflict or rejection does not take later server versions until then.
  - A second device that already has its own profile cannot join (refused with `cloudHasOtherData`); merging is M5.5. An empty database can join (`SyncStore.link`), but the app always makes a profile at onboarding, so only the tests use that path today.
  - `resync_required` is recorded and stops syncing; the full resync itself is not built (built in M5.8b).
  - Attachments (files and their records) and devices are not synced.
  - Other devices date a deletion by the deleting device's edit time from the HLC, not its exact `deleted_at`.
  - A local backup includes the sync tables (device id, link, queue, cursor). Restoring one on another device would copy the device id and cursor; restore and sync are not reconciled yet (still open after M5.6, which restores the same way).
  - Turning sync off keeps the link and the queue; edits made while it is off are not captured, so turning it on again re-queues every record (more uploads, nothing lost).

### M5.3b — Sync on screen ✅
- **Choices (ADR-046):** sync only while the app is open: on start, on resume, on sign-in, every 5 minutes, and 5 seconds after writes pause, when a change is waiting. Automatic syncs never interrupt; problems show in Settings → Account; Sync now answers with a toast. CLOUD_SYNC_ARCHITECTURE §3, SYSTEM_ARCHITECTURE, ACCOUNT_AND_AUTHENTICATION and TESTING_STRATEGY are updated to match.
- **Settings → Account → Sync** (`lib/features/sync/presentation/sync_section.dart`): off, a Turn on sync button behind a dialog that says what is uploaded (records, not attached files) and that the copy is not end to end encrypted; on, the last sync, changes waiting, held items (review is M5.4), the last problem, Sync now and a confirmed Turn off sync. Data linked to another account says so and offers nothing. The sign-out dialog says sync pauses.
- **`application/sync_providers.dart`:** the store, the API (null without a backend; token failures mapped so an offline refresh is "offline", not "signed out"), the service, `syncStatusProvider` (read again after every write) and `SyncController` (turn on, sync now, turn off; never throws, keeps the last problem).
- **`presentation/sync_runner.dart`:** wraps the app beside `RecurringRunner`. Does nothing in a build without a backend, while signed out, or with sync off.
- **Privacy notice:** a new point, "If you turn on sync". **Approved by the product owner** (2026-11-27) with the rest of the wording.
- `SyncStore.hasChangesToPush`; `SupabaseSyncApi` keeps a `SyncFailure` its token function throws.
- **Tests:** `test/features/sync/sync_screen_test.dart` (11) in the running app against `FakeSyncServer`: turning on after the dialog (cancel changes nothing), refused when the account holds another profile, sync on start, Sync now offline then online, an edit pushed after the pause and not before (and no sync loop after), sync on resume and every 5 minutes, nothing while signed out, turning off (edits no longer sent), another account's data, wording and token mapping. `appOverrides` takes a `syncApi`. `flutter test --tags cloud` passed, 5 of 5.
- Gate: engine 363 + app 1097 tests (2 skipped, as before; `cloud` tests excluded); engine coverage 99.5%, app coverage 95.1% (new files: runner 32/32, card 119/126, providers 61/64 lines); benchmarks alone: dashboard 53 ms, year report 91 ms. All checks passed.
- **Not done:**
  - Not tried by hand in the running app against the local Supabase, nor on the emulator (the live test covers the calls; the widget tests cover the screen with the fake server).
  - Conflict review (M5.4); joining an account that holds another device's data (M5.5); the full resync (built in M5.8b); syncing attachments and devices: as in M5.3a.
  - No sync indicator outside Settings, and no syncing in the background when the app is closed.
  - Sign-out always keeps the data; the "Remove data from this device" choice of ACCOUNT_AND_AUTHENTICATION §5 is not built (it deletes data, so it needs its own decision).
  - Turning sync off and on again still re-queues every record (more uploads, nothing lost).
  - ~~The privacy wording, including the new sync point, needs the product owner's review.~~ Approved 2026-11-27.

### M5.4a — Conflict rules and choices (data layer) ✅
- **Choices (ADR-047):** transactions, debts, goal allocations, reconciliations, and accounts whose currency or class differs or that one side deleted are reviewed by the user. Everything else settles by itself: the later edit wins by the HLC stamps, for the whole record (no common ancestor is kept to merge fields, a deviation from CLOUD_SYNC §5 recorded there); profile settings merge per setting by their own `updated_at`. CLOUD_SYNC_ARCHITECTURE §5, DATABASE_SCHEMA and TESTING_STRATEGY are updated to match.
- **Schema v11:** `sync_conflicts.local_hlc` and `remote_hlc` (ALTER TABLE ADD COLUMN; additive). Items held under v10 have no stamps and wait for the user.
- **`SyncStore`:** `settleRule`, settling after every push answer and every pull; `resolve(issue, choice)` with keep mine / keep theirs / keep both (transactions; the copy gets new ids, no recurring link, uncleared entries) / retry / dismiss, and `choicesFor`; `openIssues`, `settledAutomatically` (the log, kept 30 days). A lost conflict answer moves the pull cursor back so the server copy arrives in the same sync. A pulled deletion of an account or category still posted to here is applied as archiving and sent back. Records that could not be written are tried again after each pull. A rejected change edited and accepted closes its item. `PushResult.serverHlc`.
- **Tests:** `test/features/sync/conflict_test.dart` (15; two mutations checked: each fails a test), the v10 → v11 migration test, and the live test extended with a later-edit category and keep both through the real server: `flutter test --tags cloud` passed, 5 of 5. `sync_store.dart` coverage 625/644 lines.
- Gate: engine 363 + app 1123 tests (2 skipped, as before; `cloud` tests excluded); engine coverage 99.5%, app coverage 95.1%; benchmarks alone: dashboard 52 ms, year report 85 ms. All checks passed.
- **Not done:**
  - No screen yet: held items are counted on the Sync card, but choosing is M5.4b. The card's wording still says review comes later.
  - ~~Field-level merging (two devices editing different fields of the same category: the later whole record wins, the other field edit is lost).~~ Done in M5.4c.
  - A setting removed on one device comes back if the other device changed settings at the same time.
  - Dismissing a record that could not be written leaves this device on its older version until the record changes again on the server.

### M5.4b — Conflict review screen ✅ (M5.4 complete)
- **Settings → Account → Sync review** (`lib/features/sync/presentation/sync_review_screen.dart`, ADR-048), reached from the Sync card (Review when items are held, Sync log otherwise). The card now says "N items need your review".
- **Each held item:** what happened (changed on two devices; refused by the server, with the reason in words; or could not be saved here, with the technical detail), this device's record as it is now and the other version, side by side from 560 px and stacked below, the lines that differ marked (and read out as "different"), and the choices it allows: Keep both (transactions), Keep this device's, Keep the other device's; Send again or Try again, and Dismiss. Choices that replace or drop a version ask first. After a choice a sync starts so it reaches the server.
- **Records in words** (`sync_item_text.dart`): names for accounts, categories and goals, amounts in their currency, dates in the user's style, codes in words, ids and stamps hidden; something not on this device says so.
- **Sync log:** what settled by itself in the last 30 days, newest first, named by the version kept.
- **Data:** `SyncStore.currentLocal` and `names`; `syncReviewProvider`; `SyncController.resolve` (done, already settled, or refused here).
- **Tests:** `sync_item_text_test.dart` (9), `sync_review_test.dart` (8: keep both, keep mine after a cancelled dialog, keep theirs, the log from the card, a refused change dismissed, side by side on a wide window, accessibility guidelines); one mutation checked (no upload after a choice: two tests fail).
- Gate: engine 363 + app 1140 tests (2 skipped, as before; `cloud` tests excluded); engine coverage 99.5%, app coverage 94.9%; benchmarks alone: dashboard 53 ms, year report 87 ms. All checks passed.
- **Not done:**
  - Not tried by hand on a device; the widget tests drive the real app against the fake server.
  - No badge or notice outside Settings when items are held (ADR-046).
  - A recurring rule is shown as its stored text (for example `FREQ=MONTHLY`), and settings by their key; both only appear for items sync could not settle by itself.
  - As in M5.4a: no field-level merge (done in M5.4c), a removed setting can come back, dismissing a record that could not be written keeps the older version here.

### M5.4c — Field-by-field merge ✅
- **What changes for the user:** two devices editing different fields of the same category, account, budget, goal, recurring item, exchange rate or profile now both keep their change (approved by the product owner 2026-11-27). A field changed on both still takes the later edit. The sync log says "Combined the changes from both devices". Money records and accounts whose currency or class differs still wait for the user.
- **Schema v12:** `sync_base`, the last version each self-settling record's two sides agreed on (additive; starts empty). ADR-049 replaces ADR-047's record-level rule where that version is known; CLOUD_SYNC_ARCHITECTURE §5, DATABASE_SCHEMA and TESTING_STRATEGY are updated.
- **Code:** `lib/features/sync/data/field_merge.dart` (`mergeFields`, three-way, budget lines by id; `sameRecord`, ignoring key order and `updated_at`). `SyncStore` saves the agreed version on an applied push, a written pull, keep mine and keep theirs, forgets it on deletion, and tries the merge before the later-edit rule (`_tryMerge`, `agreedVersion`, `mergeable`). A merge equal to one side keeps that side; otherwise the merged record is written at the server's version and sent in the same sync (`auto_merged`).
- **Falls back to the whole later record** when no agreed version is known yet (every record last synced before v12, until its next sync), on a deletion, or when a local rule refuses the merged record.
- **Tests:** `field_merge_test.dart` (11), six more in `conflict_test.dart` (one mutation checked: with the merge disabled, three fail), a log wording test in `sync_review_test.dart`, the v11 → v12 migration test, and the live test combining a category through the real server: `flutter test --tags cloud` passed, 5 of 5.
- Gate: engine 363 + app 1170 tests (2 skipped, as before; `cloud` tests excluded); engine coverage 99.5%, app coverage 94.9%; benchmarks alone: dashboard 53 ms, year report 81 ms. All checks passed.
- **Not done:**
  - Not tried by hand on two devices; the tests use two databases against the fake server and the local Supabase.
  - Records last synced before this version have no agreed version until they sync again, so their first conflict still keeps the whole later record.
  - Two devices adding a limit for the same category with different lines: the merge is refused and the later budget wins on the device that settles it. The other device then cannot store the incoming line, since its own line has the same category, and holds it as "could not be saved here", as before M5.4c. That second device's outcome follows from the code but no test covers it.
  - Choosing per field on the review screen (ADR-048) is still not offered; money records are never merged.

### M5.5a — Joining an account with another device's data (data layer) ✅
- **What changes for the user:** nothing on screen yet (M5.5b). The data layer for ACCOUNT_AND_AUTHENTICATION §4 is built, with the product owner's choices of 2026-11-27:
  - "Merge both": combine matching accounts and categories.
  - "Use cloud data on this device": keep the replaced data like a restore.
  - "Keep this device local only": leave sync off and stay signed in.
- **Decision record:** ADR-050. ACCOUNT_AND_AUTHENTICATION §4, CLOUD_SYNC_ARCHITECTURE and TESTING_STRATEGY are updated.
- **Code:**
  - `lib/features/sync/data/migration_builder.dart`:
    - `CloudLook`: the account read in full.
    - `MigrationBuilder.plan`: the matches, automatic or offered.
    - `fillFromCloud`: the account's records through the normal pull, with this device's device settings, device id and clock.
    - `addLocal`: this device's records copied into the account's profile in dependency order, matches combined. It then checks that each balance is the sum of both sides, that every transaction is there, and that the full data check passes.
  - `lib/features/sync/application/guest_migration_service.dart`:
    - `look`, `plan`, `stageMerge` (runs the full data check here first), `stageCloudCopy`, `commit` and `discard`.
    - It builds the new database in `migration-work/` and marks it ready as a pending restore. The next open swaps it in (`BackupService.applyPendingRestore`).
- **Tests:**
  - `guest_migration_test.dart` (12): two full sample ledgers against the fake server, plus real encrypted files for the swap.
  - Mutation check: with one posting left out of the copy, the balance check refuses the database.
  - The live merge through the local Supabase: `flutter test --tags cloud` passed, 6 of 6.
- Gate: engine 363 + app 1182 tests (2 skipped, as before; `cloud` tests excluded); engine coverage 99.5%, app coverage 95.0%; benchmarks alone: dashboard 53 ms, year report 83 ms. All checks passed.
- **Not done:**
  - ~~**Screens** (the choice, the matches to tick, progress, confirmation and the reopen).~~ Done in M5.5b.
  - **Server-side verification.** §3 step 7's counts, id hash and balances on the server are not built. The checks run on the new database before the swap, and the first sync must apply every upload.
  - **Edits during the build.** An edit made on this device while the new database is being built would not be in it; it is still in the replaced database under `backups/`. M5.5b runs the build behind a progress dialog.
  - **Budgets.** A merge can leave two monthly budgets in one profile (both kept).
  - **No hand testing yet.** Not tried by hand.

### M5.5b — Merge choices on screen ✅
- **What changes for the user:** in Settings → Account → Sync, turning sync on with an account that already holds another device's data now offers the choices of ACCOUNT_AND_AUTHENTICATION §4 instead of only refusing:
  - **Merge both.** A page lists the matching accounts and categories, with nothing ticked at first. A subcategory can be ticked only once its parent is. A confirmation then says what is added, that the account's profile settings are kept, that transactions entered on both devices show twice, and that a copy of this device's data is kept.
  - **Use your account's data.** A confirmation says this device's data is replaced and a copy kept.
  - **Keep local only.** Nothing changes. The card says nothing was uploaded and that turning sync on again offers the choices.
  - After either build: a progress dialog, then Centsy reopens with the new data and says so.
  - Failures are explained and change nothing: problems in this device's data, offline, or checks not passed.
- **Code:**
  - `lib/features/sync/presentation/join_account_flow.dart`: `runJoinAccountFlow`, `MergeMatchesPage`, the dialogs and `joinFailureMessage`.
  - `guestMigrationServiceProvider` in `sync_providers.dart`.
  - `SyncSection` starts the flow when turning on is refused with `cloudHasOtherData`. If the account no longer holds another profile by then, it simply tries turning on again.
- **Tests:**
  - `join_account_test.dart` (8): the choices on screen on a real encrypted file against the fake server. Merge both checks one Cash account with both devices' money and the old copy under `backups/`; it also covers use your account's data after a cancel, a blocked merge, the matches page with its accessibility guidelines, and the wording.
  - `sync_screen_test.dart`: keep local only.
  - The test's waiting helper now moves the fake clock along. Without it, after a refused turn-on, the database's close waited forever on a fake-clock timer. The timer was not identified. Real time always moves in the app, so a real hang is unlikely, but it was not confirmed by hand.
- Gate: engine 363 + app 1189 tests (2 skipped, as before; `cloud` tests excluded); engine coverage 99.5%, app coverage 95.0%; benchmarks alone: dashboard 108 ms, year report 182 ms (both under their limits; slower than the last runs on this machine). All checks passed.
- **Not done:**
  - Not tried by hand, on Windows or Android, against the local Supabase; the widget tests use the fake server, and the merge through the real server is M5.5a's live test.
  - A device that has never been set up cannot choose "use my account's data" during onboarding: onboarding always creates a profile first, so it is offered later, from Settings → Account (a fresh install can replace its starter data that way).
  - As in M5.5a: no server-side verification; two monthly budgets possible after a merge.

### M5.6a — Cloud backup, data layer ✅
- **Choices (product owner, ADR-051):** always encrypted with a passphrase the user picks, kept in this device's secure storage so backups can run by themselves (the server can't read them; restoring elsewhere asks for it). A daily automatic backup plus Back up now (the schedule is M5.6b).
- **Server** (`supabase/migrations/20261128000000_cloud_backups.sql`; Storage turned on in `supabase/config.jsonc`):
  - The private bucket `backups`: 50 MiB per file, `application/octet-stream` only.
  - Policies on `storage.objects`: own folder only (read, add, delete), backup names only, at most 30 files, no update policy, so no overwriting.
- **Code** (`lib/features/cloud_backup/`):
  - `data/cloud_backup_api.dart`: `CloudBackupApi` and `SupabaseCloudBackupApi` (Storage REST with the user's token: list, upload, streamed download with a size cap, delete), `CloudBackupProblem`/`CloudBackupFailure`, `CloudBackupEntry`, `CloudBackupNames` (UTC names to the second).
  - `data/cloud_backup_key_store.dart`: the passphrase and its account in secure storage (`SecureCloudBackupKeyStore`, `MemoryCloudBackupKeyStore`).
  - `data/cloud_backup_retention.dart`: 7 daily + 4 weekly.
  - `application/cloud_backup_service.dart`:
    - `turnOn`, `turnOff`, `isOn`, `list`;
    - `backUp`: a local backup with the kept passphrase → upload → listed whole → prune, best effort;
    - `stageRestore`: download → `BackupService.stage`, the kept passphrase tried first.
  - `application/cloud_backup_providers.dart`: the key store, the API (null without a backend), the service and `cloudBackupToken`.
- **Tests:**
  - `test/features/cloud_backup/cloud_backup_test.dart` (23).
  - `test/support/fake_cloud_backup_api.dart`.
  - `supabase/tests/cloud_backup_test.sql` (22 checks; all 96 server checks pass).
  - `test/cloud/cloud_backup_live_test.dart` (2). All 8 live tests pass against the local Supabase.
- Gate: engine 363 + app 1212 tests (2 skipped, as before; `cloud` tests excluded); engine coverage 99.5%, app coverage 94.8% (from 95.0%: the new providers are not used until the M5.6b screens, and the over-50-MiB branch of `backUp` is not tested); benchmarks alone: dashboard 97 ms, year report 182 ms. All checks passed.
- **Not done:**
  - Nothing on screen and nothing runs by itself: turning cloud backup on with a passphrase, the list, Back up now, restore, the daily backup, and the privacy wording are M5.6b.
  - Deleting the account doesn't delete its backups yet (M5.7).
  - A restored backup carries the sync device id and cursor of the device that made it, as a local restore does. After a reinstall that's harmless; restoring on a second device that still syncs isn't reconciled.
  - Larger than 50 MiB (many attached files) can't be backed up to the cloud; a local backup still works.
  - A backup passes through memory once on upload, as local backups do on save (ADR-034).
  - Not gated behind Pro (billing doesn't exist yet), as with sync.

### M5.6b — Cloud backup on screen and every day ✅
- **Settings → Account → Cloud backup** (`presentation/cloud_backup_section.dart`), below Sync, only when the build has a backend and someone is signed in:
  - Off: what it does, and **Turn on cloud backup**. A sheet asks for the passphrase twice (8+ characters), says it encrypts the backups on this device so the server can't read them, that it is kept on this device and needed on another, and warns that a forgotten one makes the backups useless. Then the first backup is made straight away.
  - On: when this device last backed up to this account, that it backs up once a day while open, **Back up now** and **Turn off cloud backup** (confirmed; forgets the passphrase, the backups stay).
  - Problems in the data ask before backing up anyway (Details opens the data check), as for a local backup. A failed backup is explained in a dialog, and the card says the last backup was not made and why.
  - **Backups in your account**, newest first, with time and size, each with **Restore**; works with cloud backup off (a new device). It explains when the list can't load, with Try again.
- **Restore** (`presentation/cloud_restore_flow.dart`): download and full check behind a progress dialog → the passphrase only if the kept one doesn't open it ("wrong" only for one the user typed) → the usual confirmation with what the backup holds → reopen through `databaseReopeningProvider`, replaced data kept under `backups/`, "Backup restored from your account". A backup no longer in the account is explained.
- **The daily backup** (`presentation/cloud_backup_runner.dart`, around the app beside SyncRunner): checks on start, resume, sign-in and every hour; `CloudBackupController.runDaily` backs up when signed in, on, and this device has not backed up to this account today (local date; recorded in the device setting `cloud_backup.last` as `<user id>:<ms>`, never synced). It never interrupts: problems in the data mean no backup, said on the card; after a failure it waits 30 minutes. Only while the app is open, like sync.
- `application/cloud_backup_controller.dart` (`CloudBackupController`: Back up now, the daily check, turn on and off, the last failure), and in `cloud_backup_providers.dart` the local status (on, last backup) and the account's list.
- **Privacy notice:** a point "If you turn on cloud backup" (off until turned on, all data with attached files uploaded once a day, encrypted on the device with a passphrase only the user knows, turning off keeps the backups).
- **Tests:** `test/features/cloud_backup/cloud_backup_screen_test.dart` (12) on a real encrypted file in the Account screen against the fake server: turning on (short and mismatched passphrases refused, warning, first backup, same-day replacement, next day kept), a failed backup explained and shown on the card, problems in the data asked about, restore without the passphrase (wrong then right, confirmed, the backup's data opens, old copy kept), restore with the kept passphrase cancelled and a vanished backup, the list failing and retried, the runner on start, the daily rules (off, signed out, once a day, wait after a failure, data problems) and the wording.
- Gate: engine 363 + app 1224 tests (2 skipped, as before; `cloud` tests excluded); engine coverage 99.5%, app coverage 95.0% (back from 94.8%); benchmarks alone: dashboard 56 ms, year report 85 ms. All checks passed.
- **Not done:**
  - Not tried by hand on Windows or Android against the local Supabase.
  - As in M5.6a: the account's backups survive account deletion until M5.7; a restored backup brings the sync device id and cursor of the device that made it; more than 50 MiB can't go to the cloud; no Pro gating.
  - The daily backup runs only while Centsy is open; there are no OS background jobs (as with sync). Backing up and restoring block nothing else, but Back up now shows no progress beyond the busy button.
  - The privacy notice's new point needs the product owner's review.

### M5.7 — Account deletion ✅
- **Server** (`supabase/migrations/20261129000000_account_deletion.sql`, ADR-052): `public.delete_account()`, `security definer`, for signed-in users only, deleting only the caller. It locks the user's row and refuses with `backups_remain` (SQLSTATE 55000) while the user's backup folder holds any file. Then it deletes the auth user; identities, sessions, refresh tokens and all sync data go with it by cascade. Called again for an account already gone, it answers `{"deleted": false}`. The backup insert policy now also needs `centsy_storage.account_exists()` (a key-share lock on the user's row), so a token that outlives the account cannot add a backup. There is no service key anywhere: account deletion is a database function, like sync (ADR-044), not the service-role function the plan described.
- **Client:** `auth/data/account_deletion_api.dart` (`SupabaseAccountDeletionApi`, problems: offline, signed out, backups remain, server) and `auth/application/account_deletion_service.dart` (`AccountDeletionService`). It deletes the account's backups through Storage with the user's token, calls the function (deleting and retrying, 3 tries in all, when a backup arrived meanwhile), then on the device: unlinks sync from that account, forgets its cloud backup passphrase and signs out. Each local step runs on its own and cannot keep the device signed in. If the server fails, nothing on the device changes. Providers in `account_deletion_providers.dart`.
- **Unlinking** (`SyncStore.unlink`, `SyncService.unlink` waiting for a running sync, `SyncController.unlink`): sync off, and every trace of the account goes: the profile link, the queue, held and settled items, agreed versions, the cursor and every record's server version. The data, the device id and the clock stay, and turning sync on with any account is a first upload. Deletion unlinks only when the device syncs with the deleted account.
- **Screens:**
  - **Settings → Account → Delete account** (`presentation/delete_account_section.dart`), the last card. Its dialog lists what happens (server data and backups deleted now, this device keeps its data and signs out, other devices stop syncing and keep theirs, saved backup files untouched). The red **Delete account** button works only once the account's email address is typed (any case or spaces). It shows progress and can't be dismissed while working; a failure stays in the dialog with the reason ("Your account was not deleted", and that some backups may have been). Success: "Your account was deleted. Your data is still on this device." and the sign-in page.
  - **Sync card:** when the device's data is linked to another account (a deleted one, for example), **Stop syncing with that account** (confirmed; names the signed-in address and that signing in to the other account later offers to merge).
- **Privacy notice:** "Your rights" says the account can be deleted in Settings → Account at any time, with the synced data and cloud backups deleted from the server at once and the data on the device kept.
- **Docs:** ADR-052; ACCOUNT_AND_AUTHENTICATION §6 as built; CLOUD_SYNC_ARCHITECTURE §2 (unlinking), §7 and §9; SECURITY_REQUIREMENTS (deletion function built, audit open). Also fixed a line in ADR-051 that an earlier edit had broken ("Separate from sync").
- **Tests:** `test/features/auth/account_deletion_test.dart` (22): the HTTP client, unlinking on a real ledger (every trace gone and the data kept, a first upload to another account, only from the given account, waiting for a running sync, also a failing one), and the service against `test/support/fake_account_deletion_api.dart` (backups, account and sync data gone and the account forgotten here; a backup arriving meanwhile; a file that cannot be deleted; offline; the server failing; signed out; a lost answer; another account's link and passphrase kept; a failing local step). `delete_account_screen_test.dart` (5) runs on a real encrypted file: deletion through the dialog, a failure, the wording, and stopping sync with another account (cancelled, done, failed). `supabase/tests/account_deletion_test.sql` (21 checks), and `test/cloud/account_deletion_live_test.dart` (2) through the local Supabase; all 10 live tests and 117 server checks pass.
- Gate: engine 363 + app 1251 tests (2 skipped, as before; `cloud` tests excluded); engine coverage 99.5%, app coverage 95.1%; benchmarks alone: dashboard 52 ms, year report 84 ms. All checks passed.
- **Not done:**
  - Not tried by hand on Windows or Android against the local Supabase.
  - "Erase this device" (§6) is not built; the OS can clear the app's data. No store subscription link (no billing yet).
  - A device that was offline at deletion, or stopped between the server's answer and unlinking, stays linked to the deleted account; once someone signs in, its Sync card offers to stop syncing with that account. A retry after a lost answer finds the device signed out (its sign-in is gone) and says so.
  - An access token outlives the account by up to an hour (sync then finds nothing and stores nothing, and no backup can be added).
  - The deletion function needs a third-party review before release (SECURITY_REQUIREMENTS §3), and the new wording (dialog and privacy point) the product owner's review.

### M5.8a — Sync test matrix ✅
- **Choices (product owner, 2026-11-28, ADR-053):** M5.8 split into the matrix for what is built (M5.8a) and the full resync with integrity digests (M5.8b). In the full resync, a record this device synced that the server no longer holds (its tombstone pruned) is deleted like a pulled deletion, or held as "deleted elsewhere, edited here" when edited here.
- **The matrix** (CLOUD_SYNC_ARCHITECTURE §10, table there): `test/features/sync/sync_matrix_test.dart` (26) runs every row as two devices on one account, writing through the app's services against the fake server. That covers both directions, simultaneous edits with each choice, offline edits on both, delete against edit both ways, and a push killed after or before the server applied a batch (the encrypted file reopened). It also covers a pull cut between pages, a duplicate batch, resends after the server forgot its answers (with and without a newer edit), guest migration fresh / merge both / use the account's data, reinstall, restore from an older backup, clocks ±2 days apart, and offline beyond retention stopping safely. Each scenario ends with the same synced rows on both devices, nothing queued or held, and a clean full data check. `test/cloud/sync_matrix_live_test.dart` (3) repeats the rows the real API changes through the local Supabase.
- **Support:** `FakeSyncServer` can lose a chosen push's answer, drop a push, cut a pull, prune tombstones (answering `resync_required` as the real server does) and forget answers. `LedgerHarness.create(into:, millis:)`, `attach`, `unseeded` and `reload` put the app's services on any database.
- **Bugs found and fixed:**
  - On a device whose clock is behind the one that made a record, changing a budget limit, a goal, a set-aside or the base currency failed the `updated_at >= created_at` check. Those repositories now stamp `max(now, previous)` like the others.
  - A device's own change answered as a conflict (sent again after the server forgot its answer, or after restoring an older backup) was held for review with two identical sides. `SyncStore` now settles it (`same`, not logged): it takes the server's version, or sends the newer edit on top.
  - Deleting a goal could share its stamp with a set-aside undone in the same moment, so restoring the goal brought that one back. The goal is now stamped after all its set-asides.
  - Two mutations confirmed the tests catch the first two bugs. `goal_data_test.dart` gains 2 tests.
- **Docs:** ADR-053; CLOUD_SYNC_ARCHITECTURE §3 (own change), §4 (stamps under skew), §5 (finding below), §10 (as built, with the table); TESTING_STRATEGY §5; CHANGELOG.
- Gate: engine 363 + app 1279 tests (2 skipped, as before; `cloud` tests excluded); engine coverage 99.5%, app coverage 95.1%; benchmarks alone: dashboard 54 ms, year report 82 ms. All checks passed. Live: 13 of 13; server: 117 checks.
- **Not done / found:**
  - Offline longer than tombstone retention only stops safely; the full resync and the integrity digests (§8) are M5.8b, and so is migration idempotency against digests (TESTING_STRATEGY §5).
  - While a transaction is held, each device shows its own version and balances. Confirmed by the product owner on 2026-11-28; CLOUD_SYNC_ARCHITECTURE §5 now says so.
  - Concurrent edits of kinds that settle by themselves follow the device stamps, so a device whose clock runs ahead wins them (by design, §4).
  - The matrix runs on Windows only, with in-memory and file databases standing in for the two platforms (the sync code is the same). Not tried on an Android device or emulator, nor by hand.

### M5.8b — Full resync and integrity digests ✅
- **Full resync** (CLOUD_SYNC_ARCHITECTURE §6, ADR-054): when a pull answers `resync_required`, `SyncService` pulls everything from version 0 and calls `SyncStore.resync` instead of stopping. A resync left unfinished is made first, before pushing.
  - Every record the device has synced is set against the server's records, in one transaction:
    - **Newer on the server, or same version but different:** the server's version is written, unless changed here.
    - **Newer here** (the server was restored): sent again over the server's version.
    - **Absent, at or below `pruned_through`** (deleted elsewhere): deleted here; an account or category still posted to is archived and sent back as new. If changed here, it is held as a conflict with the other side deleted (keep mine sends it again as new, keep theirs deletes it).
    - **Absent, above `pruned_through`** (the server lost it): sent again as new.
    - **Deleted here too:** forgotten.
  - Nothing is deleted because the server lost it.
  - `_applyOne` takes server version 0 as "no longer on the server". The pull's writing loop is shared (`_ordered`, `_writeAll`).
- **Integrity digests** (§8): `public.sync_digest(exclude)` (migration `supabase/migrations/20261130000000_sync_digest.sql`) answers:
  - per kind, the live records' count and the md5 of `id:server_version` by id;
  - per account and currency, the live transactions' postings summed, as text;
  - `feed_version` and `pruned_through`.

  The same migration makes `sync_pull` answer `pruned_through`. `SyncStore.localDigest` makes the device's digest, and `lib/features/sync/data/sync_digest.dart` holds `DigestPart`, `SyncDigest` and `compareDigests`. Records waiting to be sent or for the user are left out on both sides.
- **When the check runs:** after the first sync, weekly, after a full resync and on demand, when the device's cursor has reached `feed_version`.
  - **A difference:** the differing kinds are pulled again (`resync(only:)`) and compared again, ending `repaired`. One that stays is a `mismatch` and triggers a full resync, checked again. A mismatch after a full resync is only recorded.
  - **The result** is kept in `sync_state.integrity` (names only) and logged without amounts.
- **Screens:**
  - **Sync card:** "Checked against your account …: everything matches / some data differed and was downloaded again / some data still differs …"; a line while a full resync is pending; **Check now**, which syncs and checks and says what it found. The "needs to download everything again" message no longer says this version can't.
  - **Review:** "Deleted on another device and changed on this one before they synced." for such items.
- **Docs:** ADR-054 (ADR-053 points to it); CLOUD_SYNC_ARCHITECTURE status, §3, §6, §7, §8 and §10 (table rows for the resync, a server restore and migration idempotency); TESTING_STRATEGY §5; CHANGELOG.
- **Tests:**
  - **`test/features/sync/sync_integrity_test.dart` (12):** digest parts (the md5 the server pins), comparing, when the check runs, records left out, a moved posting and a lost server version repaired, a lasting mismatch (names only, one full resync, then no more), no conclusion when another device synced, and the resync rules (same version but different, an account deleted elsewhere still posted to, deleted on both, keep theirs).
  - **The matrix (31):**
    - every agreement also checks both devices' digests against the server;
    - offline beyond retention now resyncs (deleted, held then keep theirs or keep mine, a cut resync made next time);
    - a server restored to an older state: one device resyncs, the other is repaired by its check;
    - migration idempotency: the first upload killed at each of 7 steps on a real encrypted file, rerun, ends with the digest equal to the server's and each change applied once.
  - **Elsewhere:**
    - `sync_test.dart` (the resync carries on), `sync_screen_test.dart` (the card's check and Check now) and `sync_review_test.dart` (the new heading).
    - Live: `sync_matrix_live_test.dart` (4) compares the real server's digest with the device's, kind by kind and balance by balance, and resyncs a device ahead of the server.
    - pgTAP: `supabase/tests/sync_digest_test.sql` (18) and a `pruned_through` check.
  - **`FakeSyncServer`** gains `digest`, `pruned_through`, `snapshot`/`restore`, `tamper`, `digestFault`, `dropDigest` and `lastExclude`. Its `resync` flag now applies to incremental pulls only, as on the real server.
  - **Mutations:** two were checked. Treating every record absent from the server as lost fails 5 resync tests; not leaving out waiting records fails the exclusion test.
- Gate: engine 363 + app 1298 tests (2 skipped, as before; `cloud` tests excluded); engine coverage 99.5%, app coverage 95.1%; benchmarks alone: dashboard 61 ms, year report 87 ms. All checks passed. Live: 14 of 14; server: 136 checks.
- **Not done / found:**
  - **A server restored from its own backup reuses version numbers.** A device whose cursor the counter reaches again is not told by the server. Its integrity check repairs it, within a week or with Check now; until then it may miss records with reused versions. A server-side history id would close this and is not built.
  - **A targeted re-pull downloads everything** (the API has no per-kind pull), though it writes only the differing kinds.
  - **No check while more than 1000 records wait** to be sent or reviewed (the digest's limit); it runs again at the next sync.
  - **A deletion whose tombstone was dropped** is dated when the device learns of it, never before the record's last edit.
  - **Decided 2026-11-28 (from M5.8a):** a held transaction shows each device its own version (§5). Not tried by hand, nor on an Android device.

### Phase 6 — Monetization (in progress)

### M6.1 — Entitlements, feature table and Free limits ✅
Enforcing limits before Pro can be bought would only take features away, so the gates are built and tested enforced, and the app keeps enforcement off until M6.3 (ADR-055).
- **`EntitlementService`** (`lib/features/entitlements/entitlement_service.dart`):
  - one table of `Feature` × `Tier` (free, lifetime, pro);
  - counted features: `activeAccounts` 5, `activeGoals` 3, `activeRecurring` 3;
  - included features: `advancedReports`, `cloudSync` and `cloudBackup` (the last two Pro only, not lifetime, D-3);
  - `canCreate`, `allows`, `isPro`, `usage` (`LimitUsage`: `full`, `over`), and `countedAccountKinds` (D-1: cash, bank, e-wallet, savings, investment, other asset).
  - `entitlementServiceProvider` is Free with `enforcesLimits: EntitlementService.enforcedInApp`, which is false unless built with `--dart-define=CENTSY_ENFORCE_LIMITS=true`.
- **Gates in the use cases:**
  - **Accounts:** `AccountRepository.create` and un-archiving refuse with `AccountViolation.limitReached` before writing; `activeCount`. The form, debts and onboarding all go through it, and debts are never limited.
  - **Sync:** `SyncService.turnOn` and every sync, and `GuestMigrationService.look`, refuse with `SyncProblem.notIncluded` before anything is sent or read.
  - **Cloud backup:** `CloudBackupService.turnOn` and `backUp` refuse with `CloudBackupProblem.notIncluded`. Listing, restoring and turning off are always allowed.
  - Goals, recurring templates and advanced reports were already gated.
- **Screens:**
  - **Accounts:** "4 of 5 free accounts" under Add account (`AccountPlanCounter`, `account_limit.dart`), with what to do when full and "Extra accounts keep working" when over.
  - **Refusals:** the account form and Unarchive say why; undoing an archive that can't come back says so.
  - **Sync and Cloud backup cards:** PRO badge and "Part of Centsy Pro. Open to everyone until Pro is available." (`plan_note.dart`). When the plan excludes them, the turn-on and Back up now buttons give way to the reason.
- **Docs:** ADR-055; FREEMIUM_STRATEGY §6; MASTER_ROADMAP; SYSTEM_ARCHITECTURE; CHANGELOG.
- **Tests:**
  - `entitlement_service_test.dart` (11): the table per plan, enforced and not, asserts, counted kinds, usage.
  - `account_limit_test.dart` (7): counting, the 6th refused with nothing written, free kinds and debts, rollback of an opening balance, archive and unarchive, over the limit after a downgrade, Pro, lifetime and not enforced.
  - `sync_test` (2): no push or pull for Free and lifetime, then Pro sends the queue; refused before reading.
  - `guest_migration_test` (1), `cloud_backup_test` (1): no upload; list and restore still work; Pro backs up.
  - Screens: `account_screens_test` (3), `sync_screen_test` (3), `cloud_backup_screen_test` (2).
  - The four Accounts goldens were regenerated for the counter; their diffs show only the counter and what moved below it.
  - Mutation: dropping the un-archive check fails the archive test.
- Gate: engine 363 + app 1328 tests (2 skipped, as before); engine coverage 99.5%, app coverage 95.2%; benchmarks alone: dashboard 112 ms, year report 218 ms (within limits, slower than last run, no change in those paths). All checks passed. Live: 14 of 14.
- **Not done / found:**
  - **Enforcement is off in the app** until purchases exist (M6.3). Confirmed by the product owner on 2026-11-28: it stays off until M6.3.
  - **The plan is always Free** until signed tokens (M6.2). The client check is not a security boundary: the server refusing cloud for accounts without an entitlement is M6.2. (Both built in M6.2, below.)
  - The upgrade sheet and the cloud-paused banner came in M6.5 (ADR-061). A device that syncs on a plan without sync still shows the refusal on the Sync card at each attempt.
  - The daily cloud backup on such a plan records the refusal on the card every 30 minutes; it sends nothing.

### M6.2 — Verification server and signed entitlement tokens ✅
The plan now comes only from a token the server signs, verified on the device; the server's own gate on the cloud is built and tested both ways and stays off with the app's limits until M6.3 (ADR-056).
- **Server** (`supabase/migrations/20261201000000_entitlements.sql`):
  - `centsy_billing.entitlements` (one row per purchase; written only by the server) and `centsy_billing.settings.enforce_cloud` (false), in a schema the API does not serve.
  - `public.entitlement_claims()`: `{v, sub, iat, refresh_after, tiers}` for the caller. Pro is trusted offline until the earlier of the period end (or billing grace) and a week, plus 14 days; lifetime always; Free has no tiers.
  - The gate: `sync_push`, `sync_pull` and `sync_digest` moved unchanged into `centsy_sync`; the public functions call `centsy_billing.require_cloud()` first (`not_entitled`, P0001). The backup insert policy adds `centsy_billing.cloud_allowed()`. Listing, downloading and deleting backups and deleting the account stay open.
- **Edge Function** `supabase/functions/entitlement/index.ts` (edge runtime turned on in `config.jsonc`, `verify_jwt` off): reads the claims through the API with the caller's token, adds `kid` and `typ`, signs with Ed25519. Never the service key. Its key: `supabase/functions/.env` (git-ignored), made by `dart run tool/entitlement_dev_key.dart`, which prints only the public key.
- **App** (`lib/features/entitlements/`):
  - `data/entitlement_token.dart`: `EntitlementKeys` (built in with `--dart-define=CENTSY_ENTITLEMENT_KEYS=kid:key`; none means no token is trusted), `verifyEntitlementToken`, `EntitlementGrant` (`tierAt`, `until`, `refreshDue`, `paid`).
  - `data/entitlement_store.dart`: the last token and its account in secure storage. `data/entitlement_api.dart`: the function through HTTP, failures by kind.
  - `application/plan_service.dart` and `plan_providers.dart`: the kept token verified again on every read; checks on demand; by itself only when nothing is kept for the account or a paid token is due. `entitlementServiceProvider` takes `planTierProvider`.
  - `presentation/plan_section.dart`: **Settings → Account → Plan** (plan, offline limit, last check, Check again, why a check failed).
  - `EntitlementService.includes`: PlanNote no longer says "open to everyone until Pro is available" to someone whose plan has it.
  - Sync maps `not_entitled` to `SyncProblem.notIncluded`; a refused backup upload with room left is `CloudBackupProblem.notIncluded`.
- **Dependency:** `cryptography` ^2.9.0 (Apache-2.0, pure-Dart Ed25519).
- **Docs:** ADR-056 (and ADR-055's security note); FREEMIUM_STRATEGY §6; DATABASE_SCHEMA (the cache is secure storage, the truth is the server table); SECURITY_REQUIREMENTS; RISK_ASSESSMENT R-06; CLOUD_SYNC_ARCHITECTURE; ACCOUNT_AND_AUTHENTICATION (when the plan goes online); SYSTEM_ARCHITECTURE; TESTING_STRATEGY §5 and §6; MASTER_ROADMAP; CHANGELOG.
- **Tests:**
  - `entitlement_token_test.dart` (17), `plan_test.dart` (21), `entitlement_api_test.dart` (4), `plan_screen_test.dart` (7), with `test/support/entitlement_signer.dart` signing like the function; `entitlement_service_test` (+1), `sync_api_test` (+1), `cloud_backup_test` (+1).
  - pgTAP `supabase/tests/entitlements_test.sql` (57); all server tests 193 of 193.
  - Live `test/cloud/entitlement_live_test.dart` (5): the real function's tokens verify with the dev key, are refused for another account, and the gate refuses Free and lifetime and lets Pro sync and back up. All live tests 19 of 19 with `--concurrency=1`.
  - Mutation: the public `sync_pull` without the plan check fails 2 pgTAP checks.
- Gate: engine 363 + app 1380 tests (2 skipped, as before); engine coverage 99.5%, app coverage 95.1%; benchmarks alone: dashboard 61 ms, year report 86 ms. All checks passed.
- **Not done / found:**
  - **Nothing writes purchases yet:** that is store verification (M6.3). Until then rows come only from an operator, so everyone is Free.
  - **Both gates are off** (the app's limits and the server's `enforce_cloud`); M6.3 turns them on together.
  - **The production key pair** is made in Phase 7 (`supabase secrets set` and the release build's `CENTSY_ENTITLEMENT_KEYS`). Builds without keys are Free.
  - **When the app checks by itself** (confirmed by the product owner on 2026-11-28): once for an account with nothing kept, then daily only while a paid plan is kept. A Free account that buys on another device sees it after **Check again**, or by itself once M6.3's purchase flow checks after buying.
  - The plan is worked out when the app reads it: a Pro token passing its offline limit while the app stays open counts until the next start or check.
  - Offline limits use the device clock (only on-device features; the cloud uses the server's).
  - The live entitlement test turns the server gate on for a moment, so cloud tests now run with `--concurrency=1`.
  - Not tried on an Android device.

### Redesign v2, D1: foundations (2026-11-29)

**Scope:** the audit, direction and plan are in REDESIGN_V2_AUDIT.md. Decisions D-11 and ADR-058.

**What D1 built:**
- **Palette and type:**
  - Petrol & Brass tokens in light and dark; all 81 contrast checks pass unchanged.
  - Manrope 400–700 bundled. Tabular figures at every weight, ₱ and − were checked on the files first. Montserrat removed.
- **Money and sections:**
  - Split-weight hero and display money.
  - `SectionCard` recomposed: the title on the canvas (`SectionHeader`), the content on an `ObjectSurface`.
- **New components:** `SplitBar`, and `CentsySegmented`, which replaced `SegmentedButton` in all six screens.
- **Brand assets:** logo, launcher and store icons and lockups recoloured and regenerated.

**Tests:**
- New: `v2_components_test.dart`. It covers money splitting, including JPY and alphabetic symbols, and exact per-mille shares beyond 2^53. It checks the split's spoken label, and the segmented control's selection, semantics, equal widths and 48 px height. It checks that the section title is a header above its surface.
- Changed:
  - The theme test now allows weight 700.
  - `SegmentedButton<TxKind>` finders became `CentsySegmented<TxKind>`.
  - Two sync screen tests no longer sample text contrast from pixels. Flutter's `textContrastGuideline` reads anti-aliased Manrope edges as 1.4:1, the artefact `accessibility_test.dart` already documented. Contrast stays enforced on token pairs. Their tap-target and label checks remain.
  - The goal-sheet sweep now scrolls the first field fully into view before checking targets. Tapping the lower segment had left it half-clipped at the screen edge.
- Fixed by the tests:
  - Segments were 36 px tall; they are now full-height 48 px targets.
  - A section action overflowed at 40 px wide; it is now capped at half the row.
- All 61 goldens regenerated and reviewed (dashboard phone 360/390 light and dark, Add, Settings, gallery).

**Gate:** all checks passed. Engine 363 and app 1,425 tests (2 skipped, as before); coverage engine 99.5 %, app 94.9 %. Benchmarks run alone: dashboard 132 ms (budget 150), year report 182 ms (budget 500), similar to M6.3 (126 / 189 ms).

**Not done yet:**
- D2–D10.
- The dashboard still has its v1 composition: the duplicate "What you have" row, and Cash flow as a pill instead of the split.
- `FilterPills` and the glass header are still to come.
- Not run on a device yet (D10).

### Redesign v2, D2: navigation (2026-11-29)

**What D2 built:**
- **One name per place:** `AppDestination` labels are now "Activity" and "Reports", and the screen titles follow. The separate phone label remains only for Home.
- **Fifth slot fixed:** the phone bar's fifth slot always reads "More" with the menu icon. It is selected while a More place is open, and its tooltip names that place. Before, it took the place's label and icon, so "Savings Goals" wrapped and the icon clipped.
- **More sheet with summaries:** `more_summaries.dart` holds pure summary functions and `moreSummaryProvider`. They work from the screens' own view models, so the sheet and the screens never disagree.
  - The sheet shows counts and shares only, never amounts. This differs from the audit's example ("4 accounts · ₱52,000.00"): the sheet is glass, and DESIGN_SYSTEM §13 keeps amounts on opaque surfaces.
  - The open place is marked **Open**, with `selected` semantics. Settings sits below a divider.
- **Wide sidebar:** the logo sits above **New transaction**, and the dashboard's app bar shows "Dashboard" when the sidebar is present.

**Tests:**
- New:
  - `more_summaries_test.dart`: accounts, including archived accounts and payments due within 7 days at both edges; budgets, including rounding, categories over, no budget, before the budget starts, and a zero limit; goals and recurring from the sample items in the real sheet.
  - Shell tests: the sample summaries, no ₱ on the sheet, the bar keeps "More" (not "Budgets") while Budgets is open, the reopened sheet marks Budgets **Open**, and all five bar labels have the same height at 360 px for every More place.
  - `nav_bar_golden_test.dart`: nine goldens at 360 px, one per section in light plus Goals in dark.
- Changed: finders for the screen titles "Activity" and "Reports".
- Fixed by the tests: at 200 % text the Budgets screen on desktop overflowed its summary by 11 px. The new sidebar left 14 px more room, which crossed the screen's fixed 900 px two-column breakpoint. The breakpoint now grows with the text size, so large text keeps one readable column.
- 43 existing goldens changed (the bar's "More" slot, the renamed titles, the sidebar logo) and were reviewed, along with the 9 new nav goldens.

**Gate:** all checks passed. Engine 363 and app 1,441 tests (2 skipped, as before); coverage engine 99.5 %, app 94.9 %. Benchmarks: dashboard 107 ms (budget 150), year report 174 ms (budget 500).

**Not done yet:**
- D3–D10.
- The extended sidebar's selection still marks only the icon (Material 3 default). A full-row highlight is left for the D10 polish pass if wanted.
- Not run on a device yet (D10).

### Redesign v2, D3: dashboard (2026-11-29)

**What D3 built:**
- **New components** (DESIGN_SYSTEM §20), for reuse in D5–D7:
  - `HeroStage`: the dominant figure, its caption, and supporting figures below a hairline.
  - `SplitSummary`: the split with its two labelled figures at either end. Each figure is one spoken unit; the bar is silent. At large text or narrow widths each label sits above its amount.
  - `ListGroup`: one surface per list, with hairlines indented under the text.
  - All three are in the gallery.
- **The hero:** Available to spend, then Owed on cards & loans and Net worth. **What you have** shows only when it differs from Available to spend; in the sample data it repeated the hero. All PRODUCT_REQUIREMENTS §6 figures remain, each under its own label.
- **The month as a split:** money in against spent, then **Cash flow** with "Kept N% of money in", or **Spent more than came in**. It replaces the paired lines and the cash-flow pill.
  - `keptPercent` rounds to the nearest whole percent with integer arithmetic. It never shows 100 % while anything was spent, nor 0 % while anything was kept.
- **Accounts on phones:** the wallet strip runs to the window's edges and starts in line with the content. Cards are sized so the third one peeks in. Before, exactly two showed and nothing hinted at more. Uses `PageBody.sidePadding`.
- **Lists:** Recent, Budgets, Coming up and the wide-window Accounts are list groups. The quick actions sit on object surfaces.

**Tests:**
- New:
  - `dashboard_v2_test.dart`: kept-percent rounding and edge cases; the split and result line; **What you have** returning, in equation order, when an account is not spendable; and, at 360 and 390 px, the strip lined up at the start, the third card peeking, and scrolling to the last account.
  - Component tests for `ListGroup` (dividers between rows only, indent), `HeroStage` (order, hero size, spoken amount) and `SplitSummary` (figures at either end, spoken units, a silent bar, stacking at 200 % text).
- Changed:
  - Four finders now look for `ListGroup` instead of `SectionCard`: the shell, the prototype screens and the recurring dashboard section.
  - Three assertions that counted "₱52,000.00" twice, or expected **What you have**, now expect it once: the prototype screens, the data-check banner and the accessibility walkthrough. The walkthrough also checks the month result as one spoken unit.
- Fixed by the tests: the stacked split put the label beside the amount, and at 200 % text the label wrapped a letter per line. It now sits above the amount.
- 12 goldens changed and were reviewed: the dashboard phone 360/390 light and dark, desktop and wide desktop; the gallery phone and desktop, light and dark; the More sheet and the dashboard nav bar, which show the dashboard behind them.

**Gate:** all checks passed. Engine 363 and app 1,453 tests (2 skipped, as before); coverage engine 99.5 %, app 95 %. Benchmarks: dashboard 106 ms (budget 150), year report 189 ms (budget 500).

**Not done yet:**
- D4–D10.
- `WalletCard` itself is unchanged: tinted, without the object shadow. Its restyle is part of D6 with the Accounts screen.
- On the phone strip, the 16 px past the content's edge is drawn but does not take taps or drags: the peeking card is tappable only within the content area.
- Not run on a device yet (D10).

### Redesign v2, D4: Add transaction (2026-11-29)

**What D4 built** (DESIGN_SYSTEM §21):
- **The amount as the centrepiece:** `AmountInput(plain: true)`.
  - Hero-size figures on the canvas, with no box and a line underneath that thickens while focused.
  - The label sits above at label size. The "0.00" hint is lighter than typed figures.
  - The figure is green for income and refunds; expenses stay neutral.
  - Sheets keep the boxed field until D6–D7.
- **Order:** type, amount, category (or From and To), account, payee, date and split, note, files. Before, the payee came before the category.
- **Counters only near the limit:** `nearLimitCounter` stays hidden until the last fifth of the limit, then reads "N characters left". The 200 and 1,000 character limits are unchanged. Other forms still hide their counters with `counterText: ''`; they move to the shared counter in their own steps.
- **Date and Split are rows** in a list group, each one spoken button ("Date, Today"; "Split, Share this amount between categories"). They replace the two chips.
- **Unchanged:** the type switch (`CentsySegmented`, D1) and the glass save bar, with no amount on the glass.

**Tests:**
- New `add_transaction_v2_test.dart`:
  - the counter's threshold and wording;
  - the counter hidden far from the limit and shown near it, with typing still stopping at the limit;
  - the plain hero amount, neutral for expenses and green for income;
  - the order of the fields;
  - the rows as spoken units: Date opens the date picker, and Split starts a split and goes away;
  - no split row or category on a transfer.
- Every existing Add test passed without changes: split, refund, attachments, transfers and exchanges, card payments, edit, validation and categories. So did the accessibility sweep of `/add`: tap targets, and 200 % text at 360 px, 488 px and desktop, linear and non-linear.
- 3 goldens changed and were reviewed: Add at phone 390, Add at phone 360, and the All categories sheet over Add.

**Gate:** all checks passed. Engine 363 and app 1,460 tests (2 skipped, as before); coverage engine 99.5 %, app 95 %. Benchmarks:
- Dashboard: 102 ms in the coverage run and 138 ms in the benchmark run (budget 150). This screen did not change. The 138 ms is closer to the budget than D3's 106 ms, so it is worth watching in D5.
- Year report: 194 and 179 ms (budget 500).

**Not done yet:**
- D5–D10.
- At 390 px the category grid has four columns, and "Transportation" still shrinks to about 10 px to fit on one line. This is audit finding 7. Fixes: three columns on phones (5 quick categories instead of 7), or let long names wrap.
- Not run on a device yet (D10).

### Redesign v2, D5: Activity (2026-11-29)

**What D5 built** (DESIGN_SYSTEM §22):
- **`GlassHeader`** (new, design system): a large title that collapses into the toolbar, with Activity's search pinned under it and a new clear button. It is a `SliverAppBar`, so the screen has no separate app bar.
  - Clear at the top. Once the list is under it, it is glass on wide windows: blur, tint and a hairline.
  - **On phones it is opaque canvas with the hairline, not glass.** The audit allows one blur on screen, and the phone's nav bar always blurs (`BlurBudget`, set by the shell). The first try used the glass tint without blur; the goldens showed rows as ghost text behind the title, including an amount, so where it cannot blur it is opaque. The same applies under Reduce transparency and high contrast.
  - The large title is decoration; screen readers hear the toolbar title once.
- **Filters:** one `CentsySegmented` with a new `dense` option. It stretches across a phone, and at 360 px or with large text it scrolls sideways within the page's gutter. **`FilterPills` was removed**; Activity was its only user.
- **Days as list groups:** each day is a `ListGroup` under its date and what was spent that day, built one day at a time as it scrolls into view. Wide windows keep the table, with the column headings over the rows inside the groups.
- **Details, in the pane and the sheet:** the category icon and title, a large amount, then the facts as label and value rows between hairlines, each heard as one ("Date, Today"). Edit, Delete and Record a refund are unchanged. The phone sheet now scrolls when it is taller than the screen; before, it could be cut off.

**Tests:**
- New `activity_v2_test.dart` (14):
  - the header: clear at the top, then blurred glass on wide windows; opaque with no second blur on phones; opaque under high contrast;
  - the titles cross-fade, and the search stays pinned and works after scrolling;
  - the page is named once to screen readers;
  - the clear button;
  - the filters are one dense segmented control with no chips, and at 360 px (100 % and 200 % text) and 390 px (130 %) nothing overflows, every segment can be reached and Transfers can be chosen;
  - a list group per day, holding exactly that day's rows; table headings over their column;
  - the details' facts as spoken units, the large amount, and the sheet scrolling at 360×640 with 200 % text.
- Changed, because of the new structure:
  - `prototype_screens_test`: the filter finders look for the segmented control instead of `ChoiceChip`.
  - `titledAppBar` (new in `app_harness.dart`) replaces `find.widgetWithText(AppBar, …)` in the shell, prototype and recurring tests. The header's `AppBar` holds its title twice (large and collapsed), and the old finder counted it twice.
  - `reveal` (new in `app_harness.dart`) centres a target before tapping it. Five tests' tap helpers used `ensureVisible`, which leaves the target at the top edge, under the pinned header: transaction edit, split and refund, reconcile, recurring and attachments.
- Goldens: 3 changed and reviewed (Activity phone and desktop, the 360 px nav bar over Activity). 4 new and reviewed: Activity dark, scrolled on a phone (opaque header), scrolled on desktop dark (blurred header), and the details sheet.

**Gate:** all checks passed. Engine 363 and app 1,478 tests (2 skipped, as before); coverage engine 99.5 %, app 95.1 %. Benchmarks: dashboard 53 ms in the coverage run and 100 ms in the benchmark run (budget 150; D4 was 102 and 138 ms); year report 154 and 88 ms (budget 500).

**Not done yet:**
- D6–D10.
- On desktop, moving keyboard focus **up** the list can leave the focused row under the pinned header. Flutter's scroll-into-view does not account for pinned headers. The same applies to a phone with a keyboard. To look at in D10.
- While a glass dialog or toast is open over a scrolled desktop list, the header and the dialog both blur. The audit's "header turns opaque while a sheet is open" is not built: Activity has no sheets on wide windows, and dialogs open on the root navigator, where the header cannot see them.
- At 390 px, "Transportation" in the Add category grid still shrinks to about 10 px (from D4; a fix is still to be chosen).
- Not run on a device yet (D10).

### Redesign v2, D6: Accounts, debts and reconcile (2026-11-29)

**What D6 built** (DESIGN_SYSTEM §23):
- **Wallets as objects:** `WalletCard` is an `ObjectSurface` in its type's tint with the object shadow, one spoken unit. The dashboard strip uses the same card.
- **`SectionHeader` captions** (new option): Accounts' groups and Debts use the standard header, with the group total on the title's line and the caption under it.
- **A hero per page:**
  - account detail: the balance or amount owed, with the type's icon and name above it;
  - debt detail: what is still owed (muted once paid back);
  - reconcile in progress: the difference, in the problem colour until it is zero.
- **The split:** a card's credit is used against available, and a debt is paid back against still owed (on its card and its page). Both replace progress bars and keep their spoken summaries.
- **List groups:** the account register, a debt's Details (label and value rows, each heard as one) and History, and reconcile's transactions to tick off. The pages have no `SectionCard` boxes left.
- **Large amount field:** the main amount in the debt payment and "lend / borrow more" sheets and in the statement form. **The statement's edit sheet is now opaque**: it was glass while holding an amount, against the existing rule.

**Tests:**
- New `accounts_v2_test.dart` (12):
  - wallets are tinted objects, each one spoken unit;
  - section headers with caption and total;
  - the account hero and the register as one group;
  - the card's credit split (₱8,740 used, ₱41,260 available) and its spoken summary;
  - debt cards with the split;
  - the debt hero, Details and History as groups;
  - facts heard as one;
  - the debt page at 360 px with 200 % text;
  - the sheets' large amount field;
  - the statement form's large amount;
  - the reconcile hero turning from problem to balanced on Tick all;
  - the opaque edit-statement sheet.
- Changed finders, because of the new structure:
  - `debt_screens_test`: the paid-back shares are read from `SplitBar` (400, 125, 1000 ‰) instead of `LinearProgressIndicator` values (0.4, 0.125, 1.0).
  - `prototype_screens_test`: the dashboard's GCash card is found as a `WalletCard`, no longer a Material `Card`.
- Goldens: 20 changed and reviewed:
  - Accounts (phone and desktop);
  - card detail (×5);
  - debt detail (×3) and debts on Accounts (×2);
  - reconcile start and progress (×3);
  - the dashboard on phones (×3, the wallet strip's shadow);
  - the toast and the 360 px nav bar over account pages.

**Gate:** all checks passed.
- Engine: 363 tests, 99.5 % coverage.
- App: 1,490 tests (2 skipped), 95.1 % coverage.
- Benchmarks: dashboard 49 ms in the coverage run and 55 ms in the benchmark run (budget 150); year report 143 ms and 84 ms (budget 500).

**Not done yet:**
- D7–D10.
- The account and debt forms (`/accounts/new`, the debt form) keep their boxed amount fields. They hold several amounts, and they belong to D9's forms pass.
- From D5: focus moving up a list can sit under the pinned header; two blurs while a dialog is open over a scrolled desktop list; "Transportation" shrinking in the Add grid; no device run (D10).


### Redesign v2, D7: Budgets, goals and recurring (2026-11-29)

**What D7 built** (DESIGN_SYSTEM §24):
- **Budgets:**
  - The month is a `HeroStage`: "Left to spend" (or "Over budget" in the problem colour), with the ring, Budgeted, Spent and the status counts below the hairline.
  - The limits are one `ListGroup`.
- **Goals:**
  - Active goals are objects with the `SplitSummary` of Saved against To go. The ring left the cards.
  - Reached and overdue goals show an icon as well as colour.
  - Done and archived goals are one list group of two-line rows with a 40 px ring.
- **Goal page:**
  - "Saved" is the hero, with the target and the split.
  - Details and History are list groups.
  - "You reached your target" is a savings-tinted object; a linked goal's note sits on the canvas.
- **Recurring:**
  - Rows are two lines (they wrapped to four): name and amount, then the status with the account under the amount. The schedule moved to the details.
  - Sections are list groups.
  - The page leads with the type and category, then the hero "Each time" with the schedule and next due date. Details, Next dates and Recorded are list groups.
- **Sheets:**
  - The budget limit, goal form, set aside / take back and record sheets were glass while holding amounts, against §13. All four are now opaque, with the large amount field.
  - Goal and recurring name, note and payee fields use `nearLimitCounter`, moved forward from D9.
- **Rings:** `GoalRing` and `BudgetRing` scale their label to fit inside the stroke. The budget ring overflowed by 68 px at 200 % text on a 360 px phone, found by the new test. Rings under 56 px use a thin stroke.
- No `SectionCard` boxes are left on these pages, except the empty states.

**Tests:**
- New `planning_v2_test.dart` (16):
  - budgets: the hero (₱24,000 budgeted, left = limit − spent) with the ring and totals inside; "Over budget" in the problem colour after a ₱20,000 expense (₱2,958.75 over, "1 over"); the limits as one group; the opaque limit sheet with the large field; 360 px at 200 %.
  - goals: cards with the split (₱18,000 saved, ₱32,000 to go, 36 %) and no ring; the reached icon; done goals as a group with a 40 px ring; the goal hero, split and groups; facts heard as one; the opaque form and set-aside sheets with large fields and the near-limit counter (85 characters → "15 characters left"); 360 px at 200 %.
  - recurring: sections as groups; two-line rows (status and account each on one line, side by side, the account under the amount, no schedule); the detail hero with schedule and next date; the opaque record sheet; 360 px at 200 %.
- Changed assertions, because of the new structure:
  - `goals_screen_test`: amounts are read from the card's `SplitSummary` and the page's `HeroStage` instead of `GoalRing`. "Set aside by hand" appears twice, not three times: done rows no longer repeat how the goal was saved.
  - `recurring_screen_test`: status lines are matched alone, and the account is checked inside its row ("Due Nov 20 · yesterday" and "BPI Savings" in Rent's row) instead of "Monthly on the 20th · BPI Savings".
- Goldens: 13 changed and reviewed:
  - budgets (phone dark, desktop) and the 360 px nav bar over budgets;
  - goals (phone, 360 dark, desktop) and the goal page (light, dark);
  - recurring (phone, 360 dark, desktop) and its page (light, dark).

**Gate:** all checks passed.
- Engine: 363 tests, 99.5 % coverage.
- App: 1,506 tests (2 skipped), 95.0 % coverage.
- Benchmarks: dashboard 53 ms in the coverage run and 56 ms in the benchmark run (budget 150); year report 158 ms and 82 ms (budget 500).

**Not done yet:**
- D8–D10.
- The recurring form keeps its boxed amount field: it is a full form with several fields, so it goes with D9's forms pass (accounts and debts).
- From D5: focus moving up a list can sit under the pinned header; two blurs while a dialog is open over a scrolled desktop list; "Transportation" shrinking in the Add grid; no device run (D10).

### Redesign v2, D8: Reports (2026-11-29)

**What D8 built** (DESIGN_SYSTEM §25):
- **Summary:** the result is the `HeroStage`: "Cash flow", or "Spent more than came in" in the problem colour. The caption adds "so far" while the period is under way, and the footer is the `SplitSummary` of Money in against Spent. Month, Year and Custom share one `_Summary`. The old summary card (`StatGroup` and the net row) is gone.
- **Insights:** the sentences are one `ListGroup` titled "Insights", one row per sentence, in the same order as before.
- **Charts** sit under section headers on object surfaces, with one emphasis colour and the rest muted:
  - cash flow: money in is green and spent is `borderStrong`, the split's colours (it was brass);
  - comparison: this period is primary for spent (it was brass) or success for money in, and last year is `borderStrong` (it was `textSecondary`, almost as strong as the emphasis).
- **Categories:** "Where it went" and "Where it came from" are list groups (`iconRowIndent`); the share bars match the chart's emphasis colour. A share bar is now clamped to 0–100 %.
- **Fix (from D3):** `SplitBar` no longer builds a negative width at zero width. The gallery's width-0 layout test logged the assertion without failing.

**Tests:**
- `analytics_screen_test`, 4 new tests:
  - October's hero (₱18,260 cash flow, balance role), its split (₱36,500 / ₱18,240) and the insights in order;
  - a ₱20,000 expense turns the hero into "Spent more than came in", −₱1,740, problem role;
  - "so far" on the current month;
  - 360 px at 200 % text, month and year, with no overflow.
- Changed assertions: the "Summary" title is gone. Tests look for the `HeroStage` and "Insights" instead, and the wide-window test lines the hero up with the "Where it went" group.
- Goldens: 10 changed and reviewed: the 9 reports goldens (month, October, 360 dark, desktop light/dark, year phone/desktop, custom 360 dark, custom by day) and the 360 px nav bar over Reports.

**Gate:** all checks passed.
- Engine: 363 tests, 99.5 % coverage.
- App: 1,510 tests (2 skipped), 95 % coverage.
- Benchmarks: year report 142 ms in the coverage run and 82 ms in the benchmark run (budget 500); dashboard 58 and 55 ms (budget 150).
- After the gate, the one-line `SplitBar` clamp was rechecked with analyze, the gallery layout and dashboard tests, and all 74 goldens.

**Not done yet:**
- D9 and D10.
- The recurring, account and debt forms keep boxed amount fields (D9).
- From D5: focus moving up a list can sit under the pinned header; two blurs while a dialog is open over a scrolled desktop list; "Transportation" shrinking in the Add grid; no device run (D10).

### Redesign v2, D9: Settings and the remaining screens (2026-11-29)

**What D9 built** (DESIGN_SYSTEM §26):
- **Settings:** every section is a `ListGroup`. Switch rows got leading icons (`_SwitchTile`), so all dividers start at `settingsRowIndent`. The app lock rows come from `_AppLockSettings.rows`, so the Privacy group (`_PrivacyGroup`) can separate them; the privacy note sits under the group with a shield icon (the lock icon is the App lock row's).
- **Exchange rates:** one `ListGroup` per currency pair. **Data check:** "What was found" is a `ListGroup`.
- **Amounts:** the recurring form and a new debt use `AmountInput(plain: true)`. The account form keeps boxed fields: both of its amounts are optional.
- **Counters:** the debt name, both debt sheet notes, the sign-in email and the delete-account email use `nearLimitCounter`. The 14-character sign-in code keeps its hidden counter (commented).
- **Kept as `SectionCard`** (already a header on an object surface): Your data, Account, Plan, Sync and its review, Cloud backup, Delete account. They hold explanations with an action, not lists.

**Tests:**
- `settings_screen_test`, 3 new tests: every section is a list group with no `SectionCard`, and the text and dividers start at `settingsRowIndent`, with the privacy note below the group; 360 px at 200 % with no overflow; the recurring amount is plain.
- `debt_screens_test`, 1 new test: a new debt's amount is plain, and the name shows no counter until "5 characters left".
- `account_screen_test`: the Account section is found as a `ListGroup`.
- Goldens: 5 changed and reviewed (Settings phone, 360 dark and desktop, the 360 px nav bar over Settings, the recurring form), plus 2 new ones (Your data, Exchange rates 360 dark with two rates).

**Gate:** all checks passed.
- Engine: 363 tests, 99.5 % coverage.
- App: 1,516 tests (2 skipped), 95 % coverage.
- Benchmarks: year report 147 ms in the coverage run and 82 ms in the benchmark run (budget 500); dashboard 50 and 57 ms (budget 150).

**Not done yet:**
- D10 (QA, device run, second audit).
- No goldens yet for Sync review, Onboarding or the Account screen.
- From D5: focus moving up a list can sit under the pinned header; two blurs while a dialog is open over a scrolled desktop list; "Transportation" shrinking in the Add grid; no device run.

### Redesign v2, D10: QA, device run and the second audit (2026-11-29)

**Second audit** (REDESIGN_V2_AUDIT §8): every §2 finding is closed with evidence. B7 was closed after the product owner chose label-aware columns (below).

**Fixed in D10:**
- **Empty, error and not-found states on the canvas.** The last 10 states boxed in a `SectionCard` (Budgets 2, Goals 2, Recurring 2, Reports 1, Sync review 2, Account without a backend 1) are plain `EmptyState` / `ErrorState`. Sync review's read error now has Try again. `SectionCard` count: 17 (67 before v2; target < 25).
- **Brand mark in the first-run state:** `EmptyState(brand: true)` (audit E17), used for the dashboard's "No transactions yet". Decorative, skipped by screen readers.
- **"Amount received"** in a cross-currency transfer is the plain display field, like the amount above it (B6).
- **Sidebar overflow on short windows** (found on the device check): the labelled rail overflowed by 110 px at 900 × 530 (Windows' minimum content height), 270 px at 200 % text; the wide rail by 2 px at 200 %. The rail now scrolls when short.
- **Shift+Tab up Activity:** from the top visible row focus jumped to the search field. The rows are one traversal group now. The D5 worry (a focused row under the pinned header) did not reproduce: the header is a scroll obstruction.
- **Device tests brought up to v2:** the shell smoke test (Activity, `GlassHeader`, its own seeded database instead of the device's real data), the 50k test (`TransactionRow`, `CentsySegmented`), and `scroll_perf_test` rewritten: its own 2,000-transaction database, dashboard and Activity, glass and opaque.
- **Windows build:** Visual Studio 18 (MSVC 14.51) rejects `local_auth_windows`'s `<experimental/coroutine>` (error STL1011). `windows/CMakeLists.txt` defines the opt-out the error names, `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS`; to remove when the plugin moves to C++20 coroutines.
- Two literal paddings replaced by tokens.
- **Category grids keep every label at full size (B7, product-owner decision):** a grid drops a column, down to 3, while the longest word among its labels would not fit at 13 px; Add picks its quick picks and columns together. Before, "Transportation" and "Entertainment" rendered at 10.6–11.7 px beside 13 px labels at 390–412 px. With the default categories phones now show 3 columns and 5 picks (7 before); desktop is unchanged (5 columns, 9 picks). The shrink stays only as a last resort at 3 columns, still not below 10 px: a 12 px floor was tried and made "Transportation" break mid-word in an existing test, which reads worse.

**Device run:**
- Android emulator (Pixel 10 Pro, 427 × 952): shell smoke test (bottom bar, navigation) and first transaction (form filled at about 10 s; budget 60 s) pass.
- Windows 11 (1264 × 761): shell smoke test (sidebar) and first transaction (form filled at 3.6 s) pass.
- Frame times with glass (profile, REDESIGN_V2_AUDIT §8): the blur costs nothing measurable on either device. Emulator raster average 4.2–4.3 ms with glass, 4.8–7.6 ms opaque; Windows 0.8–0.9 ms either way, no frame over 16.7 ms.

**Tests:**
- New: Shift+Tab walks up the whole Activity list below the header (fails without the fix); the sidebar at 900 × 530 and 1280 × 530, 100 % and 200 % text, reaches Settings (fails without the fix); `EmptyState` brand on and off.
- New for B7: every quick-pick label at 13 px in two full rows at 360, 390, 412 and 1280 px; 3 columns at 200 % text without overflow; a grid of short names keeps 4 columns at 358 px and one with "Transportation" takes 3; `columnsFor` with a widest word.
- Goldens: 6 changed and reviewed: the 360 px nav bar over Goals light and dark and over Recurring light (empty states on the canvas); Add, the recurring form and All categories on a phone (3 columns, every label the same size).

**Gate:** all checks passed (with the emulator stopped; a run beside the running emulator put the dashboard benchmark at 177 ms, then 57–61 ms alone).
- Engine: 363 tests, 99.5 % coverage.
- App: 1,530 tests (2 skipped), 95.1 % coverage.
- Benchmarks: year report 157 ms in the coverage run and 87 ms in the benchmark run (budget 500); dashboard 61 and 61 ms (budget 150).

**Not done yet:**
- A screenshot tour on the emulator was tried and dropped: the driver lost the app's VM service each time (the emulator's log shows only its own UWB service crashing). The goldens remain the visual check; the device runs above cover behaviour and frame times.
- Two blurs while a glass dialog is open over a scrolled desktop Activity list (from D5): measured cost on Windows is nil (under 1 ms raster), so left as is.
- No goldens yet for Sync review, Onboarding or the Account screen.
- Frame times on a physical mid-range phone; a hands-on TalkBack / Narrator session.

### Dock and account cards, N1: the navigation dock (2026-11-29)

**What N1 built** (DESIGN_SYSTEM §28):
- **`GlassDock`** replaces Material's `NavigationBar` on phones. The same five slots, routes and More sheet sit on the same floating glass.
- **The active place** sits in one capsule, icon and label together, that slides to the next place (220 ms; instant under reduced motion). Its corners are concentric with the dock's (22 px).
- **A top-edge sheen** on the glass (45 % white in light, 6 % in dark, fading out by mid-height), under the content; none with Reduce transparency.
- Labels follow text size to 130 %, then the tooltip names the place. Each slot is one labelled button with a selected state.
- The gallery shows the dock.

**Tests:**
- `glass_dock_test` (9): the capsule holds icon and label; it slides on tap and Add is never selected; instant under reduced motion; screen-reader labels and states (More names the open place); 48 px targets; one line of labels at 200 % on 360 px; the sheen and the blur on glass and gone with Reduce transparency, in both themes.
- `contrast_test`: 8 new checks, text on sheened glass at full sheen over black and white, both themes.
- Changed finders: the shell tests and the device smoke test look for `GlassDock` instead of `NavigationBar`; "floats on glass" checks that the dock holds the glass (it was the other way round).
- Goldens: 49 changed (every phone screen shows the dock). Reviewed: the dock over the dashboard and Activity (light), over Goals and the dashboard (dark), under the More sheet (dark).

**Frame times** (Android emulator, profile, `scroll_perf_test`, three runs): glass and opaque overlap, 2.7–3.9 ms vs 3.3–3.6 ms raster average; frames over 16 ms swing from 0 to 55 in both modes between runs. Windows uses the sidebar, so the dock does not apply there.

**Gate:** all checks passed. Engine 363 tests, 99.5 % coverage; app 1,546 tests (2 skipped), 95.1 % coverage. Benchmarks: year report 210 ms in the coverage run and 83 ms in the benchmark run (budget 500); dashboard 102 and 55 ms (budget 150).

**Not done yet:** N2–N5.

### Dock and account cards, N2: institution branding and card colours (2026-11-29)

**What N2 built** (DESIGN_SYSTEM §29, ADR-059):
- **`InstitutionBrands`**: a bundled registry of 22 banks and e-wallets, each with a name, aliases, a monogram and a brand-inspired colour. No logos; there is a `logoAsset` slot for a permitted one. The account's existing `institution` text is matched on every draw (ignoring case, spaces and punctuation), so there is no migration and imported or synced names resolve the same way.
- **`CardPalette`** (12 swatches) and **`CardInk.on`**, which picks white or near-black ink for a fill. **`BrandMonogram`** draws an institution's monogram.
- **`accountCardColor`**: the chosen colour, else the institution's, else the type's tint. `AccountSummary.cardColor` carries the stored choice.
- **Account form:**
  - "Bank or provider" is now `InstitutionField`: free text with suggestions, the ones that fit the type first, each with its monogram and type. A known name shows its monogram in the field. Arrow keys and Enter work.
  - **Card colour** (`CardColorPicker`): Automatic plus the palette. The line underneath says what Automatic gives. A colour this version doesn't offer is kept.
- **Data:** the colour is saved in the existing `accounts.color` column, which is already synced. `AccountService.create` and `AccountRepository.create` take `color`. `update` changes it only when given. No schema change.

**Tests:** `institution_brand_test` (14 tests):
- Matching and aliases.
- Unique ids and no name claimed twice.
- Search order by type.
- Monograms for unknown names.
- Ink at 4.5:1 or more on every swatch and institution colour.
- Colour resolution order.
- In the form:
  - Pick a suggestion and a colour, both saved.
  - An unknown name is kept as typed and stays on Automatic.
  - Arrow keys and Enter pick a suggestion.
  - Editing keeps the colour, changes it, then sets it back to Automatic.
  - A colour from another device is kept.
  - Swatches are 48 px targets, with screen-reader labels, selected state and one-of-a-group.

**Goldens:** 1 changed and reviewed, `card_form_phone_light`, which now shows the Metrobank monogram in the field and the colour row.

**Not done yet:** the cards do not use the colour yet (N3), and there is no vertical stack (N4). N5 is QA and docs.

### Dock and account cards, N3: branded wallet cards (2026-11-29)

**What N3 built** (DESIGN_SYSTEM §29, ADR-059 N3 note):
- **`WalletCard`** is filled with the account's card colour (`accountCardColor`: chosen, else the institution's, else the type's) in both themes, with every mark in `CardInk`. It shows the institution's monogram, outlined in the ink (`BrandMonogram(outlined: true)`), else the type's icon. Press, hover and focus overlays are drawn in the ink. It is still one spoken unit with a tap action, on Accounts and on the dashboard strip.
- **Type fallback colours** (`accountKindCardColor`): one `CardPalette` colour per type, the same in both themes. The theme tints failed contrast as card fills (light-theme Cash reached 4.34:1). `accountCardColor` no longer takes the theme. `accountKindTint` stays for icons and chips.
- **Credit bar:** drawn in the ink on a 28 % ink track, with a warning mark from 80 % used and an error mark from 100 %, because status colours can't be trusted on every fill.
- `CardPalette.named` looks up a swatch by name.

**Tests:**
- `institution_brand_test` grew from 14 to 18 tests:
  - Ink reaches 4.5:1 on every type card colour.
  - The card on Accounts follows a colour change.
  - Card text is in the right ink on a light fill and a dark fill, in both themes.
  - Near and over the limit show their marks in the ink.
- `accounts_v2_test` (renamed "wallets are cards in their institution's colour"): GCash's card is GCash's colour with an outlined "G"; Cash has its type colour and no monogram.

**Goldens:** 8 changed and reviewed:
- `accounts_phone_light`, `accounts_desktop_light`
- `dashboard_phone_light`, `dashboard_phone360_light`, `dashboard_phone_dark`
- `debts_accounts_phone_light`, `debts_accounts_desktop_dark`
- `nav_bar_360_accounts_light`

The cards now show brand fills with readable ink. Layouts are unchanged.

**Gate:** all checks passed. Engine 363 tests; app 1,563 tests (2 skipped), 95.1 % coverage. Benchmarks: year report 85 ms, dashboard 57 ms (budgets 500 and 150).

**Not done yet:** the vertical stack (N4), then N5 (QA and docs).

### Dock and account cards, N4: the account deck (2026-11-29)

**What N4 built** (DESIGN_SYSTEM §30, ADR-059 N4 note):
- **`CardStack`** (`lib/design_system/components/card_stack.dart`): a deck with one card in front and the next two peeking 12 px below it, each 5 % narrower. Every card is laid out (unseen ones are not painted), so all cards share the tallest one's height and 200 % text grows the deck.
- **Moving through it**, all doing the same thing:
  - drag up or down (120 px a card, a 300 px/s fling moves one, short drags spring back, the ends give 15 % and spring back); the deck owns vertical drags that start on it, as decided;
  - "Previous card" and "Next card" buttons under it, with "2 of 5";
  - the arrow keys with the deck focused (one Tab stop), and Enter or Space to open the front card;
  - a screen reader's increase and decrease: the deck is one adjustable node whose value names the front card ("GCash, 2 of 5").
- Only the front card takes taps and is in the semantics tree. The front card leaves upward as the next comes forward (220 ms); under reduced motion it changes at once.
- **Dashboard:** phones show the accounts as the deck instead of the horizontal strip (`_AccountsStack`). Wider windows keep the list group.
- **Docs fix:** two DESIGN_SYSTEM rows from N3 had been written above the document's title. They are now in their tables (the wallets row and §29).

**Tests:**
- `card_stack_test` (new, 11 tests): the layout (one height, peeks, painted cards), drags, flings and the ends, drags owned by the deck while the page scrolls from outside it, the buttons, front-card-only taps, the keys, the screen-reader value and actions, reduced motion, one and no cards, and 200 % text.
- `dashboard_v2_test`: the strip test is replaced by the deck at 360 and 390 px, the list group on wide windows, and what a screen reader hears.
- `prototype_screens_test`: opening GCash from the dashboard brings it forward first.

**Goldens:** 3 changed and reviewed: `dashboard_phone_light`, `dashboard_phone360_light`, `dashboard_phone_dark`. The accounts section is now the deck with its counter and buttons; nothing else moved.

**Gate:** all checks passed. Engine 363 tests, 99.5 % coverage; app 1,576 tests (2 skipped), 95.2 % coverage. Benchmarks: year report 84 ms, dashboard 59 ms (budgets 500 and 150).

**Not done yet:** N5 (QA and docs: a device check of the drag on Android and of the keys and Narrator on Windows), then M6.4.

### Dock and account cards, N5: device check and a privacy fix (2026-11-29)

**Device test:** `integration_test/card_deck_test.dart` (new) runs the account deck in the real app on its own seeded database (10 accounts, 50 transactions; the app's real data is untouched). A phone runs at its own size; a desktop window is given a 390 × 844 view, since the deck is the phone layout. It checks:
- drag up and down, a short drag springing back, a hard fling moving one card only, the give past the first card;
- a drag on the deck leaving the page still, and a drag beside it scrolling the page;
- the Previous and Next buttons and "2 of 10";
- the screen-reader value ("<account>, 2 of 10") and its increase and decrease actions;
- the arrow keys with the deck focused, and Enter opening the front card's account page.

| Device | Behaviour (debug) | Drag frame times (profile, 3 runs unless noted) |
|---|---|---|
| Android emulator, Pixel 10 Pro (427 × 952) | Passes | Build 0.84–0.90 ms average, p99 2.3–2.7 ms. Raster 2.7–3.2 ms average, p99 7.1–16.3 ms. Frames over 16 ms: 4, 21 and 5 of about 1,280 |
| Windows 11 (390 × 844 view) | Passes | Build 1.26–1.50 ms average, p99 3.8–4.6 ms, worst 6 ms; no frame over 16 ms (4 runs). Windows reports no raster time for this test, so only build times count there |

The emulator's slow frames are its GPU, the same pattern as the scroll measurements in N1 and D10 (the app's own build work stays under 5 ms). A real mid-range phone is still needed for a verdict.

**Found and fixed: a Play connection at every Android launch** (product-owner decision: fix and document).
- The emulator's log showed the app posting to `firebaselogging.googleapis.com`. Centsy has no Firebase: Google Play Billing Library 9.1.0 (through `in_app_purchase_android`) brings Google's `datatransport` and sends Google its own usage logs while connected to Play.
- Cause: `PlayBillingStore` read `InAppPurchase.instance` when built, which opens the billing connection, and the store was built at launch by `PurchaseRunner`, signed in or not.
- Fix: `PlayBillingStore` connects only when first used, and `PurchaseController` uses it only while signed in with a backend. A guest, a signed-out launch or opening Settings makes no Play connection.
- On the emulator, the two runs with the old build each started Google's upload job (`datatransport` `JobInfoSchedulerService`) within a minute, and one posted to `firebaselogging`; the two runs after the fix (signed out) started neither.
- While signed in on Android, Play Billing's logging stays, as for any app selling through Play. It is recorded in SECURITY_REQUIREMENTS §2, R-18 and an ADR-057 note, and must be disclosed in the privacy policy and the Play Data safety form (Pending).

**Tests:**
- `play_billing_store_test` (new): creating the store makes no connection; the first use does.
- `purchase_test`: signed out, and without a backend, the store is never touched (a new call counter on `FakeBillingStore`).
- The device test above. Its behaviour test is skipped in profile builds, which drop the key tables that `sendKeyEvent` needs; profile runs measure frame times only.
- Writing it showed that the deck must be centred before dragging it in a test: scrolled to the top, the floating header covers it and the drag lands on the header (the hung first profile run).

**Docs:** DESIGN_SYSTEM §30 (checked on devices), SECURITY_REQUIREMENTS §2 (third-party telemetry), RISK_ASSESSMENT R-18, ADR-057 N5 note and its dependency row, CHANGELOG.

**Gate:** all checks passed (emulator stopped). Engine 363 tests, 99.5 % coverage; app 1,577 tests (2 skipped), 95.2 % coverage. Benchmarks: year report 171 ms in the coverage run and 83 ms in the benchmark run (budget 500); dashboard 63 and 59 ms (budget 150).

**Not done yet:**
- A hands-on TalkBack and Narrator session with the deck. The tests check the semantics the platforms read (one adjustable "Accounts" node naming the front card, increase and decrease), not what the screen readers actually say.
- Real finger drags on a physical phone; the device test drives the gestures through Flutter.

### Floating action dock, F1: the raised Add button (2026-11-29)

**Brief:** "Floating Action Navigation Bar" (a raised centre Add button on the floating dock). Product-owner decisions: Manrope stays (the brief asked for Montserrat; ADR-058), a notch cut into the dock rather than an overlap, no haptics. Plan: F1 the notched dock and raised button (built), F2 device check and frame times. No image came with the brief; the design follows its written description.

**What F1 built** (DESIGN_SYSTEM §28, ADR-059 F1 note):
- **The raised Add button:** 56 px round, centred on the dock's top edge (rising 28 px), petrol with a slight deepening (`GlassDock.actionGradient`), one soft shadow, a 28 px rounded `add` icon, no text on it. Pressing scales it to 0.94 with a tighter shadow (none under reduced motion). It calls the shell's existing `onAdd`: the same New transaction screen.
- **The notch:** `NotchedPillBorder` (Material's `CircularNotchedRectangle` shoulders, the pill's corners, a 6 px gap). `GlassSurface` takes it as an optional `shape`: clip, blur, tint, edge, sheen and the outside-only shadow follow it, solid and still notched with Reduce transparency. Other glass surfaces are unchanged.
- **`FloatingGlassBar`** takes the outline and a raised child above the glass, outside its clip; the bar is taller by the rise, so pages, sheets and toasts pad for it. Taps beside the button and in the notch's gap reach the page (the new shadow painter passes taps through).
- **Places:** unchanged, Home and Activity left, Reports and More right, with 84 px kept free under the notch; "Add" is written under the notch on the labels' line, part of the button's target.
- **Order:** screen readers and Tab go Home, Activity, New transaction, Reports, More (explicit sort keys and focus order; the tooltips moved inside each slot's semantics so the keys apply).

**Tests:**
- `glass_dock_test`: the stale finders updated (Add is the raised button; the label is not a second stop; the sheen is looked for in the glass only); new: at 320, 360, 390, 412 and 430 px the button and notch are centred, the button on the dock's top edge and fully on screen, the label on the others' line, every place at least 48 px; the button and its label open Add while taps beside it and in the notch reach the page; reading and Tab order; the press scale and none under reduced motion; still notched with Reduce transparency; a dock without an action stays a plain pill.
- `adaptive_shell_test`: the raised button opens New transaction; the dashboard's last card ends above the raised button.
- `contrast_test`: `onPrimary` on both ends of the button's fill, both themes.
- Goldens: 45 changed (every phone screen with the dock). Reviewed: the nav bar over the dashboard (light) and Goals (dark), the dashboard (dark), the More sheet, the toast (clears the button) and the transaction sheet (the dock already sat over shell sheets; the sheet now stops 28 px higher). The dock was also checked at 3x in both themes and pressed.

**Gate:** all checks passed. Engine 363 tests, 99.5 % coverage; app 1,591 tests (2 skipped), 95.1 % coverage. Benchmarks: year report 157 ms in the coverage run and 86 ms in the benchmark run (budget 500); dashboard 61 and 60 ms (budget 150).

**Not done yet:** F2: the device check (shell smoke test, frame times of the notched glass on the emulator against N1's 2.7–3.9 ms raster average).

### Floating action dock, F2: device check (2026-11-29)

**Shell smoke test** (`integration_test/app_shell_test.dart`, Android emulator Pixel_10_Pro, 427 × 952, compact): passes. New on phones:
- The raised button is 56 px, horizontally centred, and its centre sits on the glass's top edge (button 185–241 × 834–890; glass top 862, bottom 928).
- The glass ends above the system gesture area.
- A real tap on the button opens New transaction full screen (the dock gone). Close brings the dock back, then Activity opens as before.

**Frame times** (Android emulator, profile, `scroll_perf_test`, three runs, about 1,060–1,215 frames each):

| Screen | Glass raster avg | Opaque raster avg | Frames over 16 ms (glass / opaque) |
|---|---|---|---|
| Dashboard | 3.37–4.13 ms | 3.63–3.87 ms | 31–40 / 25–37 |
| Activity | 3.70–4.16 ms | 2.12–4.76 ms | 0–51 / 0–56 |

Build stays at 0.3–0.5 ms on average (p99 under 2 ms). Glass and opaque overlap again, as in N1 (2.7–3.9 vs 3.3–3.6 ms). The notched outline adds no measurable cost. Slow frames swing between 0 and about 50 per run in both modes; that is the emulator's GPU, the same pattern as in N1, N5 and D10. Windows uses the sidebar, so the dock does not apply there.

**Gate:** all checks passed (emulator stopped). App 1,591 tests (2 skipped), 95.1 % coverage; benchmarks year report 87 ms, dashboard 60 ms. No app code changed; only the device smoke test and the docs.

**Not done yet:** frame times on a physical mid-range phone and a TalkBack pass over the dock (already in Pending).


### Floating action dock, F3: a lighter dock around the raised Add (2026-11-29)

**Brief:** "Premium floating navigation dock refinement": keep the oversized raised Add exactly as it is and refine the dock around it. Audit of the F2 dock (3x renders at 320, 360 and 412 px, both themes):
- The active capsule filled the whole slot (about 60 × 52 px at 360), icon and label together, close to the dock's rounded end. It was the heaviest shape on the dock, competed with Add, and made whichever side held the active place look heavier.
- The glass was about 66 px tall: 13/18 labels, a 28 px icon box, a 2 px icon-to-label gap that read as cramped against the large label.
- The icons and labels (raised by the product owner after the first pass): the four icons were drawn four ways, a tile that became a solid block when filled (and did not read as "Home"), a spiky line with sparkles, thin bars; and the active label at 700 widened and darkened its side.
- The button, the notch, the glass, the shadow and the spacing between places were sound.

**What F3 changed** (DESIGN_SYSTEM §28, ADR-059 F3 note); `glass_dock.dart`, plus the icons in `destinations.dart`, the shell, the gallery and Reports' empty state:
- **Active place:** a 56 × 32 px round pill behind the icon only (narrower when a slot is under 60 px, at 320 px wide), sliding as before. The label stays on the glass in `onGlass` at 600 (others 500).
- **Size:** the glass is 68 px (`GlassDock.height`; a 60 px first pass felt too thin to the product owner). Labels are `labelSmall` (12/16). Every place has 8 px above and below, a 32 px icon box, then 4 px, then the label; each place is still a 48 px target, and "Add" under the notch sits on the same line.
- **Icons:** one outlined family of even weight, chosen by the product owner from rendered sets: Home `home_rounded`, Activity `receipt_long_rounded` (unchanged), Reports `analytics_rounded`, More `grid_view_rounded`. Home and Reports are the destinations' icons, so the tablet and desktop sidebars change too, and Reports' empty state uses the new chart icon.
- **Unchanged:** the raised button (size, rise, fill, shadow, press), the notch, the glass, the sheen, the routes and callbacks, reading and Tab order, text scaling to 130 %.

**Tests:**
- `glass_dock_test` (its items use the new icons): the capsule test becomes "a small round pill behind the selected icon only" (centred on the icon, 56 × 32, radius 16, the label outside it, 12 px at 600). New: the glass is 68 px, and at 320 px the pill narrows and clears the rounded end. The slide, reduced-motion, width (320–430 px), target and Add tests pass unchanged.
- `adaptive_shell_test`: new keyboard test. With a 320 px keyboard over Activity's focused search field, the dock stays behind the keyboard and the field stays in view; with the keyboard gone, the glass is back 12 px above the bottom edge.
- Contrast: no new pairs. The selected label uses `onGlass`, already tested on glass and sheened glass over black and white; the icon on the pill uses `onPrimaryContainer` on `primaryContainer`.
- Goldens: 65 changed (every phone screen with the dock, the tablet and desktop screens with the sidebar, the gallery). Reviewed: the dock with Home (light) and More (dark) active, the desktop sidebar, the nav bar with More selected, the dark dashboard, the toast (still clears the button), the More sheet.

**Gate:** all checks passed. App 1,593 tests (2 skipped), 95.1 % coverage; benchmarks year report 86 ms, dashboard 57 ms (budgets 500 and 150).

**Not done yet:** the refined dock on the emulator (F2's smoke test still applies; the change is layout and icons only) and the hands-on TalkBack pass already in Pending.

### Floating action dock, F4: a clean notch under the raised Add (2026-11-29)

**Report:** the product owner's screenshot (dark mode) showed a dark bowl under the raised button, wider than the notch, reaching down behind "Add". Causes, found by reproducing it at 3x:
- The glass's outside-only shadow was cast from the notched outline, shifted 8 px down: inside the notch, which counts as outside, its bottom 8 px were solid shadow plus 24 px of blur.
- The button's floating shadow (24 px blur, 8 px down) fell onto the glass over the "Add" label.
- With the button's centre on the glass's top edge, the notch cut 34 px into the dock, so "Add" sat 10 px below its bottom. On a light page this barely showed; on a dark one it read as a hole.

**What F4 changed:**
- **The glass's shadow** is cast from `NotchedPillBorder.hull` (the outline without its notch), so the notch shows only the page. Other glass surfaces are untouched.
- **The button's shadow** is close: 12 px blur, 4 px down (6 and 2 while pressed).
- **The button sits 6 px higher** (`GlassDock.actionLift`; the notch follows it), so the notch is 28 px deep and "Add" has 16 px of clear glass above it. Its size, colour, press and place are unchanged.

**Tests:**
- `glass_dock_test`: new "no shadow pools in the notch": the notched glass alone, with real shadows on (flutter_test turns them off), in dark mode, reads back the pixel just above the notch's lowest point and expects exactly the page colour. Checked to fail with the old shadow code. The centre checks now expect the button 6 px above the edge.
- `app_shell_test` (device): the same.
- Goldens: 45 changed (every phone screen with the dock).

**On the Android emulator** (dark mode, the real shell): the notch shows the page behind it, the button's shadow is a soft halo close to it, and "Add" sits on clear glass in line with the other labels.

**Gate:** all checks passed (emulator stopped). App 1,594 tests (2 skipped), 95.1 % coverage; benchmarks year report 84 ms, dashboard 58 ms.

### Floating action dock, F5: outlined icons in every state (2026-11-29)

**Request:** "replace the icons with Material 3 outlined rounded". The dock already used Material Symbols Rounded glyphs (Material 3's icon set); the only non-outlined icon was the active place's, which filled in (a solid house). Every dock icon is now outlined (fill 0), the active one included. The active place is still marked three ways: the `primaryContainer` pill, the `onPrimaryContainer` ink (which crossfades instead of the fill) and the 600 label. One icon style per level, per the ui-ux-pro-max rules (its search tool could not run here, no Python; its built-in rules were used). The tablet and desktop sidebars keep Material's filled selected icon (not asked).

**Tests:** `glass_dock_test`: no dock icon is filled, the active one included, and the active icon takes the pill's ink. Goldens regenerated (every phone screen with the dock).

**Gate:** all checks passed. App 1,594 tests (2 skipped), 95.1 % coverage; benchmarks year report 82 ms, dashboard 56 ms.

### Floating action dock, F6: lighter and closer together (2026-11-29)

**Request:** "reduce the weight of font and icons … the distance between icons are too wide. balance it" (ui-ux-pro-max; its search tool could not run, no Python, so its built-in rules were used: one icon style per level, 48 dp targets, the active place still marked).

**What F6 changed** (`glass_dock.dart` only):
- **Lighter:** icons at Material Symbols weight 300 (`GlassDock.iconWeight`; default 400). Labels 400, the active one 500 (were 500 and 600). Contrast is unchanged: same colours, already tested at 4.5:1 on glass and sheened glass.
- **Closer:** the dock hugs its places instead of spreading them across the screen. Each place is 62 px wide at the default text size (`GlassDock.placeWidth`, growing with the text up to 130 %), and 76 px stay free under the notch (was 84). On a 393 px phone the glass is 336 px wide, centred (was 369), with places 62 px apart (were about 70). Narrow phones keep the screen less its 12 px margins, where places shrink (50 px at 320, still above 48).
- Taps in the margins beside a narrower dock reach the page.

**Tests:** `glass_dock_test`: the labels 500 active and 400 otherwise; every icon outlined at weight 300; new "the dock hugs its places and stays centred" (336 px and centred at 430, the screen less margins at 320, wider with larger text, a tap beside it reaches the page). Goldens regenerated (every phone screen with the dock). Reviewed: 393 px light and dark, 320 px light, the dark dashboard, the toast.

**Gate:** all checks passed. App 1,595 tests (2 skipped), 95.1 % coverage; benchmarks year report 87 ms, dashboard 61 ms.

### Floating action dock, F7: no active indicator, the brand colour instead (2026-11-29)

**Request:** the product owner found the cause of the remaining imbalance: "the active icon indicator. remove it or redesign it" (ui-ux-pro-max; its search tool could not run, no Python, so its built-in rules were used: the current place must stay visible by colour, weight or an indicator, and not by colour alone).

**What F7 changed** (`glass_dock.dart`):
- **The pill is gone.** It was the one solid shape beside the raised Add and weighed down whichever side held the active place.
- **The active place** is drawn in `GlassDock.activeColor`: its outlined icon and its label. That is `primary`, the Add button's colour, so the brand colour marks both the action and where you are. In dark mode it is lifted 20 % toward white: plain `primary` reached only 4.41:1 for the 12 px label on sheened glass over a white page (`contrast_test` caught it). The label is 500 against 400; screen readers announce the selected state, so colour is not the only cue. The colour crossfades in `Motion.enter` (instant under reduced motion), replacing the pill's slide.
- The dock's layout no longer needs a stack and position maths: one row of places.

**Tests:**
- `glass_dock_test`: the pill tests become colour tests: the active icon and label in the active colour, 500, the others secondary and 400, no `primaryContainer` shape anywhere in the dock; tapping crossfades the colour to the new place (mid-way it is neither colour) and Add never takes it; under reduced motion it changes at once. The icons stay outlined at weight 300.
- `contrast_test`: the active colour on glass and sheened glass, over black and white, both themes (8 checks).
- Goldens regenerated (every phone screen with the dock). Reviewed: 393 px light and dark, Reports active, More active (dark), Activity active (light).

**Gate:** all checks passed. App 1,603 tests (2 skipped), 95.1 % coverage; benchmarks year report 84 ms, dashboard 60 ms.

## In progress
- **Redesign v2** (D-11). D1–D10 are built; the second audit closed every finding.
- **Floating action dock (F1–F7)**, before M6.4: F1 the raised Add button in a notched dock (built), F2 device check (done), F3 lighter dock around the raised Add (built), F4 clean notch (built), F5 outlined icons (built), F6 lighter and closer (built), F7 brand colour instead of an indicator (built). Done; M6.4 followed.
- **Dock and account cards (N1–N5)**, before M6.4. Product-owner decisions (2026-11-29): Manrope stays (the brief asked for Montserrat; ADR-058 stands); institutions are shown with brand-inspired colours and a monogram, no official logos without permission (the registry takes a logo file later); the vertical card stack lives on the dashboard and owns vertical drags inside its own area; no masked account number (no schema change). Plan: N1 dock (built), N2 institution branding registry and form (built), N3 branded cards (built), N4 vertical stack (built), N5 QA and docs (built).

## Pending (next up)
- **M7.7 decisions** (`docs/release/RELEASE_CHECKLIST.md` §1): contact email, publisher name, where to publish the privacy policy and deletion page, minimum age, prices (D-3), and `PLAY_DATA_SAFETY.md` §3.
- **From release on (D-FI-8, ADR-069):** watch Storage use in the Supabase dashboard against the 800 MiB stop.
- **The device passes in `docs/PLATFORM_TEST_CHECKLISTS.md` (M7.5)**, which gather every device item below with steps and a findings table.
- Product-owner review of the redesigned screens (goldens in `test/features/prototype/goldens/`, or run the app).
- Real-device checks: a TalkBack / Narrator session including the dashboard's account deck (swipe up and down in TalkBack; Narrator with the arrow keys) and the dock's reading order with the raised Add button (F1).
- Disclose Google Play Billing's own usage logging (sent to Google while signed in on Android, N5) in the privacy policy and the Play Data safety form before release.
- From the security review (M7.2, SECURITY_REQUIREMENTS §6): a third-party review of `public.delete_account()` (F4); at M7.6, the upload keystore in `android/key.properties` (F2), Pub/Sub signed push for `billing-play-rtdn` instead of the secret in the URL (F3, done in M7.6), and a store build with the production backend and entitlement key (F5).
- From the performance audit (M7.3, ADR-064): whether "Show earlier transactions" and "Show more transactions" should load by themselves while scrolling (product owner).
- App lock on a real Android device and on Windows: BiometricPrompt (and on Android 7–8 the AppCompat theme), the device screen lock for a forgotten PIN, Windows Hello, `FLAG_SECURE` in recent apps and screenshots, and auto-lock after real backgrounding (including returning from the file pickers).
- Backup and restore on a real Android phone: the system save and open dialogs by hand, and the time of the 600,000-iteration key derivation on a mid-range phone. (`integration_test/backup_restore_test.dart` passes on the Android 15 and 17 emulators since M7.5.)
- Recurring and card payment reminders on a real Android phone: the permission prompt (done in M7.5), delivery at 9:00 (done 2026-12-12), tapping one (a card reminder opens the card), and after a reboot. (Scheduling through the real plugin passes on the Android 15 and 17 emulators since M7.5.)

## Code reality check
| Item | State |
|---|---|
| `lib/main.dart` | Starts `CentsyApp`; every section is real (Settings since M3.9a), behind the optional app lock (M3.9b) |
| App dependencies | `centsy_engine`, `drift`, `sqlite3` (sqlite3mc), `flutter_secure_storage`, `path_provider`, `path`, `flutter_riverpod`, `go_router`, `material_ui`, `intl`, `material_symbols_icons`, `flutter_local_notifications`, `timezone`, `archive`, `crypto`, `file_picker`, `local_auth` |
| Engine | Money, dates, ids, drafts, posting builder, calculation services |
| Database | Schema v9 (v1 + budgets, savings goals, recurring templates, debts, card payment reminders, reconciliations, exchange rates, attachments) + migration guard + ledger write path (L1 enforced) |
| UI | Every section on the encrypted database, including Settings and the app lock. Sync / billing not started |

## Decisions
| ID | Decision | Status |
|---|---|---|
| D-1 | Free limit: 5 asset accounts; cards/loans/receivables don't count | Approved |
| D-2 | Encrypt local DB | **Done.** sqlite3mc (ChaCha20-Poly1305) instead of SQLCipher, see ADR-014 |
| D-3 | Lifetime ₱1,299–1,499 (intro ₱999), local-Pro only | Approved (final number before Phase 6) |
| D-4 | Remove unused platforms | Approved, **done** |
| D-5 | Final application ID | **Decided (M7.6): `com.frnz.centsy`**, after the publisher name (no domain owned; Play needs it unique only). Was the placeholder `app.centsy` |
| D-6 | Logo direction B "Balanced C" | **Done.** Concept B "Two-tone C + cent" (BRAND_IDENTITY §6a), on Petrol since redesign v2 (§6b) |
| D-7 | Initialize git | Approved, **done** (no commits yet) |
| D-8 | Windows Pro via account first, MS Store IAP later | Approved |
| D-9 | Buying Pro or lifetime needs a Centsy account; guest purchases deferred (M6.3) | Approved 2026-11-28 |
| D-10 | Free limits and the server's cloud gate switch on at release, once the Play products exist (M6.3) | Approved 2026-11-28 |
| D-FI-1 | Phase 8 (financial intelligence) after 1.0; engine-only M8.1a may go first | Approved 2026-12-12 |
| D-FI-2 | Free: basic insights, this month's forecast, the on-device assistant, receipt scanning without a monthly cap; Pro: advanced insights, forecast scenarios, purchase history, briefing history (FREEMIUM §2) | Approved 2026-12-12 |
| D-FI-3 | Order: insights, forecast, recommendations, receipts, purchase intelligence, assistant, briefings | Approved 2026-12-12 |
| D-FI-4 | Assistant is deterministic and on the device; external AI deferred (no free provider fit for financial data) | Approved 2026-12-12 |
| D-FI-5 | New tables local-only first; sync once their shapes settle | Approved 2026-12-12 |
| D-FI-6 | Receipt images never uploaded | Approved 2026-12-12 |
| D-FI-7 | ML Kit (Android), a WinRT OCR channel (Windows) and `image`; in-app camera decided after the M8.4a spike | Approved 2026-12-12 (each logged when added) |
| D-FI-8 | Fix cloud backup storage sizing (Q-1) before public release | Approved 2026-12-12; **done (ADR-069): 3 kept, 100 MiB an account, 800 MiB in all**; on the hosted project since 2026-12-12 |
| D-11 | Redesign v2 before M6.4: new identity Direction A "Petrol & Brass" (palette + Manrope), expenses stay neutral (REDESIGN_V2_AUDIT §7, ADR-058) | Approved 2026-11-28 |

## Known issues
- A toast sits over the bottom of the screen for about 4 seconds; opening Add straight away, its Save bar is under the toast until it goes (found in M3.4c tests). Fix: lift toasts above full-screen routes' bottom bars, or dismiss them when a new route opens.
- Long-running Android emulators can show a black Flutter surface with no errors (seen in M1.4). Reboot the emulator before investigating.
- Golden images are Windows baselines; regenerate per OS for CI (`flutter test --update-goldens test/design_system/gallery_golden_test.dart`).
- When launching with `--route` from Git Bash, set `MSYS_NO_PATHCONV=1`: Git Bash rewrites `/settings/...` into a Windows path.
- **Nothing is committed to git yet.** The roadmap's "v1 snapshot committed" criterion is met on disk only until the first commit.
- `test/support/spike_database.dart` (M2.1 spike schema) is still used by `encrypted_database_test.dart`. Remove when those tests move to `CentsyDatabase`.
- First build needs network: the sqlite3 hook downloads the sqlite3mc binary from GitHub releases (sha256-verified, cached in `.dart_tool/`).
- Release build still signed with the debug key (by design until Phase 7; release blocker).
- `flutter pub get` reports 14 packages with newer major versions held back by Flutter SDK pins. This is informational.

## Outstanding tests
- Performance on a physical mid-range phone was measured in M7.5 (TECNO Camon 40 Pro 5G, Android 16): PRD §7 budgets met (cold start 0.35–1.22 s, dashboard 327 ms at 50k, scrolling 50k at 2 % slow frames). One phone only; a slower phone would tell more.
- The v1 → v2 migration is tested on in-memory and encrypted-file databases, but has not yet run on a real installed app. It will on the next launch on Windows and the emulator; check that the app opens with its data.
- Automatic restore from a pre-migration backup is not implemented (backup is created). Restoring a Centsy backup is implemented (M3.8a); a screen to pick a pre-migration copy is not planned yet.
- Backup and restore run in the real app on Windows and on the Android 15 and 17 emulators (`integration_test/backup_restore_test.dart`, M7.5); the system file dialogs are stood in for, so they are on the device checklist.
- Device integration tests are run manually (`flutter test integration_test/... -d windows` and `-d <emulator> --no-uninstall`). There is no CI device runner yet.
- Encrypted DB runs across a restart on the Android 7 and 17 emulators (x86_64) and on a physical phone (ARM, Android 16), M7.5.
- Reminders are verified through the real plugin on Windows and the Android 15 and 17 emulators (`integration_test/reminders_test.dart`, M7.5); a delivered notification was not observed on either (device checklist §6c).

## Architectural concerns / technical debt
- **Accounts can still be soft-deleted while they have live postings** at the SQL level (no trigger). The account API (M3.1a) now deletes only accounts no posting refers to (live or restorable) and offers archive otherwise, so the app cannot cause this; the SQL level still allows it, and the integrity checker flags violations (`postingToDeletedAccount`).
- **Cross-profile postings are blocked by the engine and detected by the checker, but not by a trigger.** Acceptable with one local profile; revisit before household sharing.
- Category merge (reassign postings, then delete) is not built. Used categories can only be archived. Planned with the category UI.
- The integrity checker runs at start-up (M3.2a) and before backups and after restores (M3.8a). Upload is Phase 5.
- `Currencies` is a hard-coded list. Fine for now. Revisit if users need currencies outside it.

## Deferred decisions
- CRDT/sync-engine library vs custom protocol (Phase 5).
- End-to-end encryption of cloud data (post-1.0).
- Household sharing (post-1.0).

