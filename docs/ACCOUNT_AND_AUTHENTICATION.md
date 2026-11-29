# Centsy — Optional Accounts & Authentication

## 1. Modes

| Mode | How entered | Capabilities |
|---|---|---|
| **Guest** (default) | First launch. No prompts | Everything in Free + any locally-unlocked Pro (store purchase). No network calls at all |
| **Registered** | User chooses "Sign in to back up & sync" | Cloud backup, multi-device sync, recovery, cross-platform Pro |

Registration is never a modal gate. Entry points are Settings → Account, the sync/cloud-backup screens, and one dismissible dashboard tip after ~2 weeks of use. Settings → Account exists since M5.1b, only in builds with a backend; it shows the privacy notice (`privacy_notice.dart`) before every sign-in.

## 2. Authentication provider

**Supabase Auth** (open-source, Postgres RLS integration), through Supabase's pure-Dart `gotrue` client (ADR-043, M5.1a). Account features exist only in builds given a backend (`--dart-define=CENTSY_SUPABASE_URL` and `CENTSY_SUPABASE_ANON_KEY`); other builds have none and make no network calls.

Methods, in priority order:
1. **Email one-time code (OTP)**. Works identically on Android and Windows and needs no redirect/deep-link handling on desktop. The email carries only the code, never a link (implemented M5.1a).
2. **Google sign-in**. Native on Android. On Windows it uses the system browser + loopback redirect. Deferred from M5.1 to its own milestone (needs OAuth client IDs).
3. Passwords are not offered at launch (lower support burden and phishing risk).

Buying Pro or lifetime needs a signed-in account (M6.3, ADR-057, product-owner decision of 2026-11-28): the purchase is made for the account (Play's obfuscated account id is the SHA-256 of the user id) and recorded for it on the server, so it follows the account to every device.

Tokens: refresh token in platform secure storage (Android Keystore / Windows DPAPI via `flutter_secure_storage`), with the user id and email so the signed-in state shows offline. Access tokens in memory only, refreshed on demand rather than on a timer, so an idle signed-in app makes no network calls. Since M6.2 the plan is checked once for an account that has nothing kept, and again daily only while a paid plan is kept (ADR-056). Since M6.4 opening the Account screen also checks again when the last check is an hour old and the device has no Pro yet (ADR-060), so a plan bought on another device arrives. A refused refresh signs the device out; being offline does not.

## 3. Guest → registered migration

Implemented by `GuestMigrationService` (sync module). Steps, each idempotent:

| # | Step | Failure behaviour |
|---|---|---|
| 1 | Authenticate | Abort. Nothing changes |
| 2 | Detect local profile (`profiles.remote_user_id IS NULL`) | — |
| 3 | Run `LedgerIntegrityService` + create a local backup | Integrity failure blocks migration and shows the report |
| 4 | Check remote: does this user already have a cloud profile? | If yes, go to §4 (merge decision) |
| 5 | Create remote profile **with the local profile's UUID** | Upsert. Retry-safe |
| 6 | Upload all records in dependency order (currencies → accounts/categories → transactions+entries aggregate → rest) in batches, each with a `change_id` | Server dedupes by `change_id` and primary key, so resume continues from the last acknowledged batch |
| 7 | Verify: server returns record counts per table, a hash of IDs, and balances per account. The client compares | Mismatch → do not mark complete. Retry uploads the missing items |
| 8 | Commit sync metadata (cursor, `server_version`s) | — |
| 9 | Set `cloud_enabled = 1`, `remote_user_id` | — |

Local data is **never deleted** after migration. The device simply continues as a synced replica.

## 4. Signing in on a device that already has guest data, when the cloud already has data

User must choose. Nothing is silent:
- **Merge both.** Upload local records alongside cloud records. Accounts with identical name + currency are *offered* for merging (user confirms each). Transactions are never auto-deduplicated.
- **Use cloud data on this device.** Local guest DB is saved as a backup file first, then replaced by a cloud pull.
- **Keep this device local only.** Sign-in is cancelled.

As built (M5.5a data layer, M5.5b screens, ADR-050):
- **Where the choice appears.** Sign-in links nothing (ADR-043), so the choice comes when sync is turned on and the account holds another profile. On screen (M5.5b, `join_account_flow.dart`): a dialog with the three choices; for a merge, a page listing the offered matches, none ticked at first, a subcategory tickable only when its parent combines; then a confirmation saying what is added and kept, a progress dialog while the new database is built, and the reopen. A failure is explained and nothing changes. It is built by `GuestMigrationService` (`lib/features/sync/application/guest_migration_service.dart`) with `MigrationBuilder` (`lib/features/sync/data/migration_builder.dart`).
- **How both choices are built.**
  - The account is read in full (step 4).
  - A new database is built beside this one, which is only read, and checked:
    - every balance is the sum of both sides;
    - every transaction is there;
    - the full data check passes.
  - It is then swapped in on the next open, like a restore. This device's previous database is kept under `backups/`.
  - "Use cloud data on this device" therefore saves the replaced database rather than a `.centsy` file (product-owner choice).
- **Merge both.**
  - This device's records move into the account's profile, and the account's profile settings win.
  - These combine by themselves: the equity categories, and starter categories under their starter name.
  - These are offered one by one: accounts with the same name, kind and currency, and other categories with the same name and type.
  - Accounts with a debt record or reconciliations are not offered.
  - The full data check on this device runs first and blocks the merge on problems (step 3).
- **Keep this device local only** leaves sync off and keeps the user signed in (product-owner choice).
- **Steps 5–9 differ.**
  - The upload is the normal first sync of the new database: its capture triggers queue every copied record.
  - The server-side verification of step 7 (counts, id hash, balances) is not built. The first sync must apply every upload, and refusals show on the Sync card.

## 5. Sign-out

Sign-out keeps the local database (the user is asked: "Keep data on this device?" Yes by default). Choosing "Remove" exports a backup first unless explicitly skipped. As built (M5.1b, M5.3b), sign-out only confirms and always keeps the data; with sync on, syncing pauses until the same account signs in again (edits are still queued). The "Remove" choice is not built yet.

## 6. Account deletion

Settings → Account → Delete cloud account. The screen states plainly:

| Data | What happens |
|---|---|
| Cloud data (Postgres rows, attachments, cloud backups) | Deleted server-side within 30 days. Backups are purged on the same schedule |
| Local data on this device | **Kept** unless the user also chooses "Erase this device" |
| Other signed-in devices | Stop syncing. Their local copies remain on those devices |
| Local backup files the user saved | Untouched (we cannot reach them) |
| Shared household records (post-1.0) | User's membership removed. Shared data stays with the remaining owner |
| Store subscriptions | **Must be cancelled in Google Play / Microsoft Store.** We link to it. Deletion does not cancel billing |

Deletion is performed by a server function using the service role. It is never callable from the client with elevated keys. Data protection: aligns with the Philippine Data Privacy Act (RA 10173) and GDPR-style rights (access via export, erasure via deletion).

As built (M5.7, ADR-052):
- **Settings → Account → Delete account.** A dialog lists what happens. The Delete button works only once the account's email address is typed.
- **Everything on the server goes at once,** not within 30 days. The app deletes the cloud backups through Storage with the user's own token, then calls `public.delete_account()`. That is a security-definer database function, not a service-role function, and it deletes only the caller. It refuses while a backup remains (the app deletes again and retries), then deletes the auth user; the sync data goes with it by cascade.
- **On this device:** sync is unlinked from the account (the data stays, as if never synced), its cloud backup passphrase is forgotten, and the device is signed out.
- **Other devices** are signed out at their next token refresh (at most an hour). Their data stays, still linked to the deleted account; their Sync card offers "Stop syncing with that account" once someone signs in.
- **Not built:** "Erase this device"; the store subscription link (no billing yet). There are no attachments or shared records on the server.
