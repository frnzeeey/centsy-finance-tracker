# Centsy — Financial Engine

The financial engine is the most important part of Centsy. It is a **pure Dart package** (`packages/centsy_engine`, see ADR-003) with no Flutter, database, or network dependencies. It is built and tested before any production UI.

## 1. Money representation

- `Money(int minorUnits, CurrencyCode currency)` is an immutable value type.
- **Never `double`.** Parsing user input goes string → integer minor units directly (`"150.75"` → `15075`). Floating-point is never used as an intermediate.
- Currency exponent comes from a currency table: PHP 2, USD 2, JPY 0, KWD 3. Formatting and parsing use the exponent. Nothing is hard-coded to 2 decimals.
- Arithmetic between different currencies throws, so mixing is impossible by construction.
- Range: Dart native `int` is 64-bit (±9.2 × 10¹⁸ minor units). Overflow is checked in `add`/`multiply`. Web is unsupported partly because its `int` is 53-bit.

### Rounding rules
| Operation | Rule |
|---|---|
| Parsing input with too many decimals | Rejected (validation error), not rounded |
| Currency conversion | Exact rational arithmetic (`BigInt`), then round **half away from zero** to the target exponent |
| Allocation (splitting ₱100.00 three ways, interest proration) | **Largest-remainder** allocation, so parts always sum exactly to the whole (33.34 + 33.33 + 33.33) |
| Percentages for display (budget 87.3%) | Computed from integers, rounded for display only. Never stored |

Exchange rates are stored as decimal strings in one spelling (≤ 18 significant digits) and held as `BigInt` fractions, so a rate inverts exactly (ADR-040).

## 2. Ledger model: double-entry

Every financial event is a **transaction** (journal header) with ≥ 2 **ledger entries** (postings).

**Invariant L1:** for each transaction and each currency, `Σ entry.amount_minor = 0`.

Each entry posts to exactly one of:
- an **account** (balance-sheet: asset or liability), or
- a **category** (nominal: `income`, `expense`, or system `equity`).

Sign convention (debit-positive):
- Asset account: `+` = money in.
- Liability account: `−` = more owed. Displayed "amount owed" = `−balance`.
- Expense category: `+` = spending.
- Income category: `−` = earning. Displayed income = `−sum`.
- Equity (system): opening balances, adjustments, FX clearing. **Never in income/expense reports.**

Why double-entry (ADR-004): transfers, card repayments, refunds, and opening balances become impossible to double-count. Reports are derived **only** from category postings, so anything without a category posting (transfers, repayments) is automatically excluded from income and expense.

## 3. Transaction types → postings

`type` is a UX/reporting label. **Balances and totals are computed from postings alone.** The amounts below are in PHP.

| Scenario | Type | Postings |
|---|---|---|
| Spend ₱500 on food from GCash | expense | GCash −500 · Food +500 |
| Salary ₱30,000 into BPI | income | BPI +30,000 · Salary −30,000 |
| Move ₱1,000 BPI → GCash | transfer | BPI −1,000 · GCash +1,000 |
| Card purchase ₱2,000 | expense | Card −2,000 · Shopping +2,000 |
| Pay card ₱2,000 from BPI | transfer (card_payment) | BPI −2,000 · Card +2,000 |
| Refund ₱300 to card | refund (`refund_of_id` → original) | Card +300 · Shopping −300 |
| Opening balance BPI ₱10,000 | opening_balance | BPI +10,000 · ⟨Equity: Opening Balances⟩ −10,000 |
| Opening card debt ₱4,000 | opening_balance | Card −4,000 · ⟨Equity: Opening Balances⟩ +4,000 |
| Balance correction +₱25 | adjustment | Cash +25 · ⟨Equity: Adjustments⟩ −25 |
| Grocery split ₱1,200 | expense | Cash −1,200 · Groceries +1,000 · Household +200 |
| Lend ₱5,000 to Juan | transfer (debt_lend) | Cash −5,000 · Receivable:Juan +5,000 |
| Juan repays ₱2,000 | transfer (debt_collect) | Cash +2,000 · Receivable:Juan −2,000 |
| Juan repays ₱2,000 with ₱100 interest | debt_collect (`DebtCollectionDraft`) | Cash +2,100 · Receivable:Juan −2,000 · Interest income −100 |
| Borrow ₱20,000 | transfer (debt_borrow) | BPI +20,000 · Loan −20,000 |
| Loan payment ₱2,500 (₱500 interest) | expense (debt_repay) | BPI −2,500 · Loan +2,000 · Interest +500 |
| Card annual fee | expense | Card −X · Bank Fees +X |
| Card cashback | income | Card +X · Rewards −X |
| Convert $100 → ₱5,800 | transfer (fx) | USD acct −100 USD · ⟨FX⟩ +100 USD · ⟨FX⟩ −5,800 PHP · PHP acct +5,800 PHP |

Consequences:
- **Credit card double-counting is impossible.** The purchase is the expense. The repayment is a transfer between two balance-sheet accounts.
- **Refunds** reduce the category's net spending in the period the refund occurs (cash-basis, the convention users expect from statements). The `refund_of_id` link is informational (UI: "Refunded ₱300 of ₱2,000").
- **Split transactions** are a transaction with multiple category postings. They reconcile with their parent by L1. There is no separate splits table (ADR-005).
- **Unbalanced input is unrepresentable:** the use-case API takes `(account, amount, categories[])` and builds the counter-postings. Raw entry construction is internal to the engine.

## 4. Dates and status

- `occurred_on` is a **calendar date** (`YYYY-MM-DD`, user's local date) plus an optional local time. Periods (months, budgets) bucket by this date, so travel and timezone changes don't move transactions between months.
- `created_at` / `updated_at` are UTC epoch milliseconds (auditing and sync only).
- Future-dated transactions are "scheduled". **Current balance** includes entries with `occurred_on ≤ today`. **Projected balance** includes all.
- Entry `clear_status`: `uncleared | cleared | reconciled` (per account posting).

## 5. Editing and deletion

- Editing a transaction **atomically replaces its entries** in one SQLite transaction and bumps `version`. Personal finance users expect to fix typos, so we do not use accounting-style reversal entries. Edit history is preserved via the sync change log. A user-visible history view is optional and post-1.0.
- Deletion is soft (`deleted_at`) for transaction and entries together. Deleted rows are excluded from all calculations. Hard purge happens only after sync tombstone retention (CLOUD_SYNC_ARCHITECTURE.md §6).
- Editing or deleting a **reconciled** entry requires explicit confirmation and un-reconciles the related reconciliation (`ReconciliationService.editReconciled` / `deleteReconciled`, ADR-039). An edit keeps an account posting `cleared` when the same account still has a posting of the same amount.

## 6. Calculation services (pure functions over entries)

| Service | Definition |
|---|---|
| `accountBalance(a, asOf)` | Σ entries on `a` with `occurred_on ≤ asOf`, not deleted |
| `totalTrackedAssets` | Σ balances of asset accounts with `include_in_net_worth`, converted to base currency |
| `outstandingLiabilities` | −Σ balances of liability accounts with `include_in_net_worth` (positive figure) |
| `netWorth` | `totalTrackedAssets − outstandingLiabilities` |
| `availableToSpend` | Σ balances of asset accounts with `is_spendable` (default: cash, bank, e-wallet). Shown separately from net worth |
| `income(period)` | −Σ income-category entries in period |
| `expenses(period)` | Σ expense-category entries in period (net of refunds) |
| `netCashFlow(period)` | `income − expenses`. Transfers and equity excluded by construction |
| `budgetUtilization(line, period)` | Σ expense entries in the line's category subtree in period (net of refunds) ÷ limit. `BudgetCalculator` (engine). Lines never overlap, so a budget's total spent counts each posting once. Status: **over** only when spent > limit (exactly at the limit is not a problem), **near the limit** from 80 %, otherwise on track (`BudgetCalculator.statusOf`, also used by the design system's bars and rings). Spending in other currencies is reported per line, not converted, not counted against the limit |
| `savingsProgress(goal)` | Linked account balance (all live postings, like its account card), or Σ live set-asides (see §8). `GoalCalculator` (engine): share saved in basis points, remaining (zero once reached), and with a target date the amount per month to get there: months from this month to the target month, both included, rounded **up** to the minor unit so it is never short. Overdue when the date has passed unreached |
| `creditCardStatus(card)` | `CardCalculator` (engine, M4.2a, ADR-038). Owed = the card's display balance (negative = a credit balance). Available credit = limit − owed (negative = over the limit, by `overLimit`); share used = owed ÷ limit in basis points, rounded down (above 10000 when over; 0 with nothing owed). **Statement**, with a statement day: closed on the latest statement day on or before today (transactions dated on it are on it); statement balance = owed at the end of that day; credited = the card's decreases dated after it (payments, refunds, other credits); left to pay = max(0, balance − credited). New purchases after the statement never add to it. No statement before the card has any transaction on or before that day. **Due date**: the statement's = the first `due_day` after its statement date; with no statement, the next `due_day` on or after today, and everything owed is due. Overdue once the due date has passed with something left to pay. Days past a month's end fall on its last day (31 → Nov 30, Feb 28 or 29) |
| `debtBalance(debt)` | Balance of the debt's backing account (receivable or loan). `DebtCalculator` (engine, M4.1a, ADR-037) over the account's live postings: lent or borrowed = its increases, repaid = its decreases, outstanding = the difference (negative = overpaid), interest = category postings of its repayment transactions (never part of what is owed). Share paid in basis points, rounded down and capped at 10000; days to the due date, overdue once past with something owed; `overpayment(outstanding, payment)` = the part of a payment beyond what is owed, for a warning before saving |
| `monthlyReport(month)` | `ReportCalculator` (engine) over `cashFlow` of the month and the five before it (top-level categories). Per month: income, expenses, net. For the month: category shares in basis points (largest remainder, they add up to 10000; zero or negative categories get 0), each with last month's amount; savings rate (income − expenses) ÷ income in basis points (null without income); spending per day over the days so far (the whole month once over, none before it starts), rounded half away from zero. Other currencies convert at the rate on each month's last day (today for the month under way); without a rate they are listed, not converted. ADR-032, ADR-041 |
| `periodReport(period)` | `ReportPlan` + `PeriodReportCalculator` (engine, M4.5) over `cashFlow` of the dates the plan names: the period, the part so far, the period before (whole months step back by months, other ranges by their length in days), the same dates last year (a month end stays a month end), and chart pieces (day / month / year) each with last year. While under way, comparisons cover only as much as has passed. Categories carry the whole period, so far, previous and last year; daily average over the days passed. Each figure converts at the rate on its last day (today while ahead). ADR-041 |
| `transactionsCsv` | `CsvExportService` (app) writes rows with the engine's `CsvWriter`: one per category line of a single-account transaction (amount = − the category posting), one per account line otherwise (amount = the posting). So each account's rows sum to its balance. Plain amounts (`CsvWriter.amount`, no floating point), formula guard. ADR-033 |

Multi-currency (M4.4a, ADR-040): totals convert at the most recent user-stored rate on or before the as-of date, in either direction (a reverse rate is inverted exactly; `RateBook`). Each foreign part is converted and rounded on its own, then summed. **If no rate exists, the amount is shown per currency, never silently omitted or assumed 1:1:** `ConvertedTotal.known` (base part plus what converts) goes in the figure and `unconverted` is listed beside it. The dashboard converts at today's rates; reports convert each figure at the rate on its last day (ADR-041). Budgets do not convert.

Performance: balances are computed with indexed SQL aggregates (`SUM` grouped by account/category). The engine also defines the same computations in pure Dart for tests, and a parity test asserts that SQL and Dart agree. A cached balance table is added only if profiling shows a need (ADR-006).

## 7. Integrity checker

`LedgerIntegrityService` runs on startup (the ledger checks only, in the background, once the dashboard has its figures; the pass over every posting runs in chunks of 20,000 so screens opened meanwhile do not wait for it, ADR-064), before backup, after restore, before and after migrations, and before guest→cloud upload. It verifies:

1. L1: every non-deleted transaction balances per currency.
2. Every entry references exactly one live account or category.
3. Entry currency equals the account's currency.
4. No orphan entries or orphan transactions (a transaction needs ≥ 2 entries).
5. Recurring occurrence keys are unique.

On failure the app **does not auto-repair**. It reports the issue, blocks sync/upload, and offers export. This makes integrity a tested, observable property.

## 8. Feature-specific semantics

- **Savings goals**: a goal either (a) tracks a linked account's balance, or (b) tracks manual *allocations* (earmarks) that do not move money and do not touch the ledger. Mode (a) is recommended for accuracy. Mode (b) exists because many users save inside one bank account.
- **Recurring** (implemented M3.6a, ADR-030): a template is one expense, income or transfer line plus a `RecurrenceRule` (daily, weekly on chosen weekdays, monthly on a day clamped to month end, yearly; every N; dates only, so daylight-saving changes cannot move an occurrence). Each occurrence has a deterministic ID `uuidv5(template_id, due_date)` and a unique `recurring_occurrence_key`; an existing row, live or deleted, is never written again, so generating twice, after a crash, or on two devices cannot duplicate. `RecurringCalculator` gives the occurrences due from the cursor (`next_due_on`) up to today, at most 100 per run. Automatic templates are recorded on app start/resume; the others stay **due** until the user records (optionally a different amount or date) or skips them. Nothing is stored as "pending" (balances would count it). New, re-scheduled and resumed templates start from today: past occurrences are never filled in.
- **Debts** (implemented M4.1a, ADR-007, ADR-037): a debt is a receivable (owed to me) or loan (I owe) account plus a `debts` row (counterparty, optional yearly rate for reference, due date, notes).
  - **Recording one:** lending or borrowing through an account is a transfer (`debt_lend` / `debt_borrow`). A debt from before Centsy is an opening balance on the debt's account: net worth changes, income and spending do not.
  - **Repayments:** a repayment of a loan is `DebtRepaymentDraft` (interest = expense). A collection on a receivable is `DebtCollectionDraft` (interest = income). Interest is never part of what is owed.
  - **Overpaying** flips the balance's sign. It is recorded as asked, with a warning first, and shown as overpaid.
  - **Not done:** the rate is not used to compute interest (payoff projections are Pro).
- **Reconciliation** (implemented M4.3a, ADR-039): the user enters the statement date (not in the future, not before the last completed one) and balance (display terms). Centsy lists the account's entries not yet reconciled dated on or before it; the user ticks them `cleared`. Cleared balance = reconciled + cleared on or before the date (`ReconciliationProgress`). Completing marks those entries `reconciled` only when the cleared balance equals the statement, or with the difference posted as an `adjustment` on the statement date that the user approves. Cancelling keeps the ticks. Undoing (or unlocking a reconciled transaction) puts its entries back to `cleared`.
- **Budgets**: monthly by default. Limits are per category, and a parent category limit includes its children. Rollover (Pro) carries unused/overspent amounts into the next period as a computed figure. It is not a ledger entry.

## 9. Test requirements (engine)

See TESTING_STRATEGY.md §2. Highlights: a table-driven test for every row of §3, property-based tests that random valid operations keep L1 and keep reports equal to the sum of postings, rounding/allocation edge cases, and multi-currency totals with missing rates.

**Financial audit (M7.1, ADR-062).** An independent book in `test/audit/`, written from this document alone, recomputes every figure the screens show from what seeded people did over two years, and compares. On 60 seeded people it found no difference. If this document and the app ever disagree, the audit fails: change both together.

## 10. Implementation (M2.3, 2026-11-21)

The write path described above is implemented and tested.

```
UI / caller ──TransactionDraft──► LedgerService (app, one DB transaction)
                                     │ loadRefs (live accounts/categories + system categories)
                                     ▼
                       JournalBuilder.build (engine) ──► JournalEntry (balanced by construction)
                                     │
                                     ▼
                       LedgerRepository.insert/replace ──► rows + SQL re-check of L1 ──► commit
```

| Piece | Location | Role |
|---|---|---|
| `TransactionDraft` (sealed) | `centsy_engine/lib/src/ledger/transaction_drafts.dart` | What the user asked for: Expense, Income, Refund, Transfer, OpeningBalance, Adjustment, DebtRepayment, DebtCollection (M4.1a), FxTransfer |
| `JournalBuilder` | `.../journal_builder.dart` | The only place posting signs are decided. Implements every row of §3 |
| `JournalEntry` | `.../journal_entry.dart` | Its constructor rejects unbalanced, zero, < 2 postings and over-long text. **No unbalanced instance can exist** |
| `LedgerRepository` | `lib/features/ledger/data/` | The only writer of `transactions`/`ledger_entries`. Accepts `JournalEntry` only. Re-checks L1 in SQL before commit |
| `LedgerService` | `lib/features/ledger/application/` | Public API: `record`, `edit`, `delete`, `restore`, `adjustBalanceTo` |

Rules as implemented:
- **Drafts use display amounts.** Spending, earning and moving money are positive numbers. For liabilities, opening balances and adjustments mean "amount owed" (`AccountRef.toLedger` negates). Users never see ledger signs.
- **Transfer labels are inferred**, never chosen: to a receivable → `debt_lend`; from a receivable → `debt_collect`; from a loan → `debt_borrow`; to a loan → `debt_repay`; asset → credit card → `card_payment`; everything else (including card → card) → `transfer`.
- **Validation** (`LedgerViolation`): wrong category kind, system category chosen by a user, duplicate category in a split, currency mismatch, same-account transfer, cross-currency transfer (use FX), interest without a category (or a category without an amount), repayment to an asset, collection from anything but a receivable (M4.1a; its interest must be an income category), other-profile or deleted references, refund pointing anywhere but a live expense (or to itself), text limits.
- **Edits** replace all postings atomically and bump `version`. Account postings stay `cleared` when the same account keeps a posting of the same amount; others come back `uncleared` (M4.3a). **Transactions with reconciled postings cannot be edited or deleted** through `LedgerService` (`reconciledLocked`, also checked by `LedgerRepository.replace`); the confirmed path is `ReconciliationService.editReconciled` / `deleteReconciled` (ADR-039).
- **Delete** is soft and undoable (`restore`). Deleting an already-deleted transaction is an error; restoring a live one is a no-op.
- **Clock safety:** `updated_at` is `max(now, previous)`, so a device clock going backwards cannot violate the CHECK or reorder edits.
- **`adjustBalanceTo`** computes the current display balance as of a date and posts only the difference (no transaction when already equal).

## 11. Calculation services (M2.4, 2026-11-21)

| Piece | Location | Role |
|---|---|---|
| `LedgerAggregator` | `centsy_engine/lib/src/calc/ledger_calculations.dart` | Reference aggregation over raw postings (balances as of a date, category sums for a period) |
| `FinancialCalculator` | same | **Shared** combination rules → `BalanceSheet` (assets, liabilities, net worth, available to spend, display balances) and `CashFlow` (income, expenses, net, by category, optional roll-up to parent) |
| `CurrencyTotals` / `ConvertedTotal` / `RateProvider` | `.../calc/currency_totals.dart` | Multi-currency amounts. `total` only when every rate exists (otherwise null); `known` (the base part plus what converts) and `unconverted` (the rest) always. Never 1:1 |
| `ExchangeRate` | `.../money/exchange_rate.dart` | Exact `BigInt` fraction: `convert` (one rounding, half away from zero), `inverse` (exact), `implied(from, to)` (the rate an exchange used, 6 decimals) |
| `RateBook` / `DatedRate` | `.../calc/rate_book.dart` | Stored rates by date: `find(from, to, day)` (most recent on or before, either direction), `on(day)` as a `RateProvider` (M4.4a, ADR-040) |
| `LedgerQueryRepository` | `lib/features/ledger/data/` | Indexed SQL aggregates (ADR-020) |
| `FinancialSummaryService` | `lib/features/ledger/application/` | `balanceSheet(asOf)`, `cashFlow(period, rollUpToParent)` |

Definitions as implemented: assets and liabilities count only accounts with `include_in_net_worth`, and soft-deleted accounts are excluded. Overdrafts and overpaid cards keep their real sign. Available to spend = asset accounts flagged `is_spendable` (default cash, bank, e-wallet). Equity categories never appear in cash flow. Refunds can make a period's expenses negative, and this is shown rather than hidden. A posting to an unknown category is an error, not silently dropped.

Verification: a hand-computed realistic month (incl. the identity net worth = opening equity + net income); SQL ≡ engine parity on 10,000 random transactions (9,000 live, 500 edited) across 5 balance dates and 14 periods, with and without roll-up; benchmark at 50k transactions / 100k postings (host 19 + 3 ms, Android emulator ≤ 78 + 20 ms).

## 12. Integrity checker and categories (M2.5, 2026-11-21)

`LedgerIntegrityService` (`lib/features/ledger/application/`) implements §7. It is read-only and never repairs anything. Reports carry `(kind, table, row id)` only (no amounts or text) and are capped at 100 issues per kind.

| Kind | Detects |
|---|---|
| `unbalancedTransaction` | L1 broken (deleted transactions included: they can be restored) |
| `tooFewPostings` | < 2 postings |
| `orphanPosting` | posting to a missing transaction / account / category |
| `postingToDeletedAccount` / `…Category` | live postings to soft-deleted records |
| `currencyMismatch` | account posting not in the account's currency |
| `copyMismatch` | posting date/live copy ≠ transaction (ADR-020) |
| `crossProfilePosting` | account or category of another profile |
| `missingSystemCategory` | a profile lacks opening/adjustment/FX categories |
| `invalidCategoryNesting` | depth > 2, kind/profile mismatch, system parent |
| `foreignKeyViolation`, `storageCorruption` | SQLite `foreign_key_check` / `quick_check` (full depth). A damaged file is reported, not thrown |

**Depths:** `ledgerOnly` (app start, in the background, never blocking the UI) and `full` (before backups, after restore/migration, before guest→cloud upload; `requireHealthy()` throws `LedgerIntegrityException`). Measured at 100k postings: full 0.7 s (Windows) / 0.8–1.4 s (Android emulator); ledger-only 0.25 s / 0.23–0.52 s. Each check kind has a corrupted-database test, built by disabling the trigger or foreign key that normally prevents it.

**Categories** (`CategoryRepository`, `DefaultCategories`): 16 expense (9 sub-categories) and 8 income starter categories tuned for the Philippines; seeding is idempotent and supports an onboarding selection. Rules: users create income/expense only (equity is system-only); names are unique case-insensitively among live siblings; parents must be live, top-level, user, same kind; a category with children cannot become a child; archiving cascades to children (archived categories still accept postings so old transactions stay editable); delete only when unused by any posting (live or deleted) and childless, otherwise archive. System categories cannot be renamed, archived or deleted.

## 13. Insights (M8.1a, 2026-12-12)

`package:centsy_engine/insights.dart` (ADR-068): `InsightCalculator` turns complete months' `CashFlow`s, budget progress, recent expenses and recurring occurrences into typed `Insight`s. Statistics are integer (`IntegerStats`: median, MAD, basis points, half away from zero). Rules and thresholds: docs/FINANCIAL_INTELLIGENCE_GAP_ANALYSIS.md §5.2 and `InsightThresholds`. Insights are recomputed, never stored; only the user's response to an insight's `key` is (M8.1b).
