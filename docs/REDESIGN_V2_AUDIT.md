# Centsy — Redesign v2: Audit, Design Direction and Plan

**Date:** 2026-11-28
**Brief:** "Complete UI/UX Redesign" (premium fintech, selective Liquid Glass), plus the product owner's three principles:
1. Financial data is the visual centrepiece.
2. Glass is for interaction layers, not information containers.
3. No generic fintech dashboard look.

The brief also asks for one screen at a time, each verified before the next.

**Status:** Phases 1–3 done; decisions in §7. **D1 (foundations), D2 (navigation), D3 (dashboard), D4 (Add transaction), D5 (Activity), D6 (Accounts, debts, reconcile), D7 (Budgets, Goals, Recurring), D8 (Reports), D9 (Settings and the rest) and D10 (QA and the second audit, §8) built 2026-11-29**; every §2 finding is closed (§8). Next: M6.4. *As built:* `HeroStage` and `ListGroup` (planned for D1) were built in D3 with the dashboard, plus `SplitSummary` (the split with its figures); `ObjectCard` is `ObjectSurface`; `GlassHeader` came with D5; on phones it is opaque rather than glass, because the nav bar already blurs (one blur on screen, §5).
**Design intelligence:** the `ui-ux-pro-max` skill's data files (products, colors, typography, styles, ui-reasoning, ux-guidelines, stacks/flutter).
- Python is not installed on this machine, so the skill's `search.py` could not run. The CSVs were queried directly; no `--design-system` output was generated.
- Where the skill's recommendation is not followed, §4 says why.

---

## 1. Starting point: this is the second redesign

Redesign v1 (R1–R7, 2026-11-21, `REDESIGN_AUDIT.md`) answered almost the same brief a week ago. It produced:
- tokens v2, Montserrat and Material Symbols Rounded;
- glass limited to navigation, sheets, dialogs, toolbars and toasts (the 70 / 20 / 10 balance);
- motion with reduced-motion support;
- AA contrast tests, including text on glass over black and over white.

Fifteen-plus screens were built afterwards inside that system (Analytics, Goals, Recurring, Debts, Reconcile, Settings, Your data, Sync, Cloud backup, Plan, Exchange rates, App lock, Onboarding, …).

So v2 is **not** a re-skin of an unstyled app. The system's foundations are sound and enforced. The problems are in **composition and identity**, which v1 never addressed beyond the dashboard, transactions, accounts and budgets.

### What is already right (keep)

| Area | Evidence |
|---|---|
| Token discipline | 0 hex colours, 0 `Colors.*`, 0 literal font sizes in `lib/features` and `lib/app`; 5 literal `EdgeInsets` |
| One component per job (mostly) | Every dialog goes through `showGlassDialog` (28), every sheet through `showCentsySheet` (15), every toast through `showToast` (97); no raw `AlertDialog`, `SnackBar` or `showModalBottomSheet` |
| States | `EmptyState` 26, `ErrorState` 20, `Skeleton` 23 uses |
| Glass placement | Already matches principle 2: nav bar, sheets, dialogs, toolbars, toasts; never behind amounts; Reduce transparency setting |
| Money semantics | Tabular figures, spoken amounts, expenses neutral with "−", red reserved for problems |
| Accessibility | 53+ contrast checks, 200 % text with no cut-off amounts, reduced motion, 48 dp targets |
| Architecture | Screens read view models (ADR-028); no widget does arithmetic or touches the database. A visual redesign cannot change balances |

## 2. Audit findings

Sources: the 61 golden images (phone 360/390, desktop, light/dark), the shell and component code, and the counts above.

### A. Composition: the "stack of equal boxes" (the main problem)

1. **`SectionCard` is used 67 times.** Almost every screen is a column of identical white, bordered, radius-16 boxes:
   - Dashboard: 4 boxes. Analytics: 4. Settings: 5. Recurring: 3. Debt detail: 3.
   - Hierarchy comes only from headings inside the boxes, so balances, lists and settings toggles all carry the same visual weight.
   - This is the generic look the brief and principle 3 reject.
2. **The hero does not dominate enough.**
   - "Available to spend" sits in a box like every other box.
   - Its three supporting rows repeat the same amount on the sample data (₱52,000.00 twice) at nearly the same size.
3. **Repeated summaries.** Dashboard "This month" and Analytics "Summary" are the same block. On the dashboard, "Where it went" lists five categories with a stacked bar, then Budgets lists three of them again.
4. **Text-heavy rows.**
   - Recurring rows wrap to four lines ("Monthly on the 30th (last day in shorter months) · BPI Savings / Records Nov 30 · in 9 days").
   - The Debt history and Goals cards stack three lines of metadata at the same weight.

### B. Consistency

5. **Two components for the same job.** `SegmentedButton` (Material, outlined, 6 files: Add, Analytics, Settings, …) and `FilterPills` (Transactions) look different but do the same thing.
6. **Inconsistent amount entry.**
   - Add uses an outlined text field with a floating "Amount" label and a small ₱, so the most important number on the form looks like any other input.
   - Debt, Goal and Budget sheets each present amounts slightly differently.
7. **Category labels shrink to fit.** "Transportation" renders at about 10 px in the Add grid while its neighbours are 13 px.
8. **Naming.** The phone nav says "Activity" while the screen title says "Transactions". The nav says "Reports" while the screen says "Analytics".

### C. Navigation

9. **Fifth-slot bug (phone).** When a "More" destination is open, the fifth slot takes its label and icon:
   - "Savings Goals" wraps to two lines and pushes the bar out of alignment.
   - The Goals and Recurring icons are clipped above the selection pill (`goals_phone_light.png`, `recurring_phone_light.png`).
10. **The More sheet is a plain list** with no indication of what each place holds (balances, counts).
11. **Desktop sidebar** is good (labels, a "New transaction" button), but every page is one or two columns of the same boxes, so wide windows feel empty rather than designed.

### D. Identity

12. **Palette and type are distinctive on paper** (sage, sand and rose; Montserrat), but the screens look generic because:
    - surfaces are flat white everywhere;
    - accents appear only in tiny icons;
    - money uses one style at every size.
13. **There is no signature visual.**
    - The brand mark is a two-tone C (both sides of every transaction), but nothing in the app uses that idea.
    - Charts are standard bars.
14. **The dark theme is a mirror of light** (warm grey boxes on warm grey) rather than designed on its own terms.

### E. UX efficiency

15. **Add transaction** is ~3 taps + amount (good), but:
    - the payee field sits before the category;
    - the character counters ("0/200", "0/1000") add noise;
    - Split and date are small chips easy to miss.
16. **Goals cards** put the ring, name, progress, plan and mode on one card, and every card has the same weight whatever its status (reached, overdue).
17. **Empty states** exist but are text-only. Tested and correct, but visually flat.

### F. Functionality inventory (must survive)

Every route in `lib/app/router.dart` and its actions (add, edit, delete with undo, split, attachments, transfers, card payments, debts with interest, goals with set-asides, recurring with record and skip, reconcile, budgets with alerts, analytics month/year/custom, exchange rates, backup, restore and export, cloud backup, sync with review and merge, account, plan and purchases, app lock, privacy, onboarding, data check). The widget and golden tests are the inventory's guard: about 1,400 app tests, none of which may be deleted to make the redesign pass.

## 3. Design direction: "Two sides, one balance"

Centsy's story is double entry: every peso has two sides and the books always balance. The brand mark is a C split into two halves with a cent at its centre. v2 makes that idea the visual identity instead of adding decoration.

| Principle | What it means on screen |
|---|---|
| **The number is the hero** | Each screen has one dominant figure, set in a dedicated money display style: large integer part, lighter and smaller ₱ sign and decimals ("₱52,000.00" with ".00" at 55 % size and `textSecondary`). This becomes Centsy's typographic signature, recognisable in screenshots |
| **Canvas, not boxes** | Content sits directly on the page background, grouped by typography and spacing. A surface is used only for **objects** (a wallet, a goal, a budget), for **one continuous list group** per section (inset grouped, Apple Settings-style, rows separated by hairlines), and for the **hero stage**. Target: under 25 `SectionCard`-style boxes app-wide, down from 67 |
| **The split** | The signature visualisation, used wherever money has two sides: money in versus spent, paid back versus still owed, saved versus to go. It is a single bar split at a seam, the two halves in their two colours with the cent dot marking the seam. It replaces the current pair of lines and the separate cash-flow pill |
| **Glass for the hand, solid for the eye** | Glass (blur σ 18, ≥ 80 % tint, as tested) stays on the floating nav bar, sheets, dialogs, the Add save bar and toasts. New in v2: a glass **collapsing header** on long screens once content scrolls under it, and the glass **quick-add sheet**. Still never behind amounts, lists or charts |
| **Calm colour, earned accents** | Expenses stay neutral; red only for problems; income green; savings teal. Colour fills appear only on objects (wallet tint, goal tint) and in the split. Everything else is ink on canvas |

### Light and dark, designed separately

- **Light, "paper":**
  - warm ivory canvas;
  - white objects with no borders and one soft 1 px shadow (`Shadows.object`);
  - hairline dividers inside list groups.
- **Dark, "ink":**
  - a deeper green-black canvas (`#121613`), not grey;
  - objects one step lighter, defined by a top-edge highlight (1 px, 6 % white) instead of borders;
  - primary text warm ivory;
  - accent tints raised for luminance so the split and wallet tints glow slightly rather than looking muddy.
- All new pairs are added to `contrast_test.dart`, in both themes.

### Typography (Montserrat, scale revised)

| Role | Size / weight |
|---|---|
| Money hero | 44 / 600, decimals 24 / 500 muted, ₱ 28 / 500 |
| Money large (object balances) | 22 / 600, decimals 15 |
| Money row | 15 / 600 tabular, unchanged |
| Page title | 28 / 600 (large title; collapses to 18 in the glass header) |
| Section label | 13 / 600, +4 % tracking, `textSecondary` (replaces boxed card titles) |
| Body / meta | 15 / 400 and 13 / 400 |

### What the skill recommended, and where v2 departs

The skill's data recommends the following for "Personal Finance Tracker":
- **Style:** Glassmorphism plus Dark Mode (OLED).
- **Colours:** calm blue, success green and alert red.
- **Typography:** IBM Plex or Inter ("Financial Trust").
- **Rules:** glass "only on navigation and controls", "never on content layers or dense reading surfaces"; 4.5:1 text contrast; reduced-motion support; 44 / 48 dp targets; ThemeData-only colours; `RepaintBoundary` around animations.

| Recommendation | v2 decision |
|---|---|
| Liquid Glass on navigation and controls only; never on content layers or dense reading surfaces; contrast, focus and reduced motion handled | **Adopted** (already enforced and tested) |
| Accessibility, touch, theming and performance rules | **Adopted** |
| Trust blue + red/green, glass + OLED dark | **Not adopted.** It is the generic fintech look principle 3 rules out. Centsy's sage identity is the product owner's recorded choice. Red-for-expenses contradicts the recorded "expenses are not red" decision |
| IBM Plex / Inter | **Not adopted.** Montserrat is the recorded choice (v1 §8.1) and carries the identity. Its width risk is already handled by stacking and 200 % tests |

## 4. Component system changes

| Component | Change |
|---|---|
| `MoneyText` | Adds `MoneySize.display` with split-weight decimals and currency (spoken label unchanged) |
| `SplitBar` (new) | The signature two-sided bar, with an accessible summary ("Money in 36,500 pesos, spent 7,314.75 pesos, kept 80 percent") |
| `ListGroup` / `ListGroupRow` (new) | Inset grouped list, the replacement for most `SectionCard` uses; one surface per group, hairline dividers, 56 dp rows |
| `SectionHeader` (new) | Label plus optional action ("See all"), sitting on the canvas |
| `HeroStage` (new) | The dominant figure block: label, display amount, one supporting split or line |
| `CentsySegmented` (new) | One pill segmented control with a sliding thumb (`Motion.state`). Replaces `SegmentedButton` in 6 files and `FilterPills` |
| `GlassHeader` (new) | Large title that collapses into a glass bar on scroll |
| `AmountField` | The Add / sheet amount becomes a display-size field (no outline box), with the keypad unchanged |
| `ObjectCard` | Replaces bordered cards for wallets, goals and budgets: borderless, `Shadows.object`, radius 20 |
| `SectionCard` | Kept for the remaining true groups; restyled borderless |
| `EmptyState` | Adds an optional brand-mark illustration (the two-tone C at 48 px, tinted) |
| Nav bar | The fifth slot always reads "More" with the menu icon. The sheet shows each place with a live one-line summary ("4 accounts · 1 payment due soon"). *As built (D2): counts and shares only, never amounts, because the sheet is glass.* The current place is marked in the sheet, and the slot is filled while a More place is open. Labels: "Transactions" becomes "Activity" everywhere; "Analytics" becomes "Reports" everywhere (titles follow the nav) |

## 5. Performance and accessibility rules for v2

- **Blur:**
  - at most one `BackdropFilter` on screen at a time (the header and the nav bar never blur together; the header turns opaque while a sheet is open);
  - `RepaintBoundary` around scrolling content and the split's animation;
  - glass off with Reduce transparency or high contrast.
- **Motion:** the split animates its seam once on first show (≤ 300 ms); figures crossfade; nothing animates in lists; everything is instant under reduced motion.
- **Tests:** no amount cut off at 360 px or 200 % text; every new colour pair in `contrast_test.dart`; spoken labels for `SplitBar` and the display amounts; and the dashboard (budget 150 ms) and year report (500 ms) benchmarks must stay within budget.

## 6. Implementation plan: one screen at a time

Each step ends the same way:
- the full gate (`tool/check.ps1`);
- every affected golden regenerated **and looked at** (360/390 px and desktop, light and dark);
- a short report, before the next step starts.

No test is deleted to pass. Finders that match old structure are updated to the new structure, and each such change is listed in the step's report.

| Step | Scope | Acceptance |
|---|---|---|
| **D1** Foundations | Tokens: dark "ink" palette, `Shadows.object`, `hairline`, money display styles; `MoneyText.display`; `SplitBar`, `ListGroup`, `SectionHeader`, `HeroStage`, `ObjectCard`, `CentsySegmented`, `GlassHeader`; gallery updated | Contrast tests extended and passing; gallery goldens; component tests |
| **D2** Navigation | Fifth-slot fix, More sheet with summaries, label unification, desktop sidebar polish | Shell tests, nav goldens at 360 px with every destination selected |
| **D3** Dashboard | Hero stage with display figure + net-worth line, split for the month, wallets strip as objects, recent as a list group, budgets as compact objects, duplicate summaries removed | Goldens phone/desktop/wide, light/dark; benchmark within budget |
| **D4** Add transaction | Display amount, segmented type, category before payee, counters only near the limit, date/split as clear rows, glass save bar | All Add tests (split, attachments, transfers, card pay, edit) still pass |
| **D5** Transactions + detail | List groups per day, glass header with search, unified segmented filters, detail pane/sheet restyle | Same |
| **D6** Accounts, account detail, debts, reconcile | Wallet objects, hero stage per account, split for card credit and debts, register as list groups | Same |
| **D7** Budgets, Goals, Recurring | Budget ring + objects, goal objects with the split ("saved / to go"), recurring rows shortened to two lines | Same |
| **D8** Reports | Hero summary, split, cleaner charts (one emphasis colour, muted rest), insights as a list group | Same; year-report benchmark |
| **D9** Settings and everything else | Settings, Your data, Sync and review, Cloud backup, Account, Plan, Exchange rates, Data check, App lock, PIN, Onboarding, all dialogs and sheets | Same |
| **D10** QA and second audit | Device run (Android emulator + Windows), frame-time check with glass, second audit against §2, fixes, docs (DESIGN_SYSTEM, BRAND_IDENTITY, ADR, CHANGELOG, IMPLEMENTATION_STATUS) | Every §2 finding closed or explained |

## 7. Decisions (product owner, 2026-11-28)

1. **New identity: Direction A, "Petrol & Brass"**, chosen from three directions shown side by side in light and dark (B: Cobalt & Marigold; C: Graphite & Saffron).
   - It supersedes the sage palette and the Montserrat typeface (BRAND_IDENTITY §4, §5; v1 §8.1).
   - Composition, the split, money typography and glass rules follow §3–§5 above.
   - The logo keeps its geometry and is recoloured.
2. **Expenses stay neutral**; red only for problems (unchanged).
3. **Redesign first**: D1–D10 run before M6.4, which is then built in the new system.

### Direction A: Petrol & Brass

| Token | Light | Dark | Role |
|---|---|---|---|
| Petrol (primary) | `#0F4C5C` | `#6CC3C8` | Actions, selection, brand |
| Sea glass | `#7FB8BF` | `#3E8C93` | Mark's lower half, tints, savings |
| Brass (cent) | `#B8862B` | `#E3B65A` | The cent dot, the split seam, rare highlights; never text on its own |
| Canvas | `#F2F4F3` porcelain | `#0A1517` deep sea | Page background |
| Object | `#FFFFFF` | `#12211F` | Wallets, goals, list groups, hero |
| Ink | `#0E1E22` | `#E8EFEE` | Primary text |

- **Income:** green.
- **Problem:** red. **Warning:** amber, distinct from brass by hue and always with an icon.
- **Typeface:** Manrope, 700 for figures, bundled (SIL OFL). It is adopted only after the bundled files pass the tabular-figure, ₱ and true-minus checks.
- Final values are whatever `contrast_test.dart` passes: the table is the starting point, and the code is the source of truth.

## 8. Second audit (D10, 2026-11-29)

Each §2 finding, checked against the code, the goldens and the device runs after D1–D9, plus what D10 fixed.

| # | Finding | Status | Evidence |
|---|---|---|---|
| A1 | 67 identical `SectionCard`s | **Closed** | 17 left (target < 25), all "a sentence or two and a button" groups: Your data 3, Account 4, Delete account 1, Cloud backup 2, Sync 2, Sync review 2 (an item's versions, the settled log), Plan 1, a debt's terms 1, the Reports Pro card 1. D10 moved the last 10 boxed states (empty, error, not found) onto the canvas |
| A2 | The hero does not dominate | **Closed** (D3) | `HeroStage` with a display figure on 8 screens: dashboard, account, debt, reconcile, budgets, goals, recurring, reports. "What you have" only shows when it differs from Available to spend |
| A3 | Repeated summaries | **Closed** (D3, D8) | The dashboard no longer lists "Where it went"; Reports has no "Summary" box, its hero is the month's result. The dashboard's month is one split (money in / spent); Reports holds the detail |
| A4 | Text-heavy rows | **Closed** (D6, D7) | Recurring rows are two lines (they wrapped to four); goal cards and debt history lead with the split and one status line |
| B5 | Two segmented controls | **Closed** (D1, D5) | `SegmentedButton` 0, `FilterPills` 0, `CentsySegmented` in 10 places |
| B6 | Inconsistent amount entry | **Closed** (D4–D10) | Every main amount is the plain display field; D10 added a transfer's "Amount received". Boxed only where the amount is optional (account form, onboarding), `compact` only in rows |
| B7 | "Transportation" shrinks in the Add grid | **Closed** (D10, product owner chose label-aware columns) | A grid drops a column (down to 3) rather than shrink a label. Before: 10.6–11.7 px beside 13 px at 390–412 px. Now every label is 13 px at 360, 390, 412 and 1280 px (tests). Cost: with the default categories, phones show 5 quick picks instead of 7; users whose top picks are short words keep 7 |
| B8 | Naming | **Closed** (D2) | No "Transactions" or "Analytics" label or title left; bar, sidebar and titles say Activity and Reports |
| C9 | Fifth-slot bug | **Closed** (D2) | Always "More"; nav goldens at 360 px with every destination selected |
| C10 | Plain More sheet | **Closed** (D2) | Live one-line summaries (counts and shares, never amounts on glass) |
| C11 | Desktop pages feel empty | **Closed** (D2–D8) | Wide layouts per screen (dashboard three zones, Activity table and pane, Reports side by side). D10 found and fixed a sidebar overflow on short windows (below) |
| D12 | Generic look | **Closed** (D1) | Petrol & Brass, Manrope, the money signature, tinted objects (ADR-058) |
| D13 | No signature visual | **Closed** (D1–D8) | `SplitBar` / `SplitSummary` on 5 screens; the brand mark in the sidebar, onboarding and (D10) the first-run empty state |
| D14 | Dark mirrors light | **Closed** (D1) | Deep-sea dark designed on its own; contrast tests in both themes |
| E15 | Add: order, counters, small chips | **Closed** (D4) | Category before payee; counters only near the limit (now on every form); date and split as rows |
| E16 | Goals all the same weight | **Closed** (D7) | Reached and overdue status lines with icons; done goals grouped and smaller |
| E17 | Flat empty states | **Closed** (D10) | On the canvas everywhere; `EmptyState(brand: true)` for the first-run welcome |
| F | Functionality inventory | **Kept** | No test deleted to pass; app tests grew from about 1,400 to over 1,500. Finders changed to the new structure are listed in each step's report |

### Found in D10 (not in §2)

- **Sidebar overflow on short windows.** The labelled rail (900 px wide windows) needs about 640 px of height; Windows allows 530 px of content. It overflowed by 110 px at normal text (270 px at 200 %); the wide rail by 2 px at 200 %. The rail now scrolls when short. Tests at 900 × 530 and 1280 × 530, 100 % and 200 %, reach Settings; they fail without the fix.
- **Shift+Tab could not walk up Activity.** From the top visible row, focus jumped to the search field: reading order put the row half under the pinned header in the search's band. The rows are now one traversal group; each row is revealed below the header (the D5 worry about focus under the header did not reproduce: the pinned header is a scroll obstruction). The test fails without the fix.
- **Device tests had drifted:** the shell smoke test expected "Transactions" and used the device's real data (onboarding on a fresh emulator); the 50k test looked for `ChoiceChip` and `TransactionTile`. All now use their own seeded database and the v2 names.

### Frame times with glass (profile builds, 2,000 transactions)

Scrolling five times down and up, glass nav bar (and, on wide windows, the glass header) blurred versus Reduce transparency. Raster average / p90 in ms; frames over 16.7 ms.

| Device · screen | Glass: raster avg / p90 · over 16.7 ms | Opaque: raster avg / p90 · over 16.7 ms |
|---|---|---|
| Android emulator (Pixel 10 Pro) · Dashboard | 4.3 / 5.7 · 38 of 1,080 | 7.6 / 10.9 · 69 of 1,060 |
| Android emulator · Activity | 4.2 / 4.9 · 42 of 1,220 | 4.8 / 6.1 · 57 of 1,223 |
| Windows 11 (1264 × 761) · Dashboard | 0.9 / 1.2 · 0 of 922 | 0.9 / 1.2 · 0 of 924 |
| Windows 11 · Activity | 0.8 / 1.2 · 0 of 916 | 0.8 / 1.2 · 0 of 921 |

Build times stay under 1 ms on average everywhere (p99 under 4 ms on the emulator, under 1 ms on Windows). The emulator's opaque dashboard run had a few isolated long frames (p99 130 ms) that its glass run did not; with nothing drawn differently but the bar, they point at the emulator rather than the screen.

On both devices the blur costs nothing measurable: the opaque runs are not faster. The emulator ran far faster than in R7 (13 ms raster average, 42 % of frames over budget then); that is the emulator and host, not the app, so the comparison that matters is glass against opaque on the same run. Neither device replaces a mid-range phone.
