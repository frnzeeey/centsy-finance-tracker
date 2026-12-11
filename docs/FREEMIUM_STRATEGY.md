# Centsy — Freemium Strategy & Entitlements

## 1. Principle

Free must be enough to run one's whole financial life. Pro sells **convenience across devices, depth of analysis, and scale**, never access to one's own data.

## 2. Tiers

| Capability | Free | Pro |
|---|---|---|
| Income/expense/transfer/refund transactions, history, search, filter | Unlimited | Unlimited |
| Accounts (active, non-archived) | **5** | Unlimited |
| Categories, basic monthly budgets | Unlimited | + rollover, custom periods |
| Savings goals (active) | **3** | Unlimited |
| Recurring templates (active) | **3** | Unlimited |
| Debts, credit cards, splits, reconciliation | ✓ (cards/loans count as accounts) | ✓ |
| Dashboard, basic analytics, monthly report | ✓ | + YoY, custom periods, advanced reports, custom dashboard |
| Insights, forecast, assistant, briefings (Phase 8, D-FI-2) | Basic insights, this month's forecast, the on-device assistant, briefings | + advanced insights (year over year, multi-month trends), forecast scenarios and longer windows, briefing history |
| CSV export, local backup/restore, offline, themes (light/dark) | ✓ | + advanced export (PDF/XLSX), premium themes |
| Cloud backup, multi-device sync | — | ✓ (requires registration) |
| Receipt scanning (on the device, Phase 8, D-FI-2) | ✓ no monthly cap (costs nothing to run) | + purchase history and price changes |
| Household sharing | — | Post-1.0 |

### Open decision D-1: account-limit counting
5 accounts is tight for a typical Filipino user (cash, GCash, Maya, bank, card = 5 already). Options:
- (a) 5 including cards/loans (as spec'd).
- (b) **Recommended:** 5 asset accounts + liabilities (cards/loans/receivables) unlimited. That keeps debt tracking (a wellbeing feature) free.
- (c) Raise to 7.
Archived accounts never count.

## 3. Over-limit behaviour (downgrade / expiry)

- All data remains visible, editable, exportable. Transactions can still be recorded in every existing account.
- Only **creating new** items beyond the limit is blocked. The user can archive items to get under the limit.
- Sync stops pushing and pulling. The local replica stays fully usable. A banner explains and offers export/backup.
- Pro-only computed views (YoY, etc.) show an upgrade card. Underlying data is untouched.
- **Implemented (M6.5, ADR-061):** a refused create (account, goal, recurring item) opens the upgrade sheet with the reason, what Pro adds and "Everything you have keeps working on any plan"; on Android it sells right there. The locked reports card and the Sync and Cloud backup cards lead to it. Home shows the cloud-paused banner (Back up to a file, See Centsy Pro) when the plan no longer includes sync or cloud backup while it is on. Pro subscribers switch between monthly and yearly in the app: yearly at once (full price today, the unused month added on), monthly from the next renewal.

## 4. Pricing (proposal, needs validation)

| Plan | Proposed | Note |
|---|---|---|
| Monthly | ₱59 | |
| Yearly | ₱499 (≈ 30% off) | |
| Lifetime Pro | ₱299 (intro) | **⚠ Lower than one year of Yearly.** It will cannibalize subscriptions and cannot fund cloud costs. Recommendation: Lifetime **₱1,299–1,499**, intro ₱999 for the launch window, *local-only Pro* (see §5) |

Validate via competitor scan (PH market) and store price tiers before launch.

## 5. Lifetime entitlement scope

Lifetime unlocks **permanent local Pro**: unlimited accounts/goals/templates, advanced analytics/reports, themes, dashboard customization, on-device OCR.
**Not included forever:** cloud sync, cloud backup, server OCR/AI. These need an active Pro subscription or a separate "Cloud" add-on. Lifetime buyers get a discounted Cloud plan. This is stated plainly on the purchase screen.

Note: receipt OCR can run **on-device** (ML Kit on Android, `Windows.Media.Ocr` on Windows). That removes server cost and the need for usage caps. Recommended.

Household sharing is deferred to post-1.0. It requires a multi-user ledger, permissions, and invite flows, which is a large risk surface. It is not a launch Pro feature.

## 6. Entitlement architecture

```
BillingAdapter (Play / MS Store / none) ─┐
                                         ├─► EntitlementVerifier (server) ─► signed token
Server account entitlement (cloud) ──────┘                                     │
                                                                               ▼
                                     EntitlementService  ◄── cached token (verify signature locally)
                                       can(Feature) / limit(Feature)
```

- **Implemented (M6.1, ADR-055):** `EntitlementService` (`lib/features/entitlements/`) holds the one feature table: Free 5 asset accounts (D-1: cards, loans and receivables don't count), 3 active goals and 3 active recurring templates, and no advanced reports, sync or cloud backup; Lifetime everything on the device (D-3); Pro everything. The gates are in the use cases: account creation and un-archiving, goals, recurring templates, turning sync on and every sync, joining an account, turning cloud backup on and backing up. Listing and restoring cloud backups is always allowed. Screens show the counters ("4 of 5 free accounts") and a PRO badge on Pro features. **Enforcement stays off in the app** (`enforcesLimits: false`) until Pro can be bought (M6.3), because blocking with no way to upgrade would only take features away; `--dart-define=CENTSY_ENFORCE_LIMITS=true` builds the enforced app, and tests cover both. The plan comes from signed tokens since M6.2 (next bullet).
- **Implemented (M6.2, ADR-056):** the server keeps purchases in `centsy_billing.entitlements`; the `entitlement` Edge Function signs `{sub, iat, refresh_after, tiers: [{tier, until}]}` for the caller with Ed25519; the app verifies it with built-in public keys (`--dart-define=CENTSY_ENTITLEMENT_KEYS`), only for the signed-in account, keeps the last token in secure storage and shows the plan in Settings → Account → Plan. Offline: Pro is trusted until the paid period ends or a week after the last check, whichever is first, plus 14 days; lifetime indefinitely. The server refuses sync and backup uploads without an active subscription once its gate is on (with M6.3). Purchases themselves (writing the table) are M6.3.
- **Implemented (M6.3, ADR-057):** Google Play Billing on Android: `centsy_pro_monthly` and `centsy_pro_yearly` (Pro) and `centsy_lifetime` (lifetime), bought only with a Centsy account (decision of 2026-11-28). The `billing-play` Edge Function reads each purchase from the Play Developer API, checks it was made for the account (Play's obfuscated account id is the SHA-256 of the user id), records it and acknowledges it; `billing-play-rtdn` follows Play's notifications (renewal, cancellation, grace, hold, expiry, refund, revocation) by reading the purchase again. Restore purchases on the Plan card. One purchase gives one account. Guest purchases (next bullet) are not built. The limits and the cloud gate switch on at release, once the products exist in Play Console.
- **Feature enum** (`activeAccounts`, `activeGoals`, `activeRecurring`, `advancedReports`, `cloudSync`, `cloudBackup`) maps to tiers in one table in code. No product IDs or `isPro` checks exist outside `EntitlementService`.
- Gates are enforced in **use cases** (e.g. `CreateAccount` checks `limit(accounts)`). The UI reads the same service only to show affordances.
- **Trust:** a purchase is verified server-side (Google Play Developer API / Microsoft Store collections API). The server returns a token signed with Ed25519 (`{entitlements, expires_at, grace_until, device/user binding}`). The client verifies with an embedded public key. A local "isPro" flag is never trusted.
- **Offline:** a valid token works offline until `expires_at + grace` (proposal: 14 days for subscriptions, indefinite for lifetime once verified). After that the app falls back to Free behaviour (§3), never data loss.
- **Guest Pro without registration (Android) — not built; deferred by the product owner on 2026-11-28 (buying needs an account):** the Play purchase token is verified by an anonymous verification endpoint (no user account). The entitlement binds to the Play account and restores via "Restore purchases". Cross-platform Pro (use on Windows) requires registration so the entitlement can follow the user.
- Lifecycle events handled: purchase, restore, renewal, cancellation (active until period end), billing retry/grace (Play grace period honoured), expiry, refund/revocation (Play RTDN → server → token not renewed), lifetime, and monthly ↔ yearly switches (M6.5: the replacement is recorded for the same account, even from a notification alone).

## 7. Windows billing (open risk R-08)

`in_app_purchase` does not support Windows. Options:
1. Microsoft Store distribution + Store purchase APIs via a small platform channel (C++/WinRT `Windows.Services.Store`).
2. Purchase on Android or a web checkout, with the entitlement following the registered account onto Windows.
3. Launch Windows with Pro available via account only (option 2), and add Store IAP later.

**Recommendation:** 3. It ships sooner and keeps one verification path. **Decided in M6.4 (ADR-060):** option 3. Windows gets Pro through the account (opening Account checks again when the last check is an hour old), and Microsoft Store purchases come later.
