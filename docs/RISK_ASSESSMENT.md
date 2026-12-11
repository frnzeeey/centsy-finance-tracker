# Centsy — Risk Assessment

Likelihood/Impact: L/M/H. Ordered by severity.

| ID | Risk | L | I | Mitigation | Owner phase |
|---|---|---|---|---|---|
| R-01 | **Ledger integrity bug** corrupts balances (unbalanced writes, bad edits, double counting) | M | **H** | Double-entry L1 invariant; single write path; posting builders hidden behind use cases; property tests; integrity checker blocks sync/upload on failure | 2 |
| R-02 | **Credit card accounting confusion** (purchase + payment counted twice; refunds after payment; statement vs current balance) | M | H | Cards are liability accounts; payments are transfers by construction; explicit "statement balance" vs "current balance" labels; dedicated test suite | 2, 4 |
| R-03 | **Schema migration failure** on user devices loses or corrupts data | M | **H** | Auto-backup before migration; transactional migrations; snapshot-based migration tests for every version; refuse to open newer schemas; no destructive migrations without approval | 2→ |
| R-04 | **Guest→cloud migration** partial upload, duplicates, or data loss | M | H | Profile UUID reused as cloud ID; idempotent upserts by PK + `change_id`; post-upload count/hash/balance verification; local data never deleted; explicit merge choices | 5 |
| R-05 | **Sync conflicts silently overwrite** financial records | M | H | Aggregate-level sync; server-version optimistic concurrency; explicit conflict UI for transactions/accounts; tombstone retention + forced full resync | 5 |
| R-06 | **Entitlement forgery / mis-validation** (revenue loss or paying users locked out) | M | M | Server verification, signed tokens, offline grace, server-side gating of cloud; downgrade never blocks data. Signed tokens, offline grace and the server gate built in M6.2 (ADR-056); store verification and Play notifications built in M6.3 (ADR-057) | 6 |
| R-07 | **Backup/restore failure**: users discover broken backups only when needed | M | H | Manifest + hash; restore-test on creation (open temp copy + integrity check); atomic swap; pre-restore backup; round-trip tests; recovery drills run the full financial audit on every kind of restore (M7.4, ADR-065) | 3 |
| R-08 | **No Windows IAP support** in `in_app_purchase` | H | M | Account-based entitlement on Windows first; MS Store IAP later via platform channel. Decided in M6.4 (ADR-060): a plan bought on Android reaches Windows through the account, checked again when Account is opened; Store IAP later, with Store distribution | 6 |
| R-09 | **Lifetime price (₱299) below yearly (₱499)** undermines revenue; lifetime cloud obligations | H | M | Re-price lifetime; scope to local Pro only | Before 6 |
| R-10 | Drift/SQLite native bundling or SQLCipher issues on Windows | M | M | Spike in M2.1 on both platforms before building on it | 2 |
| R-11 | Scope creep (households, OCR, AI) delays a trustworthy core | H | M | Strict phase gates; household deferred post-1.0; on-device OCR only | All |
| R-12 | Performance at 50k+ transactions (dashboard aggregates, list) | M | M | Indexed aggregates; paging; cached balances only if needed. M7.3 audit (ADR-064): every screen timed at 50k–200k, limits at 50k in the gate (`test/performance/performance_audit_test.dart`); a quadratic register query, a per-start currency rewrite and whole-list builds found and fixed. On a mid-range phone (M7.5, TECNO Camon 40 Pro 5G): cold start 0.35–1.22 s, dashboard 327 ms at 50k, scrolling 50k at 2 % slow frames; the deck's drag rebuilt its cards every frame (fixed) | 3 |
| R-13 | Recurring generation duplicates (multiple devices/restarts) | M | M | Deterministic UUIDv5 IDs + unique occurrence key | 3 |
| R-14 | Multi-currency totals misleading (missing rates) | M | M | Never assume 1:1; show per-currency breakdown; rate date shown | 4 |
| R-15 | Brand/trademark conflict with "Centsy" | M | M | Trademark + store search before public assets | 1 |
| R-16 | Permanent `com.example` app ID shipped | L | H | Fix in M1.0 | 1 |
| R-17 | Single developer bus factor / undocumented decisions | M | M | ADRs + status doc maintained per milestone | All |
| R-18 | **A library reports to its vendor**, against the privacy-first promise (found in N5: Play Billing Library sends Google usage logs while connected) | M | M | Connect to Play only when signed in with a backend (since N5; tested); disclose Play Billing's logging in the privacy policy and Play Data safety; check every new dependency for vendor telemetry in its review; watch the device logs on each device run | 6 |
