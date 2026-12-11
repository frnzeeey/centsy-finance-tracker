# Centsy — Security Requirements & Threat Model

## 1. Assets

1. Users' financial records (local DB, backups, cloud copies).
2. Auth tokens.
3. Entitlement integrity (revenue).
4. Backend credentials.

## 2. Threat model (summary)

| Threat | Vector | Mitigation |
|---|---|---|
| Lost/stolen unlocked phone | Physical access | Optional **app lock** (PIN/biometric via `local_auth`), auto-lock timeout, hide amounts in app switcher (Android `FLAG_SECURE` optional). Implemented M3.9b (ADR-036): PIN as salted PBKDF2-HMAC-SHA256 in secure storage, growing waits after five wrong PINs (never erases data), auto-lock on a monotonic clock, forgotten-PIN recovery through the device's screen lock only if it had one when the PIN was set; "Hide in recent apps" sets `FLAG_SECURE` |
| Device file extraction / malware reading app storage | Rooted device, shared Windows user | App-private storage + **database encrypted at rest** (sqlite3mc, ChaCha20-Poly1305, key in Keystore/Credential Manager). Implemented M2.1 (ADR-014) |
| OS auto-backup leaking DB | Android Auto Backup to Google Drive | **Disabled** (`allowBackup=false` + data extraction rules exclude everything). Implemented M2.1 |
| Backup file intercepted | Shared via chat/email | Backups optionally encrypted with a user passphrase: SQLite3MultipleCiphers ChaCha20-Poly1305, PBKDF2-HMAC-SHA256 600,000 iterations, 8+ characters (ADR-033; replaces the AES-256-GCM + Argon2id first planned). Strong nudge to encrypt. Unencrypted export needs an explicit choice. Implemented M3.8a (service; screens M3.8b) |
| Malicious/corrupt backup restore | Crafted file | Manifest + SHA-256 check, schema version check, open in a temp copy, integrity check, schema must equal the app's (no foreign triggers/views), never execute content, size limits. Implemented M3.8a (ADR-033) |
| Attached file used as an attack (script, program, path tricks) or left readable | A crafted or misnamed file picked as a receipt | Type read from the bytes, never the name: only JPEG, PNG, WebP, GIF, HEIC and PDF accepted (also a CHECK, so a restored backup cannot bring others). Names keep only the last path part, without control characters. Bytes stored inside the encrypted database (no loose copies), SHA-256 checked on every read, 10 MiB and 10 files per transaction. Removing deletes the bytes at once. On screen, picked files are read into memory (never copied to a folder) and refused above 10 MiB before being read in full; PDFs are not rendered, and a readable copy is written only through the system save dialog, where the user chooses. Implemented M4.6a, M4.6b (ADR-042) |
| Cross-user data access in cloud | API abuse | Postgres **RLS** on all tables. Edge functions re-check `auth.uid()`. No client-side service role |
| Forged Pro entitlement | Patched client, edited cache | Server-verified purchases, Ed25519-signed tokens. Server-side gating for cloud features (the server refuses sync without a valid entitlement, whatever the client claims). Built in M6.2 (ADR-056): tokens from the `entitlement` Edge Function, verified on the device with built-in public keys and only for the signed-in account; `sync_push`, `sync_pull`, `sync_digest` and backup uploads check the account's entitlement on the server (switched on at release). M6.3 (ADR-057): Google Play purchases are read from the Play Developer API by the `billing-play` function and recorded only through functions only the service role runs; a purchase made for another account (Play's obfuscated account id) or recorded by one first is refused; purchase tokens are kept only as SHA-256; Play's notifications only trigger a re-read from Play |
| Token theft | Malware, logs, backups | Refresh token in secure storage, never in the database (so never in a backup). Access token in memory only. Tokens, emails and codes are never logged. Release builds accept only `https` backends (ADR-043), and Android allows cleartext only in debug builds, only to the local backend addresses (`src/debug/res/xml/network_security_config.xml`). Short-lived access tokens; a refused refresh signs the device out |
| Sensitive data in logs/crash reports | Diagnostics | One log call, `logProblem` (M7.2, ADR-063): a release build logs only where a problem happened, in fixed words, and the error's type; never its text, so no amounts, payees, memos, account names, emails or tokens. A test keeps `print` and `debugPrint` out of `lib/`. No crash reporting is built in; any added later is opt-in only |
| CSV injection | Exported CSV opened in Excel | Prefix cells starting with `= + - @` with `'` (except signed numeric amount columns, which are written as plain numbers). Also tab and CR. Implemented M3.8a (`CsvWriter`) |
| Supply chain | Dependencies | Dependency review per ADR. Pinned lockfile. Minimal plugins |
| Third-party telemetry from a library | An SDK reporting to its vendor on its own | Found in N5 on the Android emulator: Google Play Billing Library 9.1.0 (through `in_app_purchase_android`) brings Google's `datatransport` and, while connected to Play, sends Google its own usage logs (`firebaselogging.googleapis.com`). Centsy itself has no Firebase or analytics. Since N5 the app connects to Play only when the store is first used, which happens only while signed in with a backend (`PlayBillingStore` connects lazily; tested): a guest, a signed-out launch or opening Settings makes no Play connection. While signed in on Android, Play Billing's logging stays, as with every app that sells through Play: **disclose it in the privacy policy and the Play Data safety form** (Pending in IMPLEMENTATION_STATUS). New dependencies are checked for vendor telemetry in their review |

## 3. Requirements checklist

Reviewed in M7.2 (2026-11-29, ADR-063); evidence and findings in §6.

- [x] TLS 1.2+ for all network calls. No custom cert overrides. *No `badCertificateCallback`, `HttpOverrides` or `SecurityContext` anywhere in `lib/`; Dart's minimum is TLS 1.2. Release builds accept only an `https` backend (`BackendConfig.parse`); Android allows cleartext only in debug builds, only to local addresses.*
- [x] No secrets in the repo. The Supabase anon key is public by design. The service role exists only in server functions. *No key, keystore, `.env` or service account is tracked, or was ever added in git history. `supabase/functions/.env`, `key.properties`, `*.jks` and `*.keystore` are git-ignored. The anon key and entitlement keys come from build settings. `SUPABASE_SERVICE_ROLE_KEY` is read only in `supabase/functions/_shared/play.ts`.*
- [x] Input validation at the use-case boundary (lengths, amount bounds, enum values) and again server-side. *On the device: the engine's `JournalEntry` checks (balanced, non-zero, text limits) and CHECK constraints on every name, memo, payee, note, code, enum and id. On the server: `sync_push` checks shapes, types, sizes (64 KiB a record, 200 changes a push) and transaction balance; the billing functions check product ids and token lengths.*
- [x] Errors shown to users are generic. Details go to the redacted local log only. *Screens map error types to fixed messages (`backup_messages.dart`, `cloud_backup_messages.dart`, sync problems); no exception text reaches a screen. Logs: finding F1, fixed with `logProblem`.*
- [x] Least privilege: Android permissions are only `INTERNET` (Phase 5+), `POST_NOTIFICATIONS`, `USE_BIOMETRIC`, `SCHEDULE_EXACT_ALARM` if needed (justify). *`INTERNET`, `POST_NOTIFICATIONS`, `USE_BIOMETRIC` and `RECEIVE_BOOT_COMPLETED` (reminders survive a restart, justified in the manifest). No exact alarms. Only the launcher activity is exported; the notification receivers are not.*
- [x] Release builds: R8/obfuscation on Android, real signing keys stored outside the repo. *Finding F2, fixed in the build: R8 stated in `build.gradle.kts`, signing from the git-ignored `android/key.properties`, Dart `--obfuscate` in the README's release command. The keystore itself is made in M7.6.*
- [x] Account deletion server function audited. Built in M5.7 (`public.delete_account()`, ADR-052: security definer, deletes only the caller, server tests in `supabase/tests/account_deletion_test.sql`); not yet reviewed by a third party. *Reviewed in M7.2: `search_path` pinned, only `authenticated` may run it, it deletes only `auth.uid()`, refuses while cloud backups remain, and synced records and entitlements go with the user (`on delete cascade`). A third-party review is still open (F4).*

## 4. Local backup format

`centsy-backup-YYYYMMDD-HHMM.centsy` = ZIP containing:
- `manifest.json`: format version, app version, schema version, created_at, per-table record counts, SHA-256 of the DB file, encryption parameters (if any).
- `centsy.db`: produced by `VACUUM INTO` (consistent snapshot, no WAL).
- ~~`attachments/` (optional).~~ Not needed: attachments (M4.6) are stored inside the database, so `centsy.db` carries them, encrypted with the backup passphrase like everything else (ADR-042).

Restore: validate manifest → verify hash → copy into a temp file → migrate forward if older (refuse if newer than the app) → integrity check → **back up current DB** → atomic swap → reopen. Any failure leaves the current DB untouched.

As implemented (M3.8a, ADR-033): the database inside is plain SQLite or encrypted with the passphrase by sqlite3mc (never the device key). Restore is staged beside the current database (size limits, manifest, hash, passphrase, `integrity_check`, row counts, re-key with the device key, migrate forward, schema identical to the app's, data check), then swapped in the next time the database opens. The current file is moved to `backups/centsy.replaced.<time>.db` (newest 3 kept): that move is the pre-restore backup.

On screen (M3.8b, ADR-034): Settings → Your data, and "Restore from a backup" on the start-up error screen when the key is lost or wrong or the file is damaged. Files go only where the user picks with the system dialog (Storage Access Framework on Android, no storage permission). A passphrase is the default; backing up without one needs a deliberate switch and shows a warning that anyone with the file can read it. Passphrases are never stored, logged or shown after typing. Before replacing anything, the user sees when the backup was made and what it holds and confirms. Failures name the cause in plain words and say nothing was changed; file contents and paths are never shown.

## 5. Assumptions

- The OS sandbox is intact (non-rooted device or uncompromised Windows account) for baseline protection. Encryption raises the bar but does not defend against a compromised OS while the app is unlocked.
- Supabase platform security (at rest encryption, backups) is relied upon. Cloud data is **not end-to-end encrypted** in v1.0 because server-side L1 validation and support for account recovery need plaintext. E2EE is a documented post-1.0 option (ADR-010).
- Cloud backups (M5.6, ADR-051) are the exception: each is a `.centsy` file encrypted on the device with the user's cloud backup passphrase before upload, so the server stores bytes it cannot read. The passphrase is kept only in this device's secure storage. Storage policies keep every user in their own folder.
- Sync server (M5.2, ADR-044): the app reaches synced data only through `sync_push` and `sync_pull`, with its own token; the tables are in a schema the API does not serve, granted to no client role, with RLS on. Every record is keyed by the signed-in user. A delete removes the payload from the server at once; deleting the account deletes everything synced.

## 6. Security review (M7.2)

2026-11-29, ADR-063. Each row of §2 and each item of §3 was checked in the code, build files, migrations and Edge Functions.

| # | Finding | Severity | Status |
|---|---|---|---|
| F1 | 25 places logged raw errors with `debugPrint`, which also writes in release builds (logcat). The redacting logger in §2 did not exist. | Medium | **Fixed**: `logProblem` (`lib/core/logging/problem_log.dart`), with tests that release lines carry no error text and that nothing else in `lib/` prints |
| F2 | Release builds were signed with the debug key; R8 was on only as Flutter's default. | High (release) | **Fixed in the build**: signing from the git-ignored `android/key.properties`, R8 stated, README "Releasing (Android)". The keystore is made in M7.6 |
| F3 | The Play notification secret travels in the URL's query string and may appear in platform access logs. A forged notification can at most cause a re-read from Play. | Low | **Fixed in M7.6** (ADR-067): `billing-play-rtdn` checks Pub/Sub's Google-signed OIDC token (signature, issuer, audience, push account, expiry) and takes no secret in the URL |
| F4 | `delete_account()` has not been reviewed by a third party. | Info | Open, for the person |
| F5 | A store build is only as safe as its build settings (production `https` backend, production entitlement key). | Info | Documented in the README release command; checked at M7.6 |

Confirmed in code, no finding:
- **Database at rest:** sqlite3mc with a random key in Keystore / Credential Manager (`database_key_store.dart`).
- **OS backup:** off. `allowBackup=false`, and both the backup and data extraction rules exclude every domain.
- **Tokens:** the refresh token, database key, PIN record, cloud backup passphrase and entitlement token are kept only in secure storage. The access token is held in memory.
- **App lock:** the PIN is stored as salted PBKDF2-HMAC-SHA256 (120,000 iterations, `Random.secure` salt) and compared in constant time. `FLAG_SECURE` can be switched on.
- **CSV:** formula guard on `= + - @`, tab and CR (`CsvWriter`).
- **Cloud:** RLS on every Centsy table; no client role privileges on them; Centsy's schemas are not served by the API; every security definer function pins `search_path`.
  - `supabase/tests/privileges_test.sql` sweeps all of these over the whole database.
- **Edge Functions:** they find the user through the auth server and refuse without a bearer token. The RTDN secret is compared in constant time. Logs carry error codes, not tokens. Play purchase tokens are kept only as SHA-256.
- **Entitlements:** Ed25519 tokens are verified on the device against build-time public keys, and only for the signed-in user.
- **Supply chain:** pinned lockfile; no analytics, crash or Firebase dependency (Play Billing's own logging is disclosed, §2).
