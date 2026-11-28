# Centsy — Cloud Synchronization Architecture

**Status:** Server built in M5.2 (ADR-044); client built in M5.3a (data layer, ADR-045) and M5.3b (Settings → Account → Sync and automatic syncing, ADR-046); conflict rules and choices built in M5.4a (ADR-047) and their review screen in M5.4b (ADR-048); field-by-field merge in M5.4c (ADR-049); joining an account that holds another device's data in M5.5a (data layer) and M5.5b (screens, ADR-050); cloud backup in M5.6 (ADR-051); account deletion and unlinking in M5.7 (ADR-052); the test matrix in M5.8a (ADR-053; the full resync and integrity digests are M5.8b). Guest mode never touches this module.

## 1. Model

- Each device holds a **full local replica**. The server is the **sync hub and ordering authority**, not a source of live reads.
- Unit of sync = **aggregate**: a transaction syncs together with all its ledger entries, a budget with its lines, a recurring template with its lines. This preserves invariant L1 across the network: a half-synced transaction can never exist.
- Transport: HTTPS to the Postgres functions `sync_push` / `sync_pull` through Supabase's RPC endpoint (`/rest/v1/rpc/…`, not raw table writes), so the server can validate L1, ownership, and versions in one place (ADR-044).

## 2. Change capture (client)

As built in M5.3a (ADR-045): SQLite triggers mark every changed record pending in `sync_outbox` **in the same SQLite transaction** as the change, from every write path, but only while its profile has `cloud_enabled = 1`. Before that, nothing is queued; turning sync on queues every record once (the first upload).

The change (`change_id` UUIDv7, entity, id, op, `base_server_version` = the record's `server_version`, full aggregate payload, HLC) is built from the record when it is pushed, so pending edits of the same aggregate are one change with the latest payload. A sent change is stored on its outbox row and resent unchanged until answered; an edit made while it is in flight is sent next, from the version the answer gives. Writes of pulled records run while `sync_state` holds `applying_remote`, which the triggers skip.

**Unlinking** (M5.7, ADR-052): `SyncStore.unlink` forgets the account a device syncs with when it was deleted, or when the user stops syncing with it from the Sync card. It turns sync off and clears the profile link, the queue, held and settled items, agreed versions, the cursor and every server version, so the data is as if never synced. Turning sync on with any account is then a first upload. It waits for a running sync.

## 3. Push / pull protocol

**Push** (batches of ≤ 200 changes):
```
→ { device_id, schema_version, changes: [{change_id, entity, id, op, base_server_version, payload, hlc}] }
← { results: [{change_id, status: applied|duplicate|conflict|rejected, server_version?, reason?,
               first_status?, server_deleted?, server_hlc?, server_payload?}] }
```
- `duplicate`: `change_id` already processed. The first answer is repeated with `first_status` (**idempotent retries**). A repeated conflict does not resend the server copy; pull for it.
- `conflict`: `base_server_version` is not the server's (null means "new": a record that exists is a conflict, and so is a version for a record the server lacks). The server keeps its version and returns it (`server_version`, `server_deleted`, `server_hlc`, `server_payload`). When that copy is exactly what the device sent (its own change, sent again after the server forgot the answer or after a restore), the client settles it without asking or logging it (M5.8a, ADR-053).
- `rejected` reasons: `change_invalid`, `entity_unknown`, `id_invalid`, `op_invalid`, `base_invalid`, `hlc_invalid`, `payload_invalid`, `payload_too_large` (> 64 KiB), `payload_id_mismatch`, and for transactions `entries_missing`, `entries_too_few`, `entry_invalid`, `unbalanced`. A malformed call (not signed in, no device, schema < 1, not a list, > 200 changes) fails as a whole with an error and stores nothing.
- Server validates ownership (RLS + function check), schema, and L1 for transaction aggregates. Invalid input is `rejected` with a reason, which the client stores in `sync_conflicts`. It is never silently dropped.
- Server assigns `server_version` from a per-user monotonically increasing `bigint` sequence.

**Pull:**
```
→ { since: last_seen_server_version, page_size (1–1000, default 500) }
← { changes: [{entity, id, op, server_version, payload, schema_version, hlc, device_id, server_updated_at}],
    next_cursor, has_more, resync_required }
```
The cursor is the per-user server version, **not a device clock**. Each record appears once, at its latest version. `resync_required` (§6) means the device has missed pruned tombstones or holds a cursor the server never issued. The client fetches every page, then writes them in one SQLite transaction, ordered so that records come after what they point at, each in a savepoint: a record a local rule refuses is kept in `sync_conflicts` (`apply_failed`) and the rest are written. A record with a pending local change is skipped (the push settles it). Pulled changes do not create outbox rows. A deletion carries no payload, so other devices date it by the change's HLC.

Order per sync cycle: push → pull → push any newly resolved conflicts (`SyncService.syncNow`, one at a time). Triggers (M5.3b, ADR-046, `SyncRunner`): app start, resume, sign-in, 5 s after writes pause (when a change is waiting), manual "Sync now", and every 5 minutes while open. No OS background jobs.

## 4. Clocks

- HLC (hybrid logical clock: wall time + counter + device id) is stored per change. It is used only to *display* "edited later" and for tie-breaks on low-risk entities.
- Correctness relies on `server_version` comparison, so skewed device clocks cannot cause lost updates.
- Edits are stamped `max(now, the record's previous stamp)`, so a device whose clock is behind can edit what a device ahead made (M5.8a, ADR-053). Edits that did not see each other and settle by themselves are ordered by their stamps: the device ahead wins them, the same everywhere.

## 5. Conflict detection and policy

A conflict occurs when a push's `base_server_version` ≠ the current server version for that aggregate.

| Entity | Policy |
|---|---|
| Transactions (+entries) | **Explicit.** Server keeps its version. The client stores both in `sync_conflicts` and shows a "Review conflicts" item: keep mine / keep theirs / keep both (duplicate as new id). Balances shown are the server version until resolved |
| Edit vs delete of a transaction | Explicit, same UI ("deleted on Windows, edited on Android") |
| Accounts | Field-level merge for non-financial fields (name, icon, color, sort) by HLC. `currency_code` and `class` changes are explicit conflicts |
| Categories, settings, budgets, goals, templates | Field-level last-writer-wins by HLC. Reported in sync log, not blocking |
| Account / category deleted while referenced by a new transaction from another device | Deletion is converted to archive. Referential integrity wins |

As built in M5.4a (ADR-047): held items carry both sides and their HLC stamps (schema v11). Debts, goal allocations and reconciliations are explicit like transactions; exchange rates, the profile and the other entities settle by the later edit. "Field-level" is record-level: the whole later version wins (the client keeps no common ancestor to merge fields against), except profile settings, which merge per setting by their own `updated_at`. "Keep both" exists for transactions only. A pulled deletion of an account or category still posted to here is applied as archiving and sent back. Settled items are kept 30 days as the sync log. As built in M5.4b (ADR-048): Settings → Account → Sync review shows each held item with this device's current record and the other version side by side, in words with the differing lines marked, the choices it allows (asking first before one that replaces or drops a version), and the log of what settled by itself. As built in M5.4c (ADR-049): "field-level" is now field-level for the entities that settle by themselves. Schema v12 keeps each record's last agreed version (`sync_base`), and a conflict merges three-way against it: a field changed on one side keeps that change, a field changed on both takes the later edit. Budget lines merge by line id. Without an agreed version (records last synced before v12), on a deletion, or when a local rule refuses the merged record, the whole later record wins as in M5.4a. Found by the M5.8a matrix: while a transaction is held, each device shows **its own** version and balances, not the server's as the table says; nothing is lost either way, and the product owner is to confirm which is wanted.

## 6. Deletion and tombstones

Deletes are soft (`deleted_at`) and sync as ops. Tombstones (no payload: a delete removes the data from the server) are retained on the server for **180 days** and locally until acknowledged. A device offline longer than retention is forced into a **full resync** (verify + rebuild), never an incremental merge with missing tombstones.

## 7. Server data model (Supabase Postgres)

As built in M5.2 (ADR-044, migration `supabase/migrations/20261127000000_sync_server.sql`), in schema `centsy_sync`, which the API does not serve:
- `records(user_id, entity, id, server_version, deleted, payload jsonb, schema_version, hlc, device_id, server_updated_at)`: the latest state of each aggregate, one JSON record each (not mirrored tables). Unique `(user_id, server_version)` is the pull feed.
- `user_state(user_id, last_version, pruned_through)`: the per-user version counter and the highest pruned tombstone.
- `processed_changes(user_id, change_id, result)`: the idempotency ledger (pruned after 30 days).
- **RLS on every table** (`user_id = auth.uid()`, read only) and no grants to the client roles: only the two functions reach the data, with the user's JWT. The service role never ships in the client; account deletion is the definer function `public.delete_account()` (M5.7, ADR-052), not a service-role function. Deleting the auth user deletes all of it.

## 8. Integrity verification

After initial sync and periodically (weekly, or on demand): the client requests a per-table count + ID-hash + per-account balance digest from the server and compares it with local values. A mismatch triggers a targeted re-pull. Repeated mismatch flags the device for full resync and is logged (without financial values).

## 9. Cloud backup (separate from sync)

Encrypted snapshot (same format as local backup, SECURITY_REQUIREMENTS.md §4) uploaded to Storage under `user_id/`. Retention is N = 7 daily + 4 weekly. Restore = download → validate → standard restore flow.

As built (M5.6a, ADR-051): always encrypted on the device with the user's cloud backup passphrase, kept in this device's secure storage so backups can run by themselves; the server cannot read them. Private bucket `backups`, names `centsy-backup-YYYYMMDD-HHMMSS.centsy` (UTC). The server allows each user only their own folder, backup names, at most 30 files of 50 MiB, and no overwriting. The app deletes old backups after the new one is confirmed: the newest of each of the 7 latest days with a backup, then of the 4 weeks before. Since M5.6b: turned on in Settings → Account with the passphrase (asked twice, with the warning), Back up now, restore from the account's list (the passphrase asked only when the kept one does not open it), and a daily backup while the app is open (CloudBackupRunner: on start, resume, sign-in and every hour, once per local day per account, 30 minutes after a failure, skipped with a note on the card when the data check finds problems). Deleting the account (M5.7) deletes its backups first, through Storage.

## 10. Test matrix (Phase 5 acceptance)

Android→Windows, Windows→Android, simultaneous edit of the same transaction, offline edits on both then reconnect, delete vs edit, interrupted push (kill mid-batch), duplicate retry of the same batch, guest migration (fresh / existing cloud), reinstall + recovery, clock skew ±2 days, offline > tombstone retention. The server sync functions get their own automated tests against a local Supabase instance: `supabase/tests/sync_server_test.sql` (pgTAP, `npx supabase test db`) and `test/cloud/sync_live_test.dart` (through the API, tag `cloud`).

As built in M5.8a (ADR-053): `test/features/sync/sync_matrix_test.dart` runs every row as two devices ("android" and "windows") writing through the app's services against the server's rules in memory, ending with both agreeing on every synced row, nothing queued or held, and a clean full data check. `test/cloud/sync_matrix_live_test.dart` repeats the rows the real API changes through the local Supabase.

| Row | Unit (`sync_matrix_test.dart`) | Live (`sync_matrix_live_test.dart`) |
|---|---|---|
| Android → Windows | every synced kind exactly, then edits, deletions, new records | `sync_live_test.dart` |
| Windows → Android | new account, subcategory, transactions and a setting from the joined device | `sync_live_test.dart` |
| Simultaneous edit of a transaction | held, not resent; keep mine / theirs / both converge | with clock skew |
| Offline edits on both | nothing lost; different fields of a record combine | |
| Delete vs edit | either order; keep mine / theirs | |
| Interrupted push | applied but answer lost, or never arrived, then the file reopened; a pull cut between pages writes nothing | answer lost, pull cut |
| Duplicate batch | resent unchanged, answered duplicate, no version spent twice; sent again after the server forgot its answers, with or without a newer edit | duplicates |
| Guest migration | fresh (nothing queued before sync is on), merge both, use the account's data | `sync_live_test.dart` (merge) |
| Reinstall + recovery | reinstalled (only the never-synced is lost); restored from an older backup of itself | both |
| Clock skew ±2 days | the device behind edits, deletes and restores what the device ahead made; sequential edits end with the newest; concurrent self-settling edits follow the stamps | edits and a held transaction |
| Offline > retention | stops with `resync_required`, changes nothing, stops asking (full resync: M5.8b) | pgTAP (`resync_required`) |
