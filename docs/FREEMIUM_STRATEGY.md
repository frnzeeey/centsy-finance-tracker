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
| Dashboard, basic analytics, monthly report | ✓ | + YoY, custom periods, advanced reports, insights, custom dashboard |
| CSV export, local backup/restore, offline, themes (light/dark) | ✓ | + advanced export (PDF/XLSX), premium themes |
| Cloud backup, multi-device sync | — | ✓ (requires registration) |
| Receipt OCR | — | ✓ |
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

- **Implemented so far (M3.5): a stub.** `EntitlementService` (`lib/features/entitlements/`) always answers Free and reports limits (`activeGoals`: 3; `activeRecurring`: 3 since M3.6a), but **does not enforce them yet** (`enforcesLimits: false`): nothing can be bought until Phase 6, so blocking would be a dead end. Use cases already call `canCreate`; enforcement is switched on here when billing exists. Tests cover the enforced behaviour. Since M4.5a, `advancedReports` (year over year, custom periods) is a Pro-only feature: `allows` answers whether the tier includes it (always, while not enforced) and `isPro` marks it for a "Pro" label. On screen (M4.5b), the Year and Custom views of Analytics carry the PRO badge with "Open to everyone until Pro is available". Once enforced, a card explaining Pro takes their place. The monthly report always stays free.
- **Feature enum** (`unlimitedAccounts`, `cloudSync`, `advancedAnalytics`, …) maps to tiers in one table in code. No product IDs or `isPro` checks exist outside `EntitlementService`.
- Gates are enforced in **use cases** (e.g. `CreateAccount` checks `limit(accounts)`). The UI reads the same service only to show affordances.
- **Trust:** a purchase is verified server-side (Google Play Developer API / Microsoft Store collections API). The server returns a token signed with Ed25519 (`{entitlements, expires_at, grace_until, device/user binding}`). The client verifies with an embedded public key. A local "isPro" flag is never trusted.
- **Offline:** a valid token works offline until `expires_at + grace` (proposal: 14 days for subscriptions, indefinite for lifetime once verified). After that the app falls back to Free behaviour (§3), never data loss.
- **Guest Pro without registration (Android):** the Play purchase token is verified by an anonymous verification endpoint (no user account). The entitlement binds to the Play account and restores via "Restore purchases". Cross-platform Pro (use on Windows) requires registration so the entitlement can follow the user.
- Lifecycle events handled: purchase, restore, renewal, cancellation (active until period end), billing retry/grace (Play grace period honoured), expiry, refund/revocation (Play RTDN → server → token not renewed), lifetime.

## 7. Windows billing (open risk R-08)

`in_app_purchase` does not support Windows. Options:
1. Microsoft Store distribution + Store purchase APIs via a small platform channel (C++/WinRT `Windows.Services.Store`).
2. Purchase on Android or a web checkout, with the entitlement following the registered account onto Windows.
3. Launch Windows with Pro available via account only (option 2), and add Store IAP later.

**Recommendation:** 3. It ships sooner and keeps one verification path. Decide by Phase 6.
