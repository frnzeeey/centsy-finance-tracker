# Centsy — Security Requirements & Threat Model

## 1. Assets

1. Users' financial records (local DB, backups, cloud copies).
2. Auth tokens.
3. Entitlement integrity (revenue).
4. Backend credentials.

## 2. Threat model (summary)

| Threat | Vector | Mitigation |
|---|---|---|
| Lost/stolen unlocked phone | Physical access | Optional **app lock** (PIN/biometric via `local_auth`), auto-lock timeout, hide amounts in app switcher (Android `FLAG_SECURE` optional) |
| Device file extraction / malware reading app storage | Rooted device, shared Windows user | App-private storage + **database encrypted at rest** (sqlite3mc, ChaCha20-Poly1305, key in Keystore/Credential Manager). Implemented M2.1 (ADR-014) |
| OS auto-backup leaking DB | Android Auto Backup to Google Drive | **Disabled** (`allowBackup=false` + data extraction rules exclude everything). Implemented M2.1 |
| Backup file intercepted | Shared via chat/email | Backups optionally encrypted with a user passphrase (AES-256-GCM, Argon2id KDF). Strong nudge to encrypt. Unencrypted export needs an explicit choice |
| Malicious/corrupt backup restore | Crafted file | Manifest + SHA-256 check, schema version check, open in a temp copy, integrity check, never execute content, size limits |
| Cross-user data access in cloud | API abuse | Postgres **RLS** on all tables. Edge functions re-check `auth.uid()`. No client-side service role |
| Forged Pro entitlement | Patched client, edited cache | Server-verified purchases, Ed25519-signed tokens. Server-side gating for cloud features (the server refuses sync without a valid entitlement, whatever the client claims) |
| Token theft | Malware, logs | Refresh token in secure storage. Never logged. TLS only. Short-lived access tokens |
| Sensitive data in logs/crash reports | Diagnostics | Redacting logger: no amounts, payees, memos, account names in release logs. Crash reporting opt-in only |
| CSV injection | Exported CSV opened in Excel | Prefix cells starting with `= + - @` with `'` (except signed numeric amount columns, which are written as plain numbers) |
| Supply chain | Dependencies | Dependency review per ADR. Pinned lockfile. Minimal plugins |

## 3. Requirements checklist

- [ ] TLS 1.2+ for all network calls. No custom cert overrides.
- [ ] No secrets in the repo. The Supabase anon key is public by design. The service role exists only in server functions.
- [ ] Input validation at the use-case boundary (lengths, amount bounds, enum values) and again server-side.
- [ ] Errors shown to users are generic. Details go to the redacted local log only.
- [ ] Least privilege: Android permissions are only `INTERNET` (Phase 5+), `POST_NOTIFICATIONS`, `USE_BIOMETRIC`, `SCHEDULE_EXACT_ALARM` if needed (justify).
- [ ] Release builds: R8/obfuscation on Android, real signing keys stored outside the repo.
- [ ] Account deletion server function audited.

## 4. Local backup format

`centsy-backup-YYYYMMDD-HHMM.centsy` = ZIP containing:
- `manifest.json`: format version, app version, schema version, created_at, per-table record counts, SHA-256 of the DB file, encryption parameters (if any).
- `centsy.db`: produced by `VACUUM INTO` (consistent snapshot, no WAL).
- `attachments/` (optional).

Restore: validate manifest → verify hash → copy into a temp file → migrate forward if older (refuse if newer than the app) → integrity check → **back up current DB** → atomic swap → reopen. Any failure leaves the current DB untouched.

## 5. Assumptions

- The OS sandbox is intact (non-rooted device or uncompromised Windows account) for baseline protection. Encryption raises the bar but does not defend against a compromised OS while the app is unlocked.
- Supabase platform security (at rest encryption, backups) is relied upon. Cloud data is **not end-to-end encrypted** in v1.0 because server-side L1 validation and support for account recovery need plaintext. E2EE is a documented post-1.0 option (ADR-010).
