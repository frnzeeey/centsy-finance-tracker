# Changelog

All notable changes to Centsy are documented here. Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added
- 2026-11-22 M3.7: Analytics, the monthly report. For any month: money in, spent and cash flow; how much of your income you kept; average spending per day; how it compares with the month before (a month under way is compared with all of last month, without a percentage); the last six months as bars you can tap; and where the money went and came from by category, with shares that add up to 100 % and last month beside each. Amounts in other currencies are listed, not converted. Totals are the engine's, the same as the dashboard's, proven on random data. The month switcher is now shared with Budgets.
- 2026-11-22 M3.6c: reminders for recurring items. Each one can remind on the due date or 1, 2, 3 or 7 days before, at 9:00 AM, as a local notification on Android and Windows. Notifications are delivered by the system even with Centsy closed, and tapping one opens the item. Android 13+ asks to allow notifications when you first save an item with a reminder; refusing still saves it and the app says how to turn them on. Reminders are replanned on every start, resume and change, without background jobs. Recurring screens now have golden images. Fixed: opening Edit on a recurring item or a transaction before the accounts had loaded showed a blank "Paid from" (the saved account was kept); the recurring details' facts are aligned; "Next dates" no longer says "Yesterday · yesterday". **M3.6 complete.**
- 2026-11-22 M3.6b: Recurring screen. Items grouped as Due (Record and Skip in the row), Coming up, Paused and Ended, with the schedule in words ("Monthly on the 31st (last day in shorter months)") and a free-plan counter (3, not enforced). A details page with the next dates and what it recorded, a form for expenses, income and transfers (daily, weekly on chosen days, monthly, yearly; record automatically or confirm each), and a record sheet for a different amount or date. Every change offers undo. Automatic ones record when the app starts or comes back to the foreground, and the app says what it recorded or what needs fixing. The dashboard's "Coming up" shows the next two weeks. "Today" now refreshes when the app returns to the foreground.
- 2026-11-22 M3.6a: schema v4 (`recurring_templates`; occurrence columns on `transactions`): additive, backed up first, tested to keep every earlier row. The engine gains date arithmetic, UUIDv5, `RecurrenceRule` (daily, weekly on chosen days, monthly with month-end clamping, yearly) and `RecurringCalculator`. `RecurringRepository` and `RecurringService` record due occurrences exactly once (deterministic ids), let you record or skip the next one, and undo any change. Not yet on screen.
- 2026-11-22 M3.5b: Savings Goals screen. Goal cards with a progress ring and plain words ("₱4,000.00 a month until June 2027", "Reached", "Target date passed"), and a free-plan counter ("2 of 3 free goals", not enforced until Pro exists). Create goals that follow an account or that you set money aside for by hand; set aside, take back, mark done, archive and delete, all with undo. **M3.5 complete.**
- 2026-11-22 M3.5a: schema v3 (`savings_goals`, `goal_allocations`): additive, backed up first, and tested to keep every earlier row. Also: the engine's `GoalCalculator` (share saved, per month to reach a target date, overdue), an `EntitlementService` stub (Free: 3 active goals, reported but not yet enforced), and `GoalRepository` (linked and set-aside goals, set aside / take back with undo, status, delete/restore).
- 2026-11-22 M3.4c: overspend alerts. A save that takes a category over its limit says by how much ("Expense saved. Food is now ₱35.75 over budget."), and nearing 80 % gets a gentle warning. The dashboard shows a calm notice while any limit is over this month. **M3.4 complete.**
- 2026-11-22 M3.4b: Budgets screen on real data, with a month switcher, ring and totals, status counts and a bar per category. A sheet sets, changes and removes limits, with Undo. The dashboard's Budgets card shows the month's most-used limits.
- 2026-11-21 M3.4a: schema v2 (`budgets`, `budget_lines`): the first real migration, adding tables only, backed up first, and tested to keep every v1 row. Also: the engine's `BudgetCalculator` (subcategories and refunds included; near the limit from 80 %, over only above it), `BudgetRepository` and `BudgetProgressService`, with SQL figures proven equal to the engine. Budget bars and rings use the engine rule, so exactly at the limit is no longer shown as over.
- 2026-11-21 M3.3: the dashboard shows "What you have" (total assets) beside "Owed on cards & loans" and "Net worth" (PRD §6), and lists amounts in other currencies, unconverted. Every figure is proven equal to the engine on random data; the dashboard computes in about 30 ms at 50,000 transactions. Fix: new accounts use the profile's base currency instead of PHP. **M3.3 complete.**
- 2026-11-21 M3.2c: transactions load a page at a time (whole days), filters and search in SQL, desktop table with arrow keys; 50,000-transaction scroll test (Windows: first rows 75 ms, filter 35 ms, 1 slow frame in 2,093). **M3.2 complete.**
- 2026-11-21 M3.2b: split a payment across categories (live "left to assign"), refunds recorded from the original expense (partial allowed, capped at the original).
- 2026-11-21 M3.2a: edit transactions, delete with undo, optional payee, startup data check with a calm banner and a details page.
- 2026-11-21 M3.1c: dashboard, Transactions and Add on the real database (Add saves expenses, income and transfers, with undo); honest empty states; first-transaction acceptance test (Windows 3.6 s, Android 6.2 s). **M3.1 complete.**
- 2026-11-21 M3.1b: encrypted database opened at startup with a no-data-loss error screen; onboarding (currency, first account, starter categories; skippable, no sign-up); Accounts on the real database (live list, register, create/edit form, archive, delete when unused).
- 2026-11-21 M3.1a: account service (create with opening balance atomically), edit/archive/delete-if-unused, live account and activity queries, settings repository.
- 2026-11-21 Redesign R7: QA and functionality preservation report; scroll performance test (glass vs opaque, profile mode).
- 2026-11-21 Redesign R6: 260 ms page transitions, dashboard entrance, crossfading headline figures and animated budget ring (all instant under reduced motion); accessibility sweep tests (tap targets, 200 % text linear and non-linear, screen-reader order).
- 2026-11-21 Redesign R5: wallet cards tinted by account type, account detail with tinted header, budget ring with status counts, two-column desktop layouts for Accounts, account detail and Budgets.
- 2026-11-21 Redesign R4: transaction rows with type-tinted category icons, day headers with daily spending, filter pills; Add screen with most-used categories first, an "All categories" glass sheet and a floating glass save bar.
- 2026-11-21 Redesign R3: dashboard with a dominant balance (`MoneySize.hero`), quick actions that open Add preset to expense/income/transfer, cash-flow summary line, three-zone layout on wide windows.
- 2026-11-21 Redesign R2: Liquid Glass components (`GlassSurface` with reduce-transparency/high-contrast fallback, floating glass navigation bar, glass sheets, `GlassDialog`, `GlassToolbar`, glass toasts), `CategoryIcon`, skeleton loaders, `ErrorState`; glass goldens.
- 2026-11-21 Redesign Phase 1 audit (`docs/REDESIGN_AUDIT.md`); tabular-figure and glass-contrast tests; 360 px goldens.
- 2026-11-21 M1.4: prototype screens on sample data (Dashboard, Transactions with details, Accounts + detail, Budgets, Add transaction), `TransactionTile`, `CategoryBreakdownBar`, `StatGroup`, category icon map, 8 golden images.
- 2026-11-21 M1.3: Centsy logo (concept B "Two-tone C + cent" on Sage), generated Android adaptive/monochrome/legacy icons, Windows icon, SVG/PNG brand files, `CentsyMark` and `CentsyLogo` widgets, asset drift tests.
- 2026-11-21 M1.2: design system: brand tokens (light/dark), explicit contrast-tested colour scheme, Inter 4.1 bundled, `MoneyText`, `AmountInput`, `BudgetProgressBar`, cards, empty state, Pro badge, debug design gallery, golden tests.
- 2026-11-21 M1.1: app shell: Riverpod + go_router, adaptive navigation (bottom bar / rail / sidebar by window width), More sheet, add-transaction route, Android back handling, Ctrl+N and Ctrl+1..8 shortcuts, Windows minimum window size. Uses `material_ui` (ADR-022).
- 2026-11-21 M2.5: `LedgerIntegrityService` (12 checks, ledger-only and full depths) and category management (`CategoryRepository`, Philippine starter categories). App coverage gate (>= 85%, currently 95.6%). **Phase 2 complete.**
- 2026-11-21 M2.4: calculation services: balance sheet (assets, liabilities, net worth, available to spend) and cash flow (income, expenses, net, by category), multi-currency totals that never assume 1:1. SQL/engine parity test (10k transactions) and 100k-posting benchmark.
- 2026-11-21 M2.3: ledger write path: engine drafts + `JournalBuilder` + balanced-by-construction `JournalEntry`. App `LedgerService`/`LedgerRepository`, profile creation with system categories, account creation. UUIDv7 ids, calendar dates, injectable clock. Engine coverage gate (≥ 95%, currently 99.3%).
- 2026-11-21 M2.2: schema v1 (`CentsyDatabase`): 7 tables, CHECK constraints, integrity triggers, enum code converters, v1 schema snapshot, pre-migration guard with encrypted backups, post-migration checks, strict snapshot test. On-device test on the real schema.
- 2026-11-21 M2.2: engine `ledger_enums.dart` (AccountKind, AccountClass, CategoryKind, SystemCategoryKey, TransactionType, TransactionStatus, ClearStatus) with frozen persisted codes.
- 2026-11-21 M2.1: encrypted local database layer: sqlite3mc via `package:sqlite3` hooks, key in platform secure storage, no-data-loss key handling, Drift integration. 15 host tests + on-device persistence tests on Windows and Android.
- 2026-11-21 M2.0: `centsy_engine` money core: `Currency` registry, `Money` (int64 minor units, overflow-checked, currency-safe), exact parsing, `MoneyFormatter`, largest-remainder allocation, BigInt rounding, `ExchangeRate` conversion. 99 tests.
- 2026-11-21 M1.0: pub workspace with `packages/centsy_engine`, strict analyzer settings, `tool/check.ps1` quality gate, git repository.
- 2026-11-21: Phase 0 planning documentation (`docs/`).

### Fixed
- 2026-11-21 Screen readers read side-by-side figures as one unit each ("Net worth, 43,260.00 Philippine Peso"); before, both labels were read before both amounts.
- 2026-11-21 200 % text: budget bar amounts, dashboard hero label and wallet strip overflowed; paired figures were cut off on Android 14 (non-linear text scaling).

### Changed
- 2026-11-21 Redesign R1: typeface Inter → Montserrat 7.222; icons Material Icons → Material Symbols Rounded (`material_symbols_icons`); tokens v2 (savings, glass, motion, icon sizes, heights, shadows); paired figures stack on phones (`StatGroup` 170 px).
- 2026-11-21 M1.4: phone nav label "Activity" for Transactions; `SectionCard` no longer merges content into one screen-reader node.
- 2026-11-21 M1.3: Flutter default launcher and window icons replaced by the Centsy icon.
- 2026-11-21 M1.2: app uses the Centsy theme (light/dark follow the system). Five palette values adjusted for WCAG AA (BRAND_IDENTITY §4b).
- 2026-11-21 M2.4 (schema v1, unreleased): `ledger_entries` gains trigger-maintained `occurred_on`/`is_live` copies and two partial covering indexes; page cache 8 MB (ADR-020). v1 snapshot regenerated.
- 2026-11-21 M2.2: drift/drift_dev pinned to 2.34.0 (ADR-017). `openEncryptedDatabase` now verifies the key and schema version in a preflight isolate, so open failures throw typed exceptions immediately.
- 2026-11-21 M2.1: Android Auto Backup and device-to-device transfer disabled for app data.
- 2026-11-21 M1.0: Android application ID/namespace `com.example.centsy_finance_tracker` → `app.centsy` (placeholder, D-5). App label, Windows binary (`centsy.exe`), window title, and version resources renamed to Centsy. App version → 0.1.0+1.

### Removed
- 2026-11-21 Sample data in the app (providers and "Sample data" tag); it remains as test fixtures only.
- 2026-11-21 Redesign R1: Inter font files.
- 2026-11-21 M1.1: Flutter counter template (`lib/main.dart`, `test/widget_test.dart`).
- 2026-11-21 M1.0: unsupported platform folders `ios/`, `linux/`, `macos/`, `web/` (D-4).
