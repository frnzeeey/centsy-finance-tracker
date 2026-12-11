# Centsy — Product Requirements

**Tagline:** Know your money. Own your future.
**Category:** Personal finance management
**Platforms:** Android, Windows desktop
**Primary market:** Philippines (PHP base currency, multi-currency supported)

## 1. Vision

Centsy is a privacy-first, local-first personal finance app. Users can manage their whole financial life for free, offline, and without registering. Paying adds convenience (sync, advanced analysis), never access to one's own data.

## 2. Non-negotiable principles

| Principle | Concrete requirement |
|---|---|
| No forced registration | First transaction can be recorded within 60 seconds of first launch, with no account creation |
| Offline-first | All Free features work with networking disabled |
| Financial accuracy | All money is in integer minor units. Every transaction balances (double-entry) |
| Data ownership | Free users can export (CSV) and back up/restore locally at any time |
| No data hostage | Pro expiry never hides, locks, or deletes existing data |
| Honest monetization | Free limits are documented and shown before they are hit |

## 3. Personas

1. **Mika, 26, salaried employee (Android).** Uses cash, GCash, Maya, one bank, and one credit card. Wants fast entry and "how much can I still spend this month".
2. **Ramon, 38, freelancer (Android + Windows).** Has irregular income and several accounts. Reconciles monthly on a desktop and wants reports and CSV export.
3. **Ana, 45, household manager.** Tracks family budget, loans to relatives, and savings goals. Wants clarity, not complexity.

## 4. Core user jobs (priority order)

1. Record an expense or income in a few taps.
2. Know the balance of each account and the total.
3. See whether spending is within budget this month.
4. Move money between accounts without distorting income/expense figures.
5. Track a credit card: what's owed, what was spent, when it's due.
6. Track savings goals and debts (owed to me / I owe).
7. Review monthly trends and export data.
8. (Pro) Use the same data on phone and PC.

## 5. Functional scope by module

| Module | v1.0 (Free) | Pro | Post-1.0 |
|---|---|---|---|
| Accounts | Cash, bank, e-wallet, savings, credit card, loan, receivable, custom. Opening balance. Archive. History. Reconciliation | Unlimited count | Investment valuation |
| Transactions | Income, expense, transfer, refund, adjustment, splits, search, filter, edit, delete (soft), notes | Attachments synced to cloud | Bank import (CSV/OFX) |
| Categories | Unlimited, 2-level hierarchy, archive | — | — |
| Budgets | Monthly category budgets, progress, overspend alerts | Rollover, custom periods | Envelope mode |
| Savings goals | ≤3 goals, contributions, target date | Unlimited | — |
| Recurring | ≤3 templates, reminders, duplicate-proof generation | Unlimited | — |
| Debts & cards | Loans, money lent, card balances, statement/due dates, repayment history | Payoff projections | — |
| Analytics | Monthly income/expense, category breakdown, cash flow | Year-over-year, custom periods, insights | — |
| Reports | Monthly report | Advanced reports, PDF export | — |
| Data | CSV export, local backup/restore | Cloud backup, multi-device sync | Household sharing (see FREEMIUM_STRATEGY §5) |
| Settings | Currency, date format, theme, notifications, privacy, app lock | Premium themes, dashboard layout | Language (Filipino) |

## 6. Definitions users must never see confused

These are distinct figures with distinct labels everywhere. See FINANCIAL_ENGINE.md §6.

- **Account balance**: money in or owed on one account as of today.
- **Total tracked assets**: sum of asset accounts included in net worth.
- **Available to spend**: sum of asset accounts flagged "spendable" (cash, bank, e-wallet by default).
- **Outstanding liabilities**: total owed on cards and loans.
- **Net worth**: assets − liabilities.
- **Cash flow (period)**: income − expenses in the period. Transfers excluded.

## 7. Non-functional requirements

| Area | Requirement |
|---|---|
| Performance | Cold start < 2 s on a mid-range Android device. Transaction list scrolls at 60 fps with 50,000 transactions. Dashboard computes in < 150 ms at 50k transactions |
| Reliability | No write leaves an unbalanced transaction. Crash during write leaves the database consistent (single SQLite transaction) |
| Durability | Automatic local backup before every schema migration and every restore |
| Accessibility | WCAG 2.2 AA contrast. Screen-reader labels on all controls. Supports 200% text scale. Keyboard navigable on Windows |
| Privacy | No analytics/telemetry by default. Any crash reporting is opt-in and scrubbed of financial data |
| Localization | English at launch. Strings externalized (ARB) from day one. PHP formatting `₱1,234.56` |

## 8. Out of scope for v1.0

iOS, macOS, Linux, web. Bank API aggregation. Investment price tracking. AI chat (Phase 8 adds an on-device assistant that answers from the user's records without an AI service; external AI stays deferred, D-FI-4). Household sharing (deferred, see roadmap).

## 9. Success metrics (post-launch)

- 7-day retention of guests who record ≥ 5 transactions.
- Zero confirmed balance-corruption bugs.
- Free → Pro conversion measured only via store data. No in-app tracking without consent.
