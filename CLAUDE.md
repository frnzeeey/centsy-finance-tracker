# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Centsy: a privacy-first, local-first personal finance app in Flutter for **Android and Windows only** (web is out because its 53-bit `int` breaks money handling, ADR-002). It is a pub workspace: the app at the root, and a pure-Dart financial engine in `packages/centsy_engine`. The optional backend (accounts, sync, cloud backup, billing) is Supabase in `supabase/`. A build with no backend defines makes no network calls and has no account features.

## Commands (PowerShell, Windows host)

```powershell
# Full quality gate. Run it before every commit or milestone sign-off.
powershell -ExecutionPolicy Bypass -File tool/check.ps1
```

The gate runs these steps in order: pub get; `dart format --set-exit-if-changed` on lib/test/integration_test/packages; `flutter analyze --fatal-infos` (app) and `dart analyze --fatal-infos` (engine); engine tests with coverage (**≥ 95%**); app tests with coverage, excluding the `benchmark` and `cloud` tags (**≥ 85%** of lib/, generated code excluded); benchmarks alone (`flutter test --tags benchmark --concurrency=1`); and a scan that fails on `double`, `toDouble(` or `num` anywhere in `packages/centsy_engine/lib`.

Running parts of it:

```powershell
flutter test test/features/accounts/account_screens_test.dart           # one file
flutter test test/features/accounts/account_screens_test.dart --plain-name "part of a test name"
flutter test --exclude-tags benchmark --exclude-tags cloud              # app suite
flutter test --update-goldens test/path/to_test.dart                    # regenerate goldens
cd packages/centsy_engine; dart test                                    # engine suite
flutter test integration_test/app_shell_test.dart -d windows            # integration tests
dart run build_runner build                                             # after editing Drift tables/queries
```

Test tags (`dart_test.yaml`): `golden`, `benchmark` (wall-clock timings, run alone), `cloud` (needs a running local Supabase plus `CENTSY_SUPABASE_URL` and `CENTSY_SUPABASE_ANON_KEY`, otherwise skipped).

Local backend (needs Docker): `npx supabase start`, then `flutter run --dart-define=CENTSY_SUPABASE_URL=http://127.0.0.1:54321 --dart-define=CENTSY_SUPABASE_ANON_KEY=<anon key>`. On the Android emulator, use `http://10.0.2.2:54321`. Sign-in codes arrive at http://127.0.0.1:54324. Server tests are run with `npx supabase test db` (pgTAP, `supabase/tests/`). Pulled migrations are applied with `npx supabase migration up`. The README gives the release build command (obfuscation, `android/key.properties`, the production entitlement key, `CENTSY_ENFORCE_LIMITS=true`).

## Architecture

Layers, with dependencies pointing down only (docs/SYSTEM_ARCHITECTURE.md):

- **Engine** (`packages/centsy_engine`, ADR-003): money, the double-entry ledger, posting builders, calculations, recurrence, IDs and time. It has no Flutter, Drift or network imports. **All financial logic belongs here, not in widgets or repositories.**
- **App features** (`lib/features/<feature>/{data,application,presentation}`):
  - `data` holds the Drift repositories.
  - `application` holds the services and use cases that call the engine.
  - `presentation` holds the screens and Riverpod providers.
  - Cross-feature read models and providers live in `lib/features/shared/presentation/`.
- **Wiring:** `lib/app/data_providers.dart` wires every repository and service through Riverpod providers, without code generation (ADR-023). Tests override `databaseProvider` with an in-memory database and `todayProvider` with a fixed date. Test harnesses and fakes for auth, sync server, billing, file dialogs and so on are in `test/support/`.
- **Shell:** `lib/app/` holds the router (go_router), the adaptive shell (bottom nav on compact screens, sidebar on wide ones) and the start-up screens.
- **Design system:** `lib/design_system/` holds the tokens, the theme, the bundled Manrope font (never fetched at runtime) and the components. Goldens cover each theme × width.

### Money and ledger rules (docs/FINANCIAL_ENGINE.md)

- `Money(int minorUnits, CurrencyCode)`. **Never use `double` for money.** Input is parsed from a string straight to minor units. Each currency's exponent comes from a table (JPY 0, KWD 3), so nothing assumes 2 decimals. Arithmetic across currencies throws.
- Every transaction has ≥ 2 ledger entries, and they sum to zero per currency (**invariant L1**). Entries post to an account (asset or liability) or a category (income, expense or system equity). The sign convention is debit-positive.
- Balances and reports are **computed from postings**: there are no stored running balances. Reports read category postings only, so transfers and card payments can't be double-counted. A split is several category postings, not a separate table. A debt is an account plus a `debts` metadata row.
- Callers never build raw entries. They call use-case APIs (e.g. account + amount + categories), and the engine builds the counter-postings.
- Conversion uses exact `BigInt` rationals and rounds half away from zero. Splitting an amount uses largest-remainder allocation. Rates are stored as decimal strings.
- `occurred_on` is a local calendar date. `created_at` and `updated_at` are UTC epoch ms. IDs are UUIDv7, and UUIDv5 for recurring occurrences, so repeated generation is idempotent.

### Database (docs/DATABASE_SCHEMA.md)

- Drift over SQLite3MultipleCiphers (encrypted at rest; `hooks.user_defines` in pubspec). The key is held in secure storage.
- The database is defined in `lib/core/database/centsy_database.dart`. The tables are in `lib/core/database/tables/`. Triggers are in `schema_triggers.drift` and `sync_triggers.drift`.
- **Migration workflow:**
  1. Bump `CentsyDatabase.latestSchemaVersion`.
  2. Run `dart run build_runner build`.
  3. Run `dart run drift_dev make-migrations`.
  4. Implement the migration step.
  5. Run `dart run drift_dev schema generate --data-classes --companions drift_schemas/centsy test/drift/centsy/generated`. The flags are required: without them, older generated schemas lose their data classes.
  6. Add data-preserving tests in `test/drift/centsy/migration_test.dart`.
- **Never edit a released snapshot in `drift_schemas/`.** Destructive migrations need explicit user approval.
- Drift's validation ignores CHECK constraints and triggers. A schema test compares the canonical `sqlite_master` SQL instead, so a trigger change must match the snapshot.
- Before migrating, start-up runs integrity checks and writes an encrypted backup. A database newer than the app is refused and left untouched.

### Sync (docs/CLOUD_SYNC_ARCHITECTURE.md)

- Every device holds a full local replica. The server orders changes; it is not a source of live reads.
- SQLite triggers write to `sync_outbox` in the same transaction as the change, and only while the profile has `cloud_enabled = 1`. Writes of pulled records run under `applying_remote`, which the triggers skip.
- The unit of sync is the aggregate: a transaction with its entries, a budget with its lines. Changes go through the Postgres RPCs `sync_push` and `sync_pull`, which validate L1 on the server too.
- Conflicts are detected with `server_version` (device clocks are not trusted for correctness). Transaction conflicts are shown to the user; low-risk entities merge field by field using HLC stamps.
- Guest mode never touches sync code.

### Logging

- Use `logProblem(what, error, stack)` from `lib/core/logging/problem_log.dart`, never `debugPrint`/`print`. Release log lines carry no error text (ADR-063).

## Project conventions

- Work is organized in milestones (`M7.3`, etc.). A milestone commit updates the docs alongside the code: a new ADR in `docs/ARCHITECTURAL_DECISIONS.md`, plus `IMPLEMENTATION_STATUS.md`, `CHANGELOG.md`, `MASTER_ROADMAP.md` and whichever spec docs changed (TESTING_STRATEGY, SECURITY_REQUIREMENTS, …). The commit subject starts with the milestone ID and lists what changed.
- New dependencies are recorded in the dependency log in `docs/ARCHITECTURAL_DECISIONS.md`. Dependency versions that look odd usually have a reason noted in pubspec.yaml or an ADR (e.g. `flutter_local_notifications` 22.x, ADR-031).
- The analyzer is strict (strict casts, inference and raw types). The lint rules include `require_trailing_commas`, `prefer_single_quotes`, `unawaited_futures`, `avoid_print` and `directives_ordering`.
- `docs/IMPLEMENTATION_STATUS.md` records what exists and the open decisions. Read it before starting a milestone.
