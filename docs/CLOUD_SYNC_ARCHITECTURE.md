# Centsy — Cloud Synchronization Architecture

**Status:** Design. Implementation is Phase 5. Guest mode never touches this module.

## 1. Model

- Each device holds a **full local replica**. The server is the **sync hub and ordering authority**, not a source of live reads.
- Unit of sync = **aggregate**: a transaction syncs together with all its ledger entries, a budget with its lines, a recurring template with its lines. This preserves invariant L1 across the network: a half-synced transaction can never exist.
- Transport: HTTPS to Supabase Edge Functions `sync_push` / `sync_pull` (RPC, not raw table writes), so the server can validate L1, ownership, and versions in one place.

## 2. Change capture (client)

Every write in the data layer appends an `sync_outbox` row **in the same SQLite transaction**, holding `change_id` (UUIDv7), entity, id, op, `base_server_version`, full aggregate payload, and HLC timestamp. Outbox rows exist only when `cloud_enabled = 1`. Before that, nothing is queued (migration uploads a snapshot).

Multiple pending edits of the same aggregate are coalesced to the latest payload, keeping the oldest `base_server_version`.

## 3. Push / pull protocol

**Push** (batches of ≤ 200 changes):
```
→ { device_id, schema_version, changes: [{change_id, entity, id, op, base_server_version, payload, hlc}] }
← { results: [{change_id, status: applied|duplicate|conflict|rejected, server_version, reason?}] }
```
- `duplicate`: `change_id` already processed. Treated as success (**idempotent retries**).
- Server validates ownership (RLS + function check), schema, and L1 for transaction aggregates. Invalid input is `rejected` and goes to `sync_conflicts` with a reason. It is never silently dropped.
- Server assigns `server_version` from a per-user monotonically increasing `bigint` sequence.

**Pull:**
```
→ { cursor: last_seen_seq, limit }
← { changes: [...], next_cursor, has_more }
```
The cursor is the server sequence, **not a device clock**. Applying pulled changes happens in one SQLite transaction per batch. Pulled changes do not create outbox rows.

Order per sync cycle: push → pull → push any newly resolved conflicts. Triggers: app start, resume, after local write (debounced 5 s), manual "Sync now", and periodic sync while open.

## 4. Clocks

- HLC (hybrid logical clock: wall time + counter + device id) is stored per change. It is used only to *display* "edited later" and for tie-breaks on low-risk entities.
- Correctness relies on `server_version` comparison, so skewed device clocks cannot cause lost updates.

## 5. Conflict detection and policy

A conflict occurs when a push's `base_server_version` ≠ the current server version for that aggregate.

| Entity | Policy |
|---|---|
| Transactions (+entries) | **Explicit.** Server keeps its version. The client stores both in `sync_conflicts` and shows a "Review conflicts" item: keep mine / keep theirs / keep both (duplicate as new id). Balances shown are the server version until resolved |
| Edit vs delete of a transaction | Explicit, same UI ("deleted on Windows, edited on Android") |
| Accounts | Field-level merge for non-financial fields (name, icon, color, sort) by HLC. `currency_code` and `class` changes are explicit conflicts |
| Categories, settings, budgets, goals, templates | Field-level last-writer-wins by HLC. Reported in sync log, not blocking |
| Account / category deleted while referenced by a new transaction from another device | Deletion is converted to archive. Referential integrity wins |

## 6. Deletion and tombstones

Deletes are soft (`deleted_at`) and sync as ops. Tombstones are retained on the server for **180 days** and locally until acknowledged. A device offline longer than retention is forced into a **full resync** (verify + rebuild), never an incremental merge with missing tombstones.

## 7. Server data model (Supabase Postgres)

- Mirrors the [S] tables, plus `user_id` and `server_version` / `server_updated_at` columns.
- **RLS on every table:** `user_id = auth.uid()`. Edge functions use the user's JWT. The service role is used only in server-side billing/deletion functions and never ships in the client.
- `sync_changes(seq bigserial, user_id, entity, id, server_version, op)` is the pull feed.
- `processed_changes(change_id PK, user_id, result)` is the idempotency ledger (pruned after 30 days).

## 8. Integrity verification

After initial sync and periodically (weekly, or on demand): the client requests a per-table count + ID-hash + per-account balance digest from the server and compares it with local values. A mismatch triggers a targeted re-pull. Repeated mismatch flags the device for full resync and is logged (without financial values).

## 9. Cloud backup (separate from sync)

Encrypted snapshot (same format as local backup, SECURITY_REQUIREMENTS.md §4) uploaded to Storage under `user_id/`. Retention is N = 7 daily + 4 weekly. Restore = download → validate → standard restore flow.

## 10. Test matrix (Phase 5 acceptance)

Android→Windows, Windows→Android, simultaneous edit of the same transaction, offline edits on both then reconnect, delete vs edit, interrupted push (kill mid-batch), duplicate retry of the same batch, guest migration (fresh / existing cloud), reinstall + recovery, clock skew ±2 days, offline > tombstone retention. The server sync functions get their own automated tests against a local Supabase instance.
