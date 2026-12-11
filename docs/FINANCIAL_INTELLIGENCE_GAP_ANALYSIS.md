# Centsy — Financial Intelligence: Audit, Gap Analysis and Plan

**Status:** Accepted (2026-12-12). The product owner approved the recommendations in §11 (D-FI-1…8). M8.1a is built (ADR-068); the rest of Phase 8 follows 1.0.
**Audited at:** commit `3fafe0e` (M7.6 in progress), schema v12, Flutter 3.44.8, Dart ^3.12.2.

---

## 1. Executive summary

- **Where the project is.** Phases 0–6 are built. Phase 7 (release) is under way: M7.1–M7.4 are done, M7.5 and M7.6 are partly done, and M7.7 (store listings, privacy policy) has not started. The product is a complete offline Free app with optional sync, cloud backup and Play Billing.
- **What the brief asks for is mostly new.** None of the six capabilities exists as a feature. They have a strong base, though. The engine already computes like-for-like period comparisons, budget status, goal pace, recurrence dates and projected balances, all in integer minor units. The Reports screen already shows a few "Insights" sentences. Attachments already store receipt images encrypted in the database.
- **Three conflicts with the current product documents need a decision first** (§11):
  1. PRODUCT_REQUIREMENTS §8 puts **AI chat out of scope for v1.0**.
  2. FREEMIUM_STRATEGY §2 makes **receipt OCR and insights Pro-only**. The brief proposes limited receipt scanning and basic insights in Free.
  3. The app is **in release preparation**. A schema change now would ship in 1.0.
- **Free tier.** The backend is a Supabase project on the free plan. Every feature below can be built with **no new backend usage**: intelligence, forecasting, the assistant, briefings and OCR all run on the device. The one backend-facing risk already exists today: cloud backups share **1 GB of Storage across all users** (§6.3). Receipt images would make it worse unless they are kept out of the cloud.
- **External AI is not recommended now** (§7). No provider is both free and acceptable for financial data. Gemini's free tier lets Google use the prompts and lets humans review them. Also, every provider would need a server proxy so the API key stays off the device. The deterministic assistant (Milestone G) covers the example questions with exact figures and works offline.
- **Recommended order:**
  1. Intelligence foundation
  2. Forecasting
  3. Recommendations
  4. Receipts
  5. Purchase intelligence
  6. Assistant
  7. Briefings
  8. External AI (deferred)

  Forecasting moves ahead of receipts because it reuses the same foundation, needs no new dependencies or platform code, and adds no tables. Receipts are the largest and riskiest piece (§9).

---

## 2. What was audited

Code was read, not only documents. The sources:

- **Engine:** `packages/centsy_engine/lib/src/` (calc, ledger, money, time, ids, export).
- **App features:** `lib/features/{analytics,budgets,goals,recurring,attachments,entitlements,ledger,dashboard,shared}`.
- **Database:** `lib/core/database/tables/tables.dart` (schema v12).
- **Backend:** `supabase/` (6 migrations, 3 Edge Functions).
- **Dependencies:** `pubspec.yaml`.
- **Documents:** PRODUCT_REQUIREMENTS, FREEMIUM_STRATEGY, MASTER_ROADMAP, IMPLEMENTATION_STATUS, ARCHITECTURAL_DECISIONS (ADR-042 attachments, ADR-051 cloud backups, ADR-055–061 entitlements and billing, ADR-064 performance), SECURITY_REQUIREMENTS.
- **Official external sources** for quotas and providers: Supabase pricing, Gemini API terms, and the ML Kit and Windows OCR packages on pub.dev.

---

## 3. Feature gap analysis

Legend:

- ✅ implemented and verified (code and tests)
- 🟡 partial
- 🧱 the architecture supports it, but it is not built
- ❌ not built
- ⛔ blocked

### 3.1 Financial intelligence (brief Task 2)

| Requirement | Status | What exists | Gap |
|---|---|---|---|
| Spending by category | ✅ | `LedgerQueryRepository.categorySums`, `PeriodReport.spending` (`CategoryChange`, roll-up to parent) | — |
| Changes against the previous period | ✅ | `ReportPlan` (like-for-like previous period and last year), `PeriodReportCalculator` | Shown as two sentences on Reports, not as insight objects |
| Spending trends (multi-month) | 🟡 | `ReportCalculator.monthly` reads 6 trend months; `cashFlows` reads many periods in one call | No slope or "rising for N months" detection |
| Increasing and decreasing categories | 🟡 | `CategoryChange.previous` / `.lastYear` per category | No ranking of what changed most and no threshold rules |
| Weekly and monthly patterns | ❌ | `cashFlows` accepts any periods | Day-of-week and week-of-month aggregation |
| Merchant spending | 🧱 | `transactions.payee` (free text, ≤ 200); payee search in SQL | Payee normalisation and grouping; no merchant entity |
| Repeated purchases | ❌ | — | Same payee and similar amount at regular intervals |
| Income trends, consistency and irregularity | 🟡 | Income per period and per category | Variability measure and an irregular-income flag |
| Budget near or over | ✅ | `BudgetCalculator` (`nearLimit`, `over`), overspend alerts (M3.4c) | — |
| Budget likely to be exceeded (pace) | ❌ | Daily average spending exists in `PeriodReport` | Pace projection to the period end |
| Repeated budget overruns | ❌ | Budget progress per month | Multi-month history of over-budget months |
| Savings consistency and trend | 🟡 | `GoalCalculator`: `perMonthNeeded`, `monthsLeft`, `overdue`; savings rate in reports | Contribution history trend, estimated completion date from actual pace |
| Upcoming recurring items, recurring totals | ✅ | `RecurringCalculator`, `RecurrenceRule`, dashboard "Coming up", reminders | — |
| Increasing recurring obligations | ❌ | Templates have amounts but no amount history | Read from the occurrences' transactions (they carry the template id) |
| Overlapping or forgotten subscriptions | ❌ | — | Heuristics over recurring templates and repeated payees |
| Unusual transactions, duplicate-looking ones | ❌ | — | Explainable rules (§5.2) |
| Insight objects (type, evidence, period, confidence) | ❌ | Reports' sentences are built in the **presentation layer** (`analytics_view_model.dart`) | An engine model; the existing sentences should move onto it |
| No duplicate insights on every open; dismissal | ❌ | — | Insight state persistence (§8) |

### 3.2 Receipts and purchase intelligence (Tasks 3, 9)

| Requirement | Status | What exists | Gap |
|---|---|---|---|
| Store a receipt image securely | ✅ | ADR-042: bytes in the encrypted DB, type read from content, SHA-256, 10 MiB cap, removed with the transaction after 30 days | — |
| Import an image (Android picker, Windows dialog) | ✅ | `file_picker` (no storage permission) | — |
| Camera capture in the app | ❌ | ADR-042 deliberately did **not** add `image_picker` (the Android picker offers recent camera photos) | A new dependency and the camera permission, or keep the picker |
| Crop, rotate, quality check | ❌ | — | Rotate and crop in Dart (works on both platforms); blur and size checks |
| Image compression | ❌ | Bytes are stored unchanged ("never changed", ADR-042) | Downscale and re-encode **before** storing (the stored bytes stay unchanged) |
| OCR | ❌ | — | Android ML Kit, Windows `Windows.Media.Ocr` behind one interface (§7.1) |
| Field extraction (merchant, date, lines, VAT, discounts, total) | ❌ | `DecimalText` parses amounts to minor units with no `double` | A deterministic receipt parser in the engine, tested on a fixture corpus of PH receipts |
| Review screen, uncertain fields, manual fallback | ❌ | The Add form and split editor | A new review screen; the manual path is the existing Add form |
| One expense transaction per receipt, linked | 🧱 | Splits already produce several category postings from one transaction | `receipts` table and link; receipt lines are **never** postings |
| Duplicate receipt prevention | 🧱 | Attachment SHA-256 | Image-hash match plus a (merchant, date, total) match against existing expenses |
| Item-level history, price change, normalisation | ❌ | — | `products` plus user-confirmed matching (§8) |
| Cloud upload of images | ⛔ by design | `attachments.remote_key` / `upload_state` columns exist; byte upload was never built | Kept off: the free plan's 1 GB of Storage is shared by every user (§6.3) |

### 3.3 Forecasting (Task 4)

| Requirement | Status | What exists | Gap |
|---|---|---|---|
| Current balances, spendable accounts | ✅ | `balanceSheet(asOf)`, `accounts.is_spendable`, `include_in_net_worth` | — |
| Future-dated transactions | ✅ | `balanceSheet(asOf: null)` = the projected position including them | — |
| Scheduled recurring items in the window | ✅ | `RecurrenceRule` produces occurrence dates; `next_due_on` cursor | Turn them into dated cash movements per account |
| Card payments due | ✅ | `CardCalculations` (statement, due date, amount due) | Feed them into the projection |
| Historical spending baseline | 🟡 | Daily average spending | A range (typical low and high) from past months (§5.3) |
| End-of-week and end-of-month balance, low-balance warning, budget exhaustion date, goal completion estimate | ❌ | — | The forecast engine (§5.3) |
| Shown assumptions, user-adjustable inclusion | ❌ | `app_settings` key-value store | Forecast preferences (no new table) |

### 3.4 Behaviour analysis and recommendations (Tasks 5, 6)

All ❌. They are rules over the §3.1 insights, plus **dismiss** and **acknowledge**. Nothing is ever changed automatically. A suggested action at most opens the existing budget or goal sheet, already filled in, for the user to save.

### 3.5 Assistant (Task 7)

| Requirement | Status | Note |
|---|---|---|
| Spending, comparisons, top category, upcoming payments, goal saving needed | 🧱 | Every figure already has an engine or service source (§5.5) |
| "Can I afford ₱5,000?" | 🧱 | Needs the forecast (M8.2) to show available-to-spend minus obligations before the next income |
| Natural-language parsing | ❌ | A deterministic intent parser, English first |
| External LLM phrasing | ⛔ (deferred, §7.2) | — |
| History deletion | — | Not needed if conversations are not stored (recommended) |

### 3.6 Briefings (Task 8)

| Requirement | Status | Note |
|---|---|---|
| Weekly and monthly figures | 🧱 | `PeriodReport` covers any period, with comparisons |
| Local scheduling and notifications | ✅ infrastructure | `flutter_local_notifications` (ADR-031) and the reminder scheduler, privacy channel |
| Briefing screen, preferences | ❌ | — |

### 3.7 Entitlements (Task 11)

✅ One feature table in `EntitlementService`, signed Ed25519 tokens, use-case gates, upgrade sheet. New features become new `Feature` rows. No `isPro` checks are spread through the code. Limits on on-device features can only be counted on the device: today's account, goal and recurring limits work the same way. The tier is trusted because the token is signed.

---

## 4. What must be preserved

- **Money rules.** `Money(int, CurrencyCode)`, no `double`/`num` in the engine (the gate scans for it), BigInt-rational conversion, largest-remainder allocation. Statistics in §5 use integers and rationals only.
- **The ledger.** Postings stay the only source of balances and reports, and L1 holds. **Receipt lines never post.** Insights and forecasts are computed, never stored as financial figures.
- **Offline and guest mode.** Every new feature works with no account and no network. Guest mode opens zero sockets (Phase 5 acceptance).
- **Performance budgets** (PRD §7, ADR-064). Dashboard < 150 ms at 50k transactions. Intelligence must stay off the dashboard's critical path and be benchmarked (`benchmark` tag) at 50k–200k.
- **Over-limit behaviour** (FREEMIUM §3). Nothing that exists is ever hidden or locked.
- **Existing Free features.** Reports' current insight sentences, budget alerts and attachments stay Free.
- **The sync and server rules.** Any synced table needs `SyncRowColumns`, outbox triggers, `sync_push` validation and pgTAP tests (§8.3).
- **Migration workflow and released snapshots** (CLAUDE.md). There are no destructive migrations in this plan.
- **Logging.** Use `logProblem` only. OCR text, receipt contents and assistant questions are never logged.

---

## 5. Proposed architecture

### 5.1 Placement

CLAUDE.md requires that **all financial logic belongs in the engine**. So the "Financial Intelligence Engine" is a new **library inside `centsy_engine`** (`lib/src/insights/`, exported from a separate `package:centsy_engine/insights.dart`). It is not a new package and not app code. It inherits the gate: no `double`, ≥ 95% coverage, no Flutter or Drift imports. It consumes the existing calculators and **does not re-derive** balances or cash flow.

```
packages/centsy_engine/lib/src/
  insights/     Insight model, rules, statistics (median, MAD on ints), detectors
  forecast/     ForecastCalculator: scheduled flows + baseline range
  receipts/     ReceiptParser (OCR text → draft), ReceiptReconciler, product name normaliser
  assistant/    Intent parser (text → typed Query), answer templates
lib/features/
  insights/     application: InsightService (reads services, calls engine); data: insight state repo; presentation
  forecast/     application + presentation (dashboard card, Forecast page)
  receipts/     data (repos, OcrProvider impls), application, presentation (capture, review)
  assistant/    application (query executor over services), presentation
  briefings/    application, presentation, scheduler (reuses the reminder scheduler)
```

*Alternative rejected:* a separate `centsy_intelligence` package. It would mean a second coverage gate and a second double scan, for no real isolation benefit.

### 5.2 Insights

- **Model.** An `Insight` has:
  - `key`: a deterministic id built from `type + subject + period`, e.g. `category_rising:groceries:2026-11`.
  - `type`, `severity` (info / notice / attention), `period` and `comparedWith`.
  - `figures`: typed `Money` and basis points, never pre-formatted text.
  - `evidence`: category ids, transaction ids and the months used.
  - `reliability`: how many months and transactions it rests on.
  - `generatedFor`: the date it was computed for.
- **The text is built in presentation** from the typed figures, as today. So the wording can change (and be localised) without changing what was detected.
- **Rules are explicit and table-tested.** Each has minimum data, below which it says nothing (e.g. ≥ 3 complete months and ≥ 6 transactions in a category). "Unusual" is median + k × MAD over the trailing 6 months, plus an absolute floor. Duplicate-looking is the same account, amount and normalised payee within 2 days. The wording never says "fraud".
- **Reproducible.** Same ledger plus same `today` gives the same insights. They are recomputed, not stored. Only the user's *response* is stored (dismissed or acknowledged, keyed by `key`), so a dismissed insight stays dismissed and nothing repeats on every open.
- **Cost.** One `cashFlows` call over about 7 months plus one grouped query for payees and amounts. It runs after first paint, not inside the dashboard's figures. Benchmark: < 300 ms at 50k transactions on the host.
- **The existing Reports sentences** move onto this model (same wording; the golden and widget tests are kept as regression tests).

### 5.3 Forecast

- **Window:** today to the end of the week or month (or a chosen date ≤ 90 days ahead).
- **Inputs:**
  - The current balances of the **included** accounts. The default is the spendable accounts; the user can change this.
  - Future-dated transactions already recorded.
  - Recurring occurrences in the window (expenses always counted; income only when the user marks that template as expected).
  - Card amounts due.
  - A discretionary baseline.
- **Baseline as a range.** Per day remaining, use the spending of past comparable months on the same days, excluding recurring occurrences so nothing is counted twice. The low, typical and high values come from the 25th, 50th and 75th percentiles over ≥ 3 months. With fewer months the forecast says so and shows only scheduled items.
- **Outputs:**
  - End balance as a low–high range.
  - The first date the low line crosses zero or the user's threshold (the low-balance warning).
  - Budget exhaustion date per line, from the pace.
  - Goal completion date from the actual contribution pace (next to `GoalCalculator`'s required pace).
- **Every forecast lists its assumptions:** the accounts used, the items included, the months of history used, and that expected income is not counted unless marked.

### 5.4 Receipts

- **Pipeline:**
  1. Capture or import.
  2. Normalise: rotate, crop, and downscale to ≤ 1600 px long edge, JPEG q≈80 (typically 150–400 KB).
  3. `OcrProvider.recognize(bytes) → OcrResult(lines with boxes, confidence)`.
  4. `ReceiptParser` (engine, pure) → `ReceiptDraft` with a confidence per field.
  5. `ReceiptReconciler` checks that `Σ lines − discounts + tax (if exclusive) = total`.
  6. Review screen.
  7. Confirm → **one** expense transaction through the existing `JournalBuilder` (or link to an existing one) plus the `receipts` and `receipt_lines` rows plus the image as an attachment, all in **one DB transaction**.
- **Philippine specifics** go in the parser fixtures: VAT-inclusive totals ("VATable Sales", "VAT 12%", "VAT-Exempt"), senior and PWD discounts, "Less: Discount", and thermal-paper noise.
- **Integrity rules:**
  - The receipt's confirmed total equals the linked transaction's amount.
  - Editing the transaction's amount afterwards marks the receipt "doesn't match" rather than rewriting either.
  - Deleting the transaction soft-deletes the receipt with it, and undo restores both.
- **Quantities are integers in thousandths** (`quantity_milli`), so 1.25 kg is stored as 1250. Unit price comparisons use the engine's rationals.

### 5.5 Assistant (deterministic first)

Question → `IntentParser` (engine, pure: keywords, date phrases such as "this month", "last week" or "in October", category and account names matched against the user's own lists, amounts via `DecimalText`) → a typed `Query` → `QueryExecutor` (app: calls the existing `ReportService`, `FinancialSummaryService`, budget, goal, recurring and forecast services) → a typed `Answer` (figures plus the scope used plus caveats plus links to screens) → template text.

- An unrecognised question gets a list of what can be asked. It is never a guess.
- **Every figure comes from a service.** The assistant code contains no arithmetic beyond formatting.
- Conversations are **kept in memory only**, not stored, so there is no history table and nothing to delete or sync.

---

## 6. Backend free-tier feasibility

### 6.1 Current backend

- **Project:** hosted Supabase project, Singapore, **free plan** (ADR-067).
- **In use:**
  - Postgres (sync, billing tables)
  - Auth (email codes through Gmail SMTP)
  - Storage (the `backups` bucket)
  - three Edge Functions: `entitlement`, `billing-play`, `billing-play-rtdn`
- **Calls happen only while the app is open and signed in with sync or backup on.** No OS background jobs (ADR-046).

### 6.2 Free-plan limits (supabase.com/pricing, checked 2026-12-12; most apply to the whole organisation)

| Resource | Free limit |
|---|---|
| Database | 500 MB |
| File storage | 1 GB (50 MB per file) |
| Egress | 5 GB + 5 GB cached |
| Edge Function invocations | 500,000 / month |
| Monthly active users (auth) | 50,000 |
| Inactivity pause | After 1 week |
| Active projects | 2 |

### 6.3 Impact of this plan

| Feature | Backend use | Verdict |
|---|---|---|
| Insights, recommendations, forecast, assistant, briefings | **None** (on the device) | ✅ |
| On-device OCR | None | ✅ |
| Insight dismissals (if synced) | A few small rows per user, through existing sync | ✅ negligible; local-only recommended at first |
| Receipt data rows (if synced) | ~0.5–2 KB per receipt; 30 receipts a month ≈ 0.7 MB a year per user | ✅ within 500 MB for hundreds of users; decide later (§11 D-FI-5) |
| Receipt **images** in the cloud | 150–400 KB each; 30 a month ≈ 100 MB a year per user | ⛔ **not compatible**: 10 such users would fill 1 GB |
| External AI | An Edge Function proxy per question, plus a paid or privacy-unacceptable provider | ⛔ deferred (§7.2) |

### 6.4 Existing risks found (not caused by this plan)

- **Q-1: Storage shared by all cloud-backup users.** Retention keeps up to 11 backups per user (7 daily + 4 weekly; server cap 30). A 20 MB database makes about 220 MB per user, so **about 5 Pro users can fill the free 1 GB**. Receipt images stored as attachments inside the database grow every backup and make this much worse.
  - Options before launch:
    - keep fewer backups (e.g. 3);
    - add a per-user byte cap on the server;
    - exclude attachment bytes from cloud backups.
  - Recommendation: a per-user byte cap (e.g. 100 MB) and 3 kept backups, plus a "receipt images aren't in cloud backups" choice once receipts ship. Paid Storage would break the brief's constraint.
  - **Fixed (2026-12-12, ADR-069):** 3 kept backups, 100 MiB an account, and every upload refused once all accounts together reach 800 MiB. The hosted project gets the migration before release.
- **Q-2: Inactivity pause.** The hosted project already paused once (ADR-067). With real users this is unlikely, but a paused project stops sign-in and sync until it is restored. Sync and backup already fail softly (offline-style problems), so local use is unaffected.
- **Q-3: Egress.** Daily backups are uploads, which count as ingress. Restores and full resyncs are downloads. At 5 GB a month the margin is fine for an early user base, but it is not unlimited. Add usage monitoring to the M7 release checklist.

---

## 7. Provider evaluation

### 7.1 OCR

| Option | Android | Windows | Offline | Cost | Privacy | Verdict |
|---|---|---|---|---|---|---|
| Google ML Kit Text Recognition v2 (`google_mlkit_text_recognition`) | ✅ (bundled Latin model, about 4 MB per ABI) | ❌ (Android and iOS only) | ✅ | Free | On the device. ML Kit may send anonymous usage metrics: verify and disclose in Data safety | **Android choice** |
| `Windows.Media.Ocr` (WinRT, built into Windows 10+) | — | ✅ | ✅ | Free | On the device | **Windows choice**, through a small C++/WinRT platform channel (the `platform_ocr` package exists but is young: evaluate, or write our own ~150 lines) |
| PaddleOCR via ONNX (`pp_ocr`) | ❌ | ✅ | ✅ | Free | On the device | Fallback for Windows if WinRT accuracy is poor; large binary |
| Cloud OCR (Google Vision, Azure, etc.) | | | ❌ | Paid after the free allowance | Uploads receipts | ❌ rejected |

Accuracy is decided by the parser more than by the OCR. Both engines return lines with boxes, so the **parser is shared** and tested on one fixture corpus (OCR text plus expected `ReceiptDraft`). Before building the review screen, a one-week spike (M8.4a) measures field accuracy on ~30 real PH receipts on both platforms.

### 7.2 AI language model

| Option | Free? | Data use | Works offline | Verdict |
|---|---|---|---|---|
| Gemini API free tier | Yes, rate-limited | Unpaid-services terms: prompts used to improve Google products, may be read by human reviewers | No | ❌ not acceptable for financial data |
| Gemini, Claude or OpenAI paid APIs | No | Not used for training | No | ❌ paid |
| Free model routers (OpenRouter free models, Groq free tier) | Yes, now | Varies by model host; free models change and disappear | No | ❌ not sustainable |
| On-device small LLM (e.g. Gemma 1B through MediaPipe on Android) | Yes | Stays on the device | ✅ | Android only, a 0.5–1 GB download, no Windows runtime; revisit after 1.0 |

Any hosted provider would also need an **Edge Function proxy** (the key cannot ship in the app), per-user rate limits in Postgres, and an account (so guests are excluded). **Recommendation: defer Milestone H.** The provider interface (`AnswerPhraser`) is defined in G with a deterministic implementation only, so a later provider only rephrases a verified `Answer`. It never computes one.

---

## 8. Database changes

The schema is v12 today. Each change below is additive, with no destructive steps. It follows the CLAUDE.md migration workflow: snapshot, `make-migrations`, schema generate with `--data-classes --companions`, data-preserving tests and the canonical `sqlite_master` test.

### 8.1 New tables (proposed)

| Table | Milestone | Columns (summary) | Synced? |
|---|---|---|---|
| `insight_states` | M8.1b | `profile_id`, `insight_key` (unique per profile), `state` (`dismissed`, `acknowledged`), `until_on NULL` (snooze), timestamps | Local-only at first (D-FI-5) |
| `receipts` | M8.4 | `profile_id`, `transaction_id` (unique, FK, soft-deleted with it), `attachment_id NULL`, `merchant_name`, `merchant_key` (normalised), `receipt_on`, `receipt_time NULL`, `subtotal_minor`, `discount_minor`, `tax_minor`, `tax_inclusive`, `total_minor`, `currency_code`, `status` (`matches`, `differs`), `source` (`scan`, `manual`), `ocr_engine NULL` | D-FI-5 |
| `receipt_lines` | M8.4 | `receipt_id` (FK, cascade), `position`, `raw_text`, `product_id NULL`, `quantity_milli`, `unit` (`each`, `kg`, `l`, …), `unit_price_minor NULL`, `line_total_minor`, `discount_minor` | With its receipt (one aggregate) |
| `products` | M8.5 | `profile_id`, `display_name`, `name_key` (normalised), `default_unit`, `is_archived` | D-FI-5 |
| `product_aliases` | M8.5 | `product_id`, `merchant_key NULL`, `alias_key` (unique per profile + merchant) | D-FI-5 |

### 8.2 Not added, and why

- **`merchants`.** A normalised `merchant_key` on receipts plus the transaction payee is enough. Add a table only if renaming or merging merchants is wanted.
- **`financial_insights`, `forecast_snapshots`.** These are computed. Storing them would be redundant financial data that can go stale.
- **`assistant_conversations`, `assistant_messages`.** Not stored (§5.5).
- **`financial_preferences`.** `app_settings` (key-value) already holds preferences: forecast accounts, threshold, briefing days.
- **`receipt_discounts`.** Discounts sit per line plus one total discount on the receipt.

### 8.3 Sync impact

Syncing any new table needs:

- outbox triggers;
- the aggregate in the sync client;
- a server migration with the table's shape check in `sync_push`;
- pgTAP tests;
- a conflict rule (receipts: with their transaction; products: field merge).

This is real work, but it adds no backend cost beyond rows (§6.3). Receipt images are **never** synced (D-FI-6).

---

## 9. Security and privacy

| Risk | Mitigation |
|---|---|
| Crafted image (decoder bugs, huge dimensions) | The existing 10 MiB cap and content sniffing (ADR-042). Refuse images above 40 megapixels before decoding. Decode in an isolate. |
| OCR text in logs | `logProblem` carries no text by rule (ADR-063). A test asserts the receipt and assistant code never logs payloads. |
| Camera permission | Requested only when the user taps Scan. The picker path needs no permission. |
| Receipt images leaving the device | Never uploaded. They go in local and file backups only. A cloud backup choice is decided under Q-1. |
| Assistant leaking data | Runs entirely on the device. Nothing is stored. With no external provider there is no transmission. |
| Notifications showing amounts on the lock screen | Briefing notifications carry no figures ("Your weekly summary is ready"). Figures are computed when the briefing is opened. This is also why the notification text never goes stale. |
| ML Kit telemetry | Check what ML Kit sends; disclose it in Play Data safety (M7.7) or turn it off where possible. |
| Misleading advice | Fixed, non-judgmental wording. Every insight shows its evidence. Forecasts are ranges with listed assumptions. No investment, tax or legal statements. |
| Entitlement bypass for local limits | The same model as today: the signed token decides the tier, and counts are local. Acceptable because nothing costs us money per use. |

SECURITY_REQUIREMENTS gains a "Receipts and on-device intelligence" section when M8.4 starts.

---

## 10. Roadmap (mapped onto the project's milestones as Phase 8)

The brief's milestones A–J map to Phase 8. Each sub-milestone follows the existing exit gate: `tool/check.ps1` green, docs updated, an ADR, and a commit subject starting with its ID.

| ID | Brief | Scope | Depends | Acceptance | Complexity |
|---|---|---|---|---|---|
| **M8.0** | A | This audit; owner decisions D-FI-1…8 | — | Decisions recorded in IMPLEMENTATION_STATUS | — |
| **M8.1a** ✅ | B | Engine `insights/`: model, integer statistics, rules (category rising or falling, top changes, budget pace, repeated overruns, income variability, savings trend, recurring growth, unusual and duplicate-looking). **No schema, no UI.** | — | Table tests per rule incl. insufficient data; same input gives the same output; ≥ 95% coverage | M |
| **M8.1b** | B | `InsightService`, `insight_states` (v13), Insights page, dashboard top-3 card, Reports' sentences moved onto the model | M8.1a | Existing Reports goldens unchanged; a dismissed insight stays gone across restarts; 50k benchmark | M |
| **M8.2** | E | Engine `forecast/`; Forecast card on the dashboard; Forecast page with assumptions and included accounts; "expected" flag on income templates; low-balance setting | M8.1a | Hand-computed fixtures (recurring, card due, irregular income, < 3 months, multi-currency without a rate kept apart); a range shown, never a single figure, when there is history | M–L |
| **M8.3** | F | Behaviour rules and recommendation layer (what, why, evidence, suggested action → opens the existing sheet prefilled); dismiss and acknowledge | M8.1b, M8.2 | Nothing changes without the user saving; wording reviewed; no repeats after dismissal | M |
| **M8.4a** | C | **Spike:** ML Kit plus a WinRT OCR channel; parser on 30 real receipts; accuracy recorded; dependency ADR | — | Field accuracy table per platform; go / no-go | M |
| **M8.4b** | C | Engine `receipts/` parser and reconciler; `receipts` and `receipt_lines` (v14); repositories; confirm-in-one-transaction | M8.4a | Fixture corpus tests; totals, VAT-inclusive and discount reconciliation; duplicate detection; delete and undo keep them consistent | L |
| **M8.4c** | C | Capture or import, rotate and crop, compression, review screen with uncertain fields, manual fallback; entry from Add and from transaction details | M8.4b | Widget and integration tests on Windows and the Android emulator; nothing saved without Confirm | L |
| **M8.5** | D | `products` and `product_aliases` (v15); matching only on an exact normalised name per merchant or the user's confirmation; price history and change; Purchase history page from Reports | M8.4c | No comparison across units or unconfirmed matches; the eggs example (₱180 → ₱205 = +13.89%) as a test | M |
| **M8.6** | G | Engine intent parser; `QueryExecutor` over services; Assistant page (More, and Ctrl+K on Windows); links to screens | M8.2 | Every example question answered from services; unknown → help; date and account filters tested; "afford" separates balance, obligations and budget | M–L |
| **M8.7** | I | Weekly and monthly briefings computed on open; local notifications without figures; preferences | M8.1b, M8.2 | Figures equal `PeriodReport`; no network; notification scheduling tested | S–M |
| **M8.8** | J | Phase 8 QA: the M7.1 independent audit extended to forecast and insight figures; device passes; performance at 200k; privacy review | All | As Phase 7 | M |
| *M8.H* | H | External AI | — | **Deferred** (§7.2) | — |

Every engine milestone includes property and table tests. Every schema step includes migration tests from v12 with data. Every screen gets goldens across themes and widths, as the design system requires.

---

## 11. Decisions needed from the product owner

Approved 2026-12-12: each decision as recommended.

| ID | Decision | Options | Recommendation |
|---|---|---|---|
| **D-FI-1** | When Phase 8 starts | (a) After 1.0 ships (finish M7.5–M7.7 first); (b) now, before release | **(a)**, but M8.1a (engine only: no schema, UI or dependency) can start now without touching the release |
| **D-FI-2** | Free vs Pro (updates FREEMIUM §2 and PRD §5, §8) | (a) As FREEMIUM says (OCR and insights Pro); (b) the brief's split | **(b), adjusted.** Free gets basic insights, the basic forecast (this month), the assistant (it costs nothing) and receipt scanning **without a monthly cap** (on the device, zero cost to us). Pro gets advanced insights (year over year, multi-month trends), forecast scenarios and longer windows, purchase intelligence (price history), and briefings history. A scan cap would be a purely commercial limit, so say so if wanted |
| **D-FI-3** | Order | The brief's order, or §10's | §10's order: forecast before receipts |
| **D-FI-4** | AI chat in scope (PRD §8 excludes it) | Deterministic assistant only; or plan external AI | **Deterministic only.** External AI deferred (§7.2) |
| **D-FI-5** | Sync of new tables | Local-only first; or synced from the start | Local-only in M8.1b and M8.4b; sync as M8.4d once the shapes settle (server migration plus pgTAP) |
| **D-FI-6** | Receipt images and the cloud | Never in the cloud; or in cloud backups | Never uploaded separately; handle the backup case with Q-1 |
| **D-FI-7** | New dependencies | `google_mlkit_text_recognition` (Android); our own WinRT OCR channel; `image` (pure-Dart resize and encode); camera via `image_picker` *or* keep the system picker | Approve ML Kit, the WinRT channel and `image`. Decide on the in-app camera after the M8.4a spike |
| **D-FI-8** | Q-1 cloud backup storage (an existing risk) | Fewer kept backups, a per-user byte cap, exclude attachments | Fix before public release (M7.6/M7.7) regardless of Phase 8 |

---

## 12. Acceptance criteria for the expansion as a whole

- No `double`, `num` or `toDouble(` in the engine. Every new figure equals an independent recomputation in the extended M7.1 audit.
- No new network calls. Guest mode still opens zero sockets. Every new feature works in airplane mode.
- No ledger write except through the existing use cases. Receipt confirmation is one transaction. Nothing is created from OCR without an explicit Confirm.
- Insights and forecasts are deterministic for a given ledger and date, and say nothing below their minimum data.
- PRD §7 budgets still met at 50k transactions. New work is benchmarked at 50k and 200k.
- Migrations v12 → v13+ preserve data (tests with seeded data), and the schema snapshots are committed.
- The docs say what is built and nothing more.

---

## 13. Technical debt found during the audit

- Reports' "Insights" sentences and the comparisons behind them are composed in `analytics_view_model.dart` (presentation). Moving them into the engine is part of M8.1b.
- `attachments.remote_key` / `upload_state` columns exist with no upload path. They should stay unused (D-FI-6), or be documented as reserved.
- Q-1 (§6.4): cloud backup storage sizing against the free plan.

## Sources

- Supabase pricing: https://supabase.com/pricing · billing: https://supabase.com/docs/guides/platform/billing-on-supabase
- Gemini API terms (unpaid services) and data logging: https://ai.google.dev/gemini-api/terms-archive/terms_10_07_25 · https://ai.google.dev/gemini-api/docs/logs-policy
- ML Kit text recognition for Flutter: https://pub.dev/packages/google_mlkit_text_recognition
- Windows OCR options: https://pub.dev/documentation/platform_ocr/latest/ · https://pub.dev/packages/pp_ocr
