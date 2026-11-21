# Centsy — UI/UX Redesign: Phase 1 Audit and Plan

**Date:** 2026-11-21
**Scope:** The "Complete UI/UX Redesign & Design System Transformation" brief, plus the product owner's 70 / 20 / 10 visual balance (clean surfaces / Liquid Glass / accents).
**Status:** R1–R6 done (2026-11-21): tokens v2, Montserrat, Material Symbols Rounded; glass and feedback components; dashboard; transactions and Add; accounts and budgets; motion and accessibility. Next: R7 (QA report). Blur frame-time profiling moved to R6/R7.

---

## 1. Where the project actually is

The brief assumes a finished app being re-skinned. Centsy is earlier than that, which makes the redesign cheaper and safer.

| Layer | State | Redesign impact |
|---|---|---|
| Financial engine (`packages/centsy_engine`) | Complete for Phase 2: money, double-entry posting, calculations. 206 tests, 99.6 % coverage | **None.** Pure Dart, no UI |
| Encrypted database, ledger write path, integrity checker, categories (`lib/core`, `lib/features/*/data`, `*/application`) | Complete for Phase 2 | **None.** No widget touches it |
| App shell (`lib/app`) | Adaptive navigation: bottom bar / rail / sidebar, shortcuts, back handling | Restyle (glass bottom bar), behaviour unchanged |
| Design system (`lib/design_system`) | Tokens, theme, Inter, 10 components, logo | **Main area of change** |
| Screens (`lib/features/*/presentation`) | M1.4 prototypes on **sample data**, uncommitted, awaiting sign-off | Restyle and re-layout |
| Reports, Goals, Recurring, Settings, Categories UI | **Placeholders only** (Phase 3 milestones) | Designed in the new system when built; nothing to redesign yet |

**Functionality preservation is structurally easy here:** screens read view models from providers (ADR-028) and never call the database or do arithmetic. The redesign can only change presentation; the engine and ledger tests guard everything else.

**About "do not introduce fake financial data":** the current screens deliberately show labelled sample data ("Sample data" tag) because the real data wiring is Phase 3 (M3.1–M3.3). The redesign will not add new fake data; Phase 3 replaces the sample providers.

## 2. Screen inventory

| Screen | Route | Phone | Desktop | Data |
|---|---|---|---|---|
| Dashboard | `/` | Single column: hero (available, net worth, owed), this month + breakdown, account strip, budgets, coming up, recent | Two columns | Sample |
| Transactions ("Activity" on phones) | `/transactions` | Search, filter chips, day groups, details sheet | List + details pane | Sample |
| Add transaction | `/add` (full-screen dialog) | Type toggle, amount, category chips, account, date, note, Save | Same form, centred | Validates only; saves nothing yet (M3.2) |
| Accounts | `/accounts` | Have / owe groups with totals | Centred column | Sample |
| Account detail | `/accounts/:id` | Balance, card credit, actions, register with running balance | Centred column | Sample |
| Budgets | `/budgets` | Month switcher, totals, bars | Centred column | Sample |
| Analytics, Savings Goals, Recurring, Settings | various | Placeholder | Placeholder | — |
| Design gallery (debug) | `/settings/design-system` | Tokens and components | Two columns | Static |
| More sheet (phone) | — | Accounts, Budgets, Goals, Recurring, Settings | — | — |

## 3. Component inventory

`MoneyText`, `AmountInput`, `BudgetProgressBar`, `SectionCard`, `StatTile`, `StatGroup`, `EmptyState`, `ProBadge`, `TransactionTile`, `CategoryBreakdownBar`, `CentsyMark` / `CentsyLogo`, `SampleDataTag`, `PageBody`, category icon map. Shell: `AdaptiveShell`, `AppShortcuts`.

**Missing for the brief:** glass surface, glass bottom bar / floating toolbar, icon container (category "chip" icon), loading skeleton, error state, toast, chart components (bar/line), date-range picker, settings list group, dialog/bottom-sheet wrappers with glass, animated number.

## 4. Design system assessment

Strong: explicit token-built colour scheme (no seed), WCAG AA contrast test across 53 pairings, tabular figures, money roles, goldens, layout-by-width.

Weak against the brief:
- **Flat everywhere.** No surface hierarchy beyond card-on-background; nothing floats. Bottom bar is an opaque Material bar.
- **Visual density is uniform.** Every section is the same bordered card, so the dashboard reads as a stack of equal boxes instead of a clear hierarchy (balance first, then month, then lists).
- **No motion system** beyond Material defaults.
- **Icons are mixed families** (outlined/filled Material Icons). The brief asks for Material Symbols Rounded.
- **Charts:** only a stacked bar; no trend chart yet (Reports is a placeholder).

## 5. UX problems found

1. **Dashboard hierarchy:** six equal-weight cards; the hero number does not dominate enough on phones, and "Coming up" and "Recent" compete. The brief's order (total balance → income/expenses → available → recent → budgets → insights → quick actions) is close to the current order but needs size/weight contrast and fewer borders.
2. **No quick actions** on the dashboard (only the bottom-bar ＋).
3. **Add transaction** puts all 16 expense categories as a long chip wall (≈ 9 rows on a phone); recent/frequent categories should come first, with "More categories" behind a sheet.
4. **Category chips use generic Material chips;** categories lack a consistent coloured icon container, so lists are hard to scan.
5. **Transactions list rows** are good but the date headers are small and the filter chips look like inputs, not filters.
6. **Account cards in the strip** are visually the same as section cards; wallets should feel like distinct objects.
7. **Budgets** show status well (%, bands, left/over) but the overall budget has no visual summary (ring or bar).
8. **No loading, error or skeleton states** exist yet (data is synchronous sample data). They are needed before Phase 3 wiring.
9. **Desktop** uses the space well on Dashboard/Transactions, but Accounts/Budgets/Account detail are a narrow centred column with large empty margins.

## 6. Conflicts between the brief and recorded decisions

These need an explicit choice (§8); I have not resolved them silently.

| Topic | Brief | Recorded decision | Assessment |
|---|---|---|---|
| Typeface | **Montserrat** | Inter (BRAND §5, ADR-013) | Montserrat is a wide geometric face: strong for headings and display numbers, but about 15–20 % wider than Inter at the same size, so amounts take more room (we already hit truncation at 390 px with Inter). Tabular figures must be verified in the Montserrat build before adoption (gate in Phase 2). |
| Expense colour | Expenses **muted red/coral** | "Expenses are not red; red is for problems" (BRAND §4) | Colouring every expense red makes a normal month look alarming and dilutes the warning meaning of red (overspent, overdue). |
| Icons | **Material Symbols Rounded** | Material Icons (ADR-027) | **ADR-027 overstated the cost.** Release builds tree-shake icon fonts to the glyphs actually used, so the size impact is small; the `material_symbols_icons` package resolves with our pins (verified by dry run). Recommend accepting the brief and superseding ADR-027. |
| Liquid Glass | 20 %: nav, overlays, dialogs, floating elements | Not used | Compatible with brand ("premium without being intimidating"; "avoid excessive glassmorphism"). Needs engineering guardrails (§7). |
| Savings colour | Muted teal | Not defined | Additive; will be contrast-tested. |

## 7. Technical risks and how the plan handles them

| Risk | Detail | Mitigation |
|---|---|---|
| Blur performance on Android | `BackdropFilter` re-samples everything behind it each frame; under a scrolling list on a mid-range phone this costs frames | Glass only on small floating surfaces (bottom bar, sheets, dialogs, toolbars); one blur layer at a time; `RepaintBoundary` around scrolling content; measure frame times on the emulator in Phase 5 |
| Readability over translucency | Contrast depends on what scrolls underneath; WCAG cannot be guaranteed on arbitrary content | Glass surfaces get a high-opacity tint (≈ 70–80 %) so text contrast is tested against the tint alone; **money and lists never sit on glass**; a "Reduce transparency" fallback (OS accessibility setting, or in-app) renders the same components opaque |
| Montserrat width | Wider figures increase truncation risk | `StatGroup`-style responsive stacking everywhere; goldens at 360 px (not just 390); tabular-figure check gates adoption |
| Font/icon licensing | Montserrat (SIL OFL), Material Symbols (Apache 2.0) | Both permissive; bundled, never fetched at runtime (ADR-013 still holds) |
| Emulator blank surface | Seen in M1.4 after long uptime | Reboot emulator before device verification (documented) |
| Golden churn | Every golden changes | Regenerate per milestone and review each image before accepting, as before |

## 8. Decisions (product owner, 2026-11-21)

1. **Typeface: Montserrat everywhere** (replaces Inter; supersedes ADR-013's font choice, not its bundling rule). Gate in R1: tabular figures must be confirmed in the bundled Montserrat files; amounts get responsive stacking and goldens at 360 px because Montserrat is wider.
2. **Expenses stay neutral** (charcoal with "−"); coral/red stays reserved for problems. Income muted green, savings muted teal (new).
3. **M1.4 committed as the baseline** (`d6e1cff`) before the redesign.
4. **Material Symbols Rounded** adopted via `material_symbols_icons` (supersedes ADR-027; its size argument ignored icon tree-shaking).

## 9. Implementation plan (after the decisions)

Each step ends with the full gate, golden review at 360/390 px and desktop, light and dark, and a device check.

| Step | Brief phase | Work | Acceptance |
|---|---|---|---|
| R1 | 2 | **Tokens v2:** surface levels (base, raised, floating/glass), glass tint/blur/border tokens, savings + chosen expense colour, motion durations/curves, icon sizes, component heights; contrast test extended to glass tints. Typeface swap (with tabular-figure verification). Material Symbols Rounded via `material_symbols_icons`; category icon map rebuilt on it | All contrast checks pass in both themes; no `double`/hex literals in widgets; gallery shows every token |
| R2 | 2 | **Glass components:** `GlassSurface` (with reduce-transparency fallback), glass bottom bar (floating, safe-area aware), glass sheet/dialog wrappers, floating toolbar. Plus `CategoryIcon` container, skeleton loader, error state, toast | Goldens of each, both themes, fallback mode; frame-time check on emulator |
| R3 | 3 | **Dashboard redesign:** dominant balance hero on a stable surface, income/expense pair, quick actions row (Add expense, Add income, Transfer), trimmed card borders, clearer section rhythm; desktop three-zone layout at ≥ 1440 | Product-owner review of goldens |
| R4 | 3 | **Transactions + Add:** row redesign with category icon containers, stronger date headers, segmented filters; Add flow with frequent categories first + "All categories" sheet, glass bottom action bar | Existing 17 prototype tests still pass (behaviour unchanged) + new tests |
| R5 | 3 | **Wallets (Accounts) + detail, Budgets:** wallet cards as distinct objects, overall budget summary visual, desktop two-column layouts | Same |
| R6 | 4 | **Motion and polish:** page transitions, nav selection animation, card entrance, number transitions, reduced-motion support; accessibility pass (screen reader walk-through, 200 % text) | No animation > 300 ms; reduced-motion test |
| R7 | 5 | **QA:** full gate, all goldens reviewed, emulator + Windows run, functionality preservation report | Report in IMPLEMENTATION_STATUS |

Reports, Categories management and Settings screens are **not** redesigned now because they do not exist yet. They are built directly in the new system in their Phase 3 milestones (M3.7, M2.5 UI, M3.9), so no nonfunctional screens or settings are added.

The 70 / 20 / 10 balance maps onto this plan as: stable opaque surfaces for all financial content (70 %), glass only for navigation, sheets, dialogs and floating toolbars (20 %), and accent colour only for income, savings, selection and meaningful highlights (10 %).
