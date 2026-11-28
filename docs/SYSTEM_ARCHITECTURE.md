# Centsy — System Architecture

## 1. Overview

```
┌──────────────────────── Flutter app (Android / Windows) ─────────────────────────┐
│ Presentation   adaptive shells (bottom nav ↔ sidebar), screens, widgets          │
│                Riverpod providers expose read models + commands                  │
├──────────────────────────────────────────────────────────────────────────────────┤
│ Application    use cases: RecordExpense, Transfer, PayCard, Reconcile, ...       │
│                EntitlementService gate · validation · orchestration              │
├──────────────────────────────────────────────────────────────────────────────────┤
│ Domain         packages/centsy_engine (pure Dart): Money, Ledger, postings,      │
│                calculations, recurrence, allocation, integrity rules             │
├──────────────────────────────────────────────────────────────────────────────────┤
│ Data           Repositories (interfaces in domain, impl here) · Drift DAOs       │
│                Outbox capture: SQLite triggers, same txn as the change           │
├──────────────────────────────────────────────────────────────────────────────────┤
│ Infrastructure SQLite/Drift · secure storage · notifications · file I/O          │
│                Sync client · Auth client · Billing client (Phase 5/6, optional)  │
└──────────────────────────────────────────────────────────────────────────────────┘
                      │ (optional, Pro/registered only)
                      ▼
          Supabase: Auth · Postgres (RLS, sync_push/sync_pull functions) · billing verify
          · Storage (attachments, encrypted cloud backups)
```

Dependency rule: arrows point down only. The domain depends on nothing. Cloud is a plug-in and the app must run with it absent.

## 2. Repository layout

Pub workspace (Dart ≥ 3.6 workspaces, no extra tooling):

```
centsy_finance_tracker/
├─ pubspec.yaml                 # workspace root + app
├─ packages/
│  └─ centsy_engine/            # pure Dart: money, ledger, calculations (no Flutter)
├─ lib/
│  ├─ main.dart
│  ├─ app/                      # bootstrap, router, adaptive shell, theme wiring
│  ├─ core/                     # db (Drift), ids, clock, logging, errors, l10n
│  ├─ design_system/            # tokens, theme, Centsy components
│  └─ features/
│     ├─ dashboard/  transactions/  accounts/  categories/  budgets/
│     ├─ savings/  recurring/  debts/  analytics/  reports/
│     ├─ backup/  settings/
│     ├─ auth/  sync/           # Phase 5
│     └─ entitlements/          # Phase 6
│        each: domain/ (if feature-specific) application/ data/ presentation/
├─ test/  integration_test/
├─ drift_schemas/               # schema snapshots per version
└─ docs/
```

Credit cards live under `accounts/` (they are accounts) with card-specific screens. The spec's separate `credit_cards/` folder is merged to avoid duplicate logic.

## 3. Key mechanisms

| Concern | Approach |
|---|---|
| State | Riverpod (code-gen optional, decided in M1.1). Streams from Drift `watch()` queries feed providers, so the UI reacts to DB changes, including sync-applied ones |
| Writes | Only via use cases → repository → one Drift `transaction()`; with sync on, triggers mark the changed record pending in the outbox inside that transaction (ADR-045) |
| Navigation | go_router with a `ShellRoute`. The shell picks bottom-nav or sidebar by window width (breakpoints in DESIGN_SYSTEM §6), not by platform |
| DI | Riverpod providers as the composition root. Repositories overridable in tests |
| Errors | Typed `Result`/sealed failures at use-case boundaries. No raw exceptions in UI |
| Time | Injected `Clock` (testable), plus HLC for sync ordering |
| IDs | `IdGenerator` (UUIDv7, UUIDv5 for recurring occurrences) |
| Logging | Structured logger with a redaction policy: amounts, payees, and memos never logged in release |
| Feature flags / entitlements | `EntitlementService.canCreate(Feature.x, count)` and `allows(Feature.x)` (one feature table, ADR-055), checked in use cases and read by UI for affordances. The plan is the signed-in account's server-signed token, verified on the device (ADR-056). Purchases (Google Play on Android) count only once the `billing-play` Edge Function has verified and recorded them (ADR-057); product ids live only in `StoreItem` and the server's catalog, never in UI checks |
| Notifications | Local notifications for bills/recurring/budget alerts. Scheduled from the domain's "upcoming" query |
| Background work | Recurring generation runs on app start/resume (idempotent by deterministic IDs), and sync on start, resume, every 5 minutes and after edits (ADR-046), not in an OS background job. OS jobs are optional later |

## 4. Candidate dependencies (to validate in the milestone that introduces each)

| Need | Candidate | Validation focus |
|---|---|---|
| State | `flutter_riverpod` (+ `riverpod_generator`?) | Riverpod 3 API stability |
| DB | `drift`, `drift_dev`, `sqlite3`/bundled native libs | Windows + Android native lib bundling; SQLCipher option |
| Routing | `go_router` | Shell routes, deep links |
| Charts | `fl_chart` | Accessibility, perf at 12–36 bars |
| IDs | `uuid` | v7 support |
| Formatting | `intl` | PHP locale data |
| Notifications | `flutter_local_notifications` | Windows support level, Android 13+ permission |
| Secrets | `flutter_secure_storage` | Windows DPAPI backing |
| Files | `file_selector`, `path_provider`, `share_plus` | Windows save dialogs |
| Crypto (backups) | `cryptography` (AES-GCM, Argon2id) | Audited, pure Dart fallback speed |
| Cloud | `supabase_flutter` | Windows auth flow, offline behaviour |
| Billing | `in_app_purchase` (Android) | **No Windows support**. See risk R-08 |
| Fonts | Bundled Inter `.ttf` (no runtime `google_fonts` fetch, for offline/privacy) | OFL licence |

Every dependency addition gets a line in ARCHITECTURAL_DECISIONS.md (version, licence, maintenance, why).

## 5. Platform adaptation

Shared: everything below Presentation, plus most widgets.
Adaptive: shell (nav), list ↔ table views, dialogs ↔ bottom sheets, keyboard shortcuts (Windows: `Ctrl+N` new transaction, `Ctrl+F` search, `Ctrl+1..8` sections), hover states, context menus, minimum window size 400×560 (narrow enough to reach the compact layout; set in `windows/runner/flutter_window.cpp`, DPI-scaled), default 1280×800.
