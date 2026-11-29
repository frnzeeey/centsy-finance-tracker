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
| Sensitive data in logs/crash reports | Diagnostics | Redacting logger: no amounts, payees, memos, account names in release logs. Crash reporting opt-in only |
| CSV injection | Exported CSV opened in Excel | Prefix cells starting with `= + - @` with `'` (except signed numeric amount columns, which are written as plain numbers). Also tab and CR. Implemented M3.8a (`CsvWriter`) |
| Supply chain | Dependencies | Dependency review per ADR. Pinned lockfile. Minimal plugins |
| Third-party telemetry from a library | An SDK reporting to its vendor on its own | Found in N5 on the Android emulator: Google Play Billing Library 9.1.0 (through `in_app_purchase_android`) brings Google's `datatransport` and, while connected to Play, sends Google its own usage logs (`firebaselogging.googleapis.com`). Centsy itself has no Firebase or analytics. Since N5 the app connects to Play only when the store is first used, which happens only while signed in with a backend (`PlayBillingStore` connects lazily; tested): a guest, a signed-out launch or opening Settings makes no Play connection. While signed in on Android, Play Billing's logging stays, as with every app that sells through Play: **disclose it in the privacy policy and the Play Data safety form** (Pending in IMPLEMENTATION_STATUS). New dependencies are checked for vendor telemetry in their review |

## 3. Requirements checklist

- [ ] TLS 1.2+ for all network calls. No custom cert overrides.
- [ ] No secrets in the repo. The Supabase anon key is public by design. The service role exists only in server functions.
- [ ] Input validation at the use-case boundary (lengths, amount bounds, enum values) and again server-side.
- [ ] Errors shown to users are generic. Details go to the redacted local log only.
- [ ] Least privilege: Android permissions are only `INTERNET` (Phase 5+), `POST_NOTIFICATIONS`, `USE_BIOMETRIC`, `SCHEDULE_EXACT_ALARM` if needed (justify).
- [ ] Release builds: R8/obfuscation on Android, real signing keys stored outside the repo.
- [ ] Account deletion server function audited. Built in M5.7 (`public.delete_account()`, ADR-052: security definer, deletes only the caller, server tests in `supabase/tests/account_deletion_test.sql`); not yet reviewed by a third party.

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
