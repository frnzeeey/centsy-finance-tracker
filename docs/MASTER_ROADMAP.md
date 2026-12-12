# Centsy — Master Roadmap & Implementation Plan

Each milestone is small enough to verify independently. **Exit gate for every milestone:** format + analyze clean, all tests green, IMPLEMENTATION_STATUS.md and CHANGELOG.md updated, and any new dependency logged in ARCHITECTURAL_DECISIONS.md. A failing financial, migration, or integrity test stops progress.

Phases run sequentially. Phase 1 and Phase 2 may interleave only on the engine package (M2.0), because it has no UI dependency.

---
## Phase 0 — Discovery & Planning ✅ (approved 2026-11-21)
Audit, PRD, architecture, schema, engine design, sync, auth, entitlement, brand, design system, risks, ADRs, roadmap.
**Acceptance:** product owner approves the docs and resolves open decisions D-1…D-6 (see IMPLEMENTATION_STATUS).

---
## Phase 1 — Foundation, Brand & Design System

| ID | Milestone | Depends | Acceptance criteria | Tests |
|---|---|---|---|---|
| M1.0 ✅ | Repo hygiene: git, app ID, names, strict lints, remove unused platforms (if approved), workspace with `packages/centsy_engine` | — | `flutter build apk --debug` and `flutter build windows --debug` succeed; title/label "Centsy" | CI script runs format/analyze/test |
| M1.1 ✅ | Core deps (Riverpod, go_router, intl) + app bootstrap + adaptive shell (bottom nav / rail / sidebar) | M1.0 | Resizing a Windows window switches compact↔expanded correctly; Android back behaves | Widget tests per breakpoint |
| M1.2 ✅ | Design tokens, light/dark themes, Inter bundled, `MoneyText`, `AmountInput`, core components | M1.1 | Contrast test passes AA for all text tokens; tabular figures | Goldens (2 themes × 2 widths); contrast unit test |
| M1.3 ✅ | Logo direction chosen → icon + logo assets (Android adaptive + monochrome, Windows .ico) | Approval of direction | Icons render on both platforms | Visual check |
| M1.4 ✅ (built; sign-off pending) | Clickable prototypes on fake data: Dashboard, Add sheet, Transactions, Account detail, Budgets | M1.2 | Product owner review sign-off | Goldens |

---
## Phase 2 — Financial Foundation (most critical) ✅ complete 2026-11-21

| ID | Milestone | Depends | Acceptance criteria | Tests |
|---|---|---|---|---|
| M2.0 ✅ (coverage % not yet measured) | Engine: `Money`, currencies, parsing/formatting, allocation, FX math | M1.0 | No `double` in engine (lint/grep check) | Unit + property tests, ≥95% coverage |
| M2.1 ✅ | **Spike:** Drift + SQLite (+ SQLCipher decision D-2) on Android & Windows | M1.0 | DB opens, writes, reads, survives restart on both platforms; decision recorded | Integration test on both |
| M2.2 ✅ | Schema v1 (accounts, categories, transactions, ledger_entries, profiles, settings, currencies) + migration framework + schema snapshots | M2.1 | FKs on; constraints present; v1 snapshot committed | DB tests; migration test harness |
| M2.3 ✅ | Posting builders + use cases: income, expense, transfer, refund, opening balance, adjustment, split, card purchase/payment | M2.0, M2.2 | Every FINANCIAL_ENGINE §3 row implemented; unbalanced writes impossible through public API | Table-driven + property tests; rollback tests |
| M2.4 ✅ | Calculation services (balances, assets, liabilities, net worth, available, income/expense/cash flow) via SQL + engine parity | M2.3 | SQL vs Dart parity on 10k random dataset | Parity + perf benchmark (100k entries) |
| M2.5 ✅ | Integrity checker + category management (seed defaults, system equity categories, hierarchy, archive) | M2.3 | Corrupted fixtures detected; system categories undeletable | Unit + DB tests |

---
## Phase 3 — Core Application

| ID | Milestone | Depends | Acceptance | Tests |
|---|---|---|---|---|
| M3.1 ✅ | Onboarding + Accounts UI (create, opening balance, archive, detail/register) | M2.5, M1.4 | First transaction possible < 60 s from install, no network | Integration (offline) |
| M3.2 ✅ | Transactions UI: add/edit/delete+undo, splits, search, filters; desktop table + detail pane | M3.1 | 50k transactions scroll smoothly; filters correct | Widget + integration + perf |
| M3.3 ✅ | Dashboard (available, net worth, cash flow, recent, category breakdown chart) | M3.2 | Figures match engine services; labels per PRD §6 | Goldens + parity |
| M3.4 ✅ | Budgets (monthly, lines, progress, overspend alerts) | M3.2 | Refunds/children handled | Engine + widget tests |
| M3.5 ✅ | Savings goals (linked/allocation modes) | M3.1 | Free limit counter shown (enforcement in Phase 6 via service stub) | Unit + widget |
| M3.6 | Recurring templates + idempotent generation + local notifications | M3.2 | No duplicates across restarts; reminders fire on both platforms | Unit + integration |
| M3.7 | Basic analytics + monthly report | M3.3 | Month totals equal engine | Unit + goldens |
| M3.8 | CSV export + local backup/restore (+ optional encryption) | M2.5 | Round-trip equality; corrupt/newer backup rejected safely | DB + integration (both platforms) |
| M3.9 | Settings (currency, date format, theme, notifications, app lock, privacy) | M3.1 | — | Widget |

**Phase 3 exit = Free product feature-complete offline** → internal beta candidate.

---
## Phase 4 — Advanced Financial Features
M4.1 Debts (lend/borrow/repay with interest) · M4.2 Credit card statements, due reminders, available credit · M4.3 Reconciliation · M4.4 Multi-currency accounts + rates + FX transfers · M4.5 Advanced analytics/reports (YoY, custom periods; Pro-gated later) · M4.6 Attachments (local).
Acceptance: each has engine tests for its §3 rows plus UI tests. Credit-card suite passes (R-02).

## Phase 5 — Optional Accounts & Cloud
M5.1 Auth (email OTP, Google) on both platforms · M5.2 Supabase schema + RLS + push/pull functions with server tests · M5.3 Outbox + sync client (no conflicts yet) · M5.4 Conflict detection + review UI · M5.5 Guest migration + merge choices · M5.6 Cloud backup · M5.7 Account deletion · M5.8 Full sync test matrix.
Acceptance: CLOUD_SYNC §10 matrix passes, and guest mode still opens zero sockets when signed out.

## Phase 6 — Monetization
M6.1 ✅ `EntitlementService` + feature table + use-case gates (built and tested enforced; switched on in the app with M6.3, ADR-055) · M6.2 ✅ Verification server + signed tokens (Edge Function, Ed25519, verified on the device; server gate on the cloud built, switched on with M6.3, ADR-056) · M6.3 ✅ Play Billing (subs + lifetime), restore, grace, RTDN (verified and recorded by the server, notifications re-read from Play; limits and cloud gate switch on at release, ADR-057) · M6.4 ✅ Windows entitlement via account: Pro bought on Android arrives when Account is opened; Store IAP later (ADR-060) · M6.5 ✅ Upgrade UX + downgrade behaviour: upgrade sheet where a limit stops something, cloud-paused banner on Home, monthly ↔ yearly switch in the app with Play's replacement modes (ADR-061).
Acceptance: FREEMIUM §3 behaviour verified by tests. Pricing finalized (D-3).

## Phase 7 — QA & Release
Financial audit (independent recomputation on seeded datasets), security review against SECURITY_REQUIREMENTS checklist, performance audit, platform test passes, backup recovery drills, signing (Android keystore, Windows MSIX cert), store listings, privacy policy, release docs. In milestones (ADR-062):

| Milestone | Scope | Needs | Acceptance |
|---|---|---|---|
| M7.1 ✅ | Financial audit: an independent book (`test/audit/`, no engine code) recomputes every screen figure from what three seeded people did over two years, through the app's services | — | Every figure equal on seeds 1–20 (60 people); tampered ledgers that still balance are caught |
| M7.2 ✅ | Security review against SECURITY_REQUIREMENTS: each requirement checked in code and tests, findings fixed or recorded | — | Checklist complete, no open High finding |
| M7.3 ✅ | Performance audit: start-up, large ledgers (50k–200k), memory, the slowest screens; device numbers where a device is at hand | — | PRD §7 budgets met on the host; device numbers recorded or listed for the person |
| M7.4 ✅ | Backup and recovery drills: restore from every schema version with data, damaged and wrong-passphrase files, cloud restore, sync after restore | — | Every drill recovers the same figures (the M7.1 audit after restore) or refuses with its reason |
| M7.5 🟡 | Platform test passes: Android devices and versions, Windows, TalkBack and Narrator, the dock on a device. Checklists ready (`docs/PLATFORM_TEST_CHECKLISTS.md`); every integration test passes on Windows, the Android 7, 15 and 17 emulators and a mid-range phone (PRD budgets met; the deck's drag fixed); a hands-on pass on the phone found and fixed buttons TalkBack could not press, fields hidden behind the Save bar and a restore from Settings that never reopened; the person's passes remain | Devices, the person | Checklists done; findings fixed |
| M7.6 🟡 | Signing and production keys: Android upload keystore, Windows MSIX certificate, production entitlement key, hosted Supabase project and secrets. Upload keystore made and release builds signed with it; MSIX packaging with a local test certificate (the Store signs Store packages), a test package installed; production entitlement key made; hosted project set up (schema, server tests, entitlement function), sign-in by emailed code works end to end (Gmail SMTP, kept for release); Play notifications checked as Pub/Sub signed push (F3); cloud backup space limited for the free Storage (D-FI-8, ADR-069: 3 kept, 100 MiB an account, 800 MiB in all, on the hosted project); Play Console waits for a developer account | The product owner's accounts and secrets | Release builds signed; no debug key (A-3) |
| M7.7 🟡 | Store listings, privacy policy (with the Play Billing disclosure), Data safety, release docs. Drafts in `docs/release/` (policy, Data safety answers, deletion page, listings, release checklist); the in-app privacy notice corrected (codes through Gmail, Play's own logging) | The product owner's decisions | Listings ready to submit |

---
## Phase 8 — Financial Intelligence (after 1.0; approved 2026-12-12)
Plan and audit: `docs/FINANCIAL_INTELLIGENCE_GAP_ANALYSIS.md`. Everything runs on the device; no new backend use. Order and scope per decisions D-FI-1…8.

| ID | Milestone | Depends | Acceptance |
|---|---|---|---|
| M8.1a ✅ | Engine insight rules (`insights.dart`): model, integer statistics, rules; no schema or UI (ADR-068) | — | Table tests per rule incl. insufficient data; deterministic; ≥ 95% coverage |
| M8.1b | `InsightService`, `insight_states` (v13), Insights page, dashboard card, Reports' sentences on the model | M8.1a, 1.0 | Reports goldens unchanged; dismissals survive restarts; 50k benchmark |
| M8.2 | Cash flow forecast: engine, dashboard card, Forecast page with assumptions | M8.1a | Hand-computed fixtures; a range, never false precision |
| M8.3 | Behaviour rules and recommendations, dismiss and acknowledge | M8.1b, M8.2 | Nothing changes without the user saving |
| M8.4a–c | Receipts: OCR spike, parser and tables (v14), capture and review | — | Nothing saved without Confirm; one transaction per receipt |
| M8.5 | Purchase intelligence: products (v15), price history | M8.4 | No comparison across units or unconfirmed matches |
| M8.6 | Deterministic assistant over the app's services | M8.2 | Every figure from a service; unknown questions get help, not guesses |
| M8.7 | Weekly and monthly briefings, local notifications without figures | M8.1b, M8.2 | Figures equal `PeriodReport`; no network |
| M8.8 | Phase 8 QA: the M7.1 audit extended, device passes, 200k performance | All | As Phase 7 |
| (M8.H) | External AI | — | Deferred (D-FI-4) |

---
## Suggested near-term order
M1.0 → M2.0 (engine, can start immediately) → M2.1 spike → M1.1/M1.2 → M2.2–M2.5 → M1.3/M1.4 → Phase 3.
