# Centsy — Design System & UX Architecture

Colours, type, and icon rules are in BRAND_IDENTITY.md. This document covers tokens, components, and screen architecture.

## 1. Tokens

| Group | Values |
|---|---|
| Spacing (4-pt) | `xs 4 · sm 8 · md 12 · lg 16 · xl 24 · 2xl 32 · 3xl 48` |
| Radius | `sm 8` (chips, inputs) · `md 12` (cards, buttons) · `lg 20` (sheets, dialogs) · `full` (pills, FAB) |
| Elevation | 0 (default; borders do the separating) · 1 (`0 1 2 rgba(52,58,53,.06)`) · 2 for menus/sheets only |
| Border | 1 px `border` token |
| Motion | 150 ms (state), 220 ms (enter), standard easing. Respect OS "reduce motion" |
| Touch target | ≥ 48×48 dp (Android). Desktop interactive rows ≥ 36 px tall |

Tokens are implemented as a `ThemeExtension<CentsyTokens>` plus a Material 3 `ColorScheme`. Components read tokens, never hex literals (lint-enforced via review).

## 2. Core components

`MoneyText` (formatting, sign, tabular, semantic colour, screen-reader string "minus five hundred pesos") · `AmountInput` (integer-safe keypad/field, currency aware) · `AccountTile` · `TransactionTile` / `TransactionRow` (desktop table) · `CategoryChip` · `BudgetProgressBar` (with text %, colour shift at 80% and above the limit) · `GoalRing` · `SectionCard` · `StatTile` · `EmptyState` · `ProBadge` + `UpgradeSheet` · `ConfirmDestructiveDialog` · `DateRangePicker` · `FilterBar`.

## 3. Information architecture

```
Dashboard ─ Transactions ─ Accounts (incl. cards, debts) ─ Budgets ─ Savings Goals
          ─ Recurring ─ Analytics/Reports ─ Settings (Account, Sync, Backup, Pro, Privacy…)
```

## 4. Android (compact width < 600 dp)

Bottom navigation, five slots:

| Home | Transactions | **＋ Add** (centre, prominent) | Reports | More |
|---|---|---|---|---|

- Home: available-to-spend header, account carousel, budget summary, recent transactions, upcoming bills.
- "More" is a list: Accounts, Budgets, Goals, Recurring, Settings. Debts sit within Accounts (their own section there, ADR-037). Budgets also appear as a Home card.
- **Add flow (target ≤ 3 taps + amount):** sheet opens with the keypad focused → amount → category grid (recent first) → Save. Account defaults to last used. Expense/Income/Transfer toggle sits at the top. Optional fields (date, note, split, payee) are collapsed.
- One-handed: primary actions in the bottom 40% of the screen. Sheets instead of full-page forms where possible.

## 5. Windows desktop (expanded ≥ 1024 dp)

Persistent left sidebar (collapsible to rail at 840–1024):

1. Dashboard 2. Transactions 3. Accounts 4. Budgets 5. Analytics 6. Savings Goals 7. Recurring 8. Settings. Debts and cards sit within Accounts.

- **Dashboard**: multi-column grid (net worth, available, cash flow chart, budgets, upcoming, recent).
- **Transactions**: data table with sortable columns, multi-select, inline filters (date, account, category, amount range, type, text), and a **detail pane** on the right (master–detail) instead of navigating away.
- **Accounts**: list + detail with register view (running balance) and a **Reconcile** mode. A credit card's detail adds its credit (available, limit, used bar), its last statement ("Statement balance", "Left to pay"), the payment line ("Payment due Nov 25 (in 4 days)", "Paid in full", or "Payment overdue: was due …" in the error colour) and "Statement of Nov 5 · next on Dec 5" (M4.2b). **Pay** on any liability opens Add as a transfer to it, with what is due filled in for a card.
- Keyboard: `Ctrl+N` new, `Ctrl+F` search, `Ctrl+1…8` sections, `Del` delete (with undo), `Enter` open, `Esc` close pane. Full focus traversal.
- Mouse: hover reveals row actions, right-click context menu.
- Medium width (600–1024): nav rail + single pane.

## 6. Breakpoints

`compact < 600` · `medium 600–1023` · `expanded ≥ 1024` · `large ≥ 1440` (dashboard adds a third column). The layout follows **width**, not platform, so a resized Windows window or an Android tablet behave correctly.

## 7. Key UX rules

- Every destructive action has **undo** (snackbar, 6 s) or a confirm dialog when undo is impossible (restore, delete account with history).
- The Free limit is visible before it is hit ("3 of 5 accounts"). The upgrade sheet explains; it never blocks viewing or editing existing items.
- Empty states teach the first action ("Add your first account. Start with the cash in your wallet.").
- Onboarding (≤ 4 screens, all skippable): currency (PHP default) → first account + opening balance → pick starter categories → done. No sign-up step.

## 8. Accessibility checklist (per screen)

Contrast AA · semantic labels for money (`MoneyText`) and charts (summary text + data table alternative) · 200% text scale without truncating amounts · focus order on desktop · no colour-only meaning · reduce-motion respected.

## 9. Phase 1 prototypes to deliver

Dashboard (compact + expanded), Add Transaction sheet, Transactions list/table, Account detail, Budget overview, in both themes, built as real Flutter screens on fake in-memory data so they double as golden tests.

## 10. Implementation (M1.2, 2026-11-21)

| Piece | Location |
|---|---|
| Colour tokens (`CentsyColors` light/dark, `ThemeExtension`) + spacing, radii, motion, touch targets | `lib/design_system/tokens.dart` |
| Theme (`buildCentsyTheme`): explicit `ColorScheme` from tokens (no seed), Inter type scale, money styles (`CentsyText`, tabular figures), component themes | `lib/design_system/theme.dart` |
| WCAG contrast utility | `lib/design_system/contrast.dart` |
| `MoneyText` (roles: balance, income "+", expense "−" not red, problem, muted; spoken label) | `components/money_text.dart` |
| `AmountInput` + `AmountInputFormatter` (exact `Money`, currency decimals, 13 integer digits max, comma accepted as decimal point) | `components/amount_input.dart` |
| `BudgetProgressBar` (integer %, bands from the engine rule: near the limit from 80 %, over only above the limit; "left"/"over", spoken status) | `components/budget_progress_bar.dart` |
| `SectionCard`, `StatTile`, `EmptyState`, `ProBadge` | `components/cards.dart` |
| Design gallery (debug builds: Settings → "Design system (debug)", route `/settings/design-system`) | `gallery/design_gallery_page.dart` |

Inter 4.1 (Regular/Medium/SemiBold, SIL OFL) is bundled in `assets/fonts/inter/`. Read colours through `context.centsy` and money styles through `context.centsyText`; never use hex literals in widgets.

**Verification:** 53 contrast checks (every text token on background/surface/muted, "on" pairs, input borders, all 8 chart colours, both themes); component tests (formatting, spoken labels, colours, tabular figures, input rules for PHP/JPY/KWD, budget maths and bands); golden images of the gallery (phone and desktop × light and dark, rendered with the real fonts, `test/design_system/goldens/`); a layout regression test at widths 0–840.

## 11. Prototype screens (M1.4, 2026-11-21)

Built as the real screens on sample data (ADR-028): Dashboard, Transactions (search, filters, day groups; details sheet on phones, details pane on wide windows), Accounts and Account detail (register with running balance; credit card used/available/limit/due), Budgets (month switcher, totals, per-category bars), Add transaction (Expense/Income/Transfer, amount, category grid, account, date, note; validation). Goldens: `test/features/prototype/goldens/`.

Changes from the review of the goldens at 390 px:
- **`StatGroup`**: three figures side by side only when each gets ≥ 156 px; otherwise stacked label/amount rows (amounts were cut off).
- **Phone nav label "Activity"** for Transactions ("Transactions" wrapped in a 5-slot bar at 360–390 dp). Desktop keeps "Transactions".
- **Horizontal card strips** use widths that let the next card peek, so they read as scrollable.
- **Account registers** omit the account name in row subtitles (it is implied), so categories are not truncated.
- **`SectionCard` no longer merges its content into one screen-reader node** (Material `Card` default). Rows inside sections are announced individually (regression test).

## 12. Tokens v2 (redesign R1, 2026-11-21)

Following the redesign audit (`docs/REDESIGN_AUDIT.md`) and the 70 / 20 / 10 balance (stable surfaces / Liquid Glass / accents):

| Group | Values |
|---|---|
| Typeface | Montserrat 400/500/600 (tabular figures for all money styles, enforced by `tabular_figures_test.dart`) |
| Icons | Material Symbols Rounded, weight 400, optical size 24; selected = same glyph with `fill: 1`. Sizes: `IconSizes` sm 18 · md 20 · lg 24 · xl 32 |
| New colours | `savings` (muted teal), `glassFill` (86 % tint), `glassBorder` (edge highlight), `glassShadow`, `onGlass`, `onGlassSecondary` |
| Glass | `Glass.blurSigma` 18, border 1 px; only for floating navigation, sheets, dialogs and toolbars |
| Radii | adds `xl` 28 (floating bars) |
| Motion | `state` 150 ms · `enter` 220 ms · `exit` 160 ms · `page` 260 ms; `Motion.of(context, d)` returns zero under reduced motion |
| Heights | button 48 · input 56 · list row 56 · nav bar 72 |
| Shadows | `Shadows.floating` (one soft shadow); everything else flat |

**Contrast on glass:** text on glass is tested against the glass tint composited over a solid black *and* a solid white pixel (the extremes of anything that can scroll underneath), and glass must stay ≥ 80 % opaque. Expenses remain neutral; red stays reserved for problems (product-owner decision).

## 13. Glass and feedback components (redesign R2, 2026-11-21)

**Where glass is allowed:** the phone navigation bar, sheets that hold navigation or choices, dialogs, toolbars and toasts. Never behind balances, lists or charts: sheets that show amounts use `showCentsySheet` without `glass` (opaque).

| Component | Use | Notes |
|---|---|---|
| `GlassSurface` | Base of every glass element | Blur σ 18, `glassFill` (86 %), `glassBorder` hairline, floating shadow drawn outside the shape only. Sets `onGlass` as default text/icon colour and `onGlassSecondary` for list icons. Contains a transparent `Material` so ripples and row highlights show |
| `GlassScope` | Reduce transparency | `reduceTransparency: true` (future Settings switch) or platform high contrast renders glass as opaque `surface` with `border` |
| `FloatingGlassBar` | Phone navigation | Holds the `GlassDock` (§28; it wrapped the Material `NavigationBar` until N1); about 64 px high, 12 px from the edges, above the gesture inset. Use with `Scaffold(extendBody: true)`; scrolling pages add `MediaQuery.paddingOf(context).bottom` |
| `showCentsySheet` | Bottom sheets | `glass: true` draws its own drag handle in `onGlassSecondary`. The backdrop is "Close" to screen readers (`sheetBarrierLabel`; Flutter says "Scrim") |
| `GlassDialog` / `showGlassDialog` | Confirmations | Names its route for screen readers; rightmost action is primary |
| `GlassToolbar` | Floating actions (e.g. Add screen save bar, R4) | Prefer filled and icon buttons on glass |
| `showToast` / `ToastCard` | Short feedback | Tones info, success, problem (icon + colour, never colour alone); optional action such as Undo; replaces the current toast |
| `CategoryIcon` | Category glyph in lists and pickers | Tint at 14 % over `surface` (`tintContainer`); default tint `primary` |
| `Skeleton`, `SkeletonBox`, `SkeletonRows` | Loading | One "Loading" label for screen readers; pulse `Motion.pulse` (1.2 s loop, exempt from the 300 ms transition limit), still under reduced motion |
| `ErrorState` | Load/save failures | Live region; optional "Try again". Say that data is safe when it is |

All pairings are in `contrast_test.dart`: text on glass ≥ 4.5:1 and status icons ≥ 3:1 over solid black and white behind the glass; tinted icons ≥ 3:1 on their containers.

## 14. Dashboard (redesign R3, 2026-11-21)

- **One dominant figure:** "Available to spend" in `MoneySize.hero` (40/48, w600, −1 tracking) on a borderless `surface` block (radius lg). It is the only hero-size amount on any screen. `hero` scales down to fit; other sizes fade.
- **Order:** balance (with net worth and owed) → quick actions → this month → accounts → recent → budgets → coming up. On two-column layouts, the lists move to the right; on three zones (≥ 1150 px content width): overview · activity · accounts and budgets.
- **Rhythm:** 24 px between sections, 12 px inside a group (balance + quick actions).
- **Quick actions:** three equal tiles with a `CategoryIcon` and a short label; screen readers hear "Add expense", "Add income", "Add transfer". Income is the only coloured one (success); the others stay neutral (primary).
- **Month result:** the cash-flow line pairs an icon (trending up/down), words and colour, never colour alone.

## 15. Transactions and Add (redesign R4, 2026-11-21)

- **Rows:** `CategoryIcon` tinted by type: `primary` for spending, `success` for income and refunds, `textSecondary` for transfers. The amount sign carries the same meaning, so colour is never the only cue.
- **Day headers:** superseded by §22 (each day is a list group under a section header).
- **`FilterPills<T>`:** removed in v2 D5; Activity's filters are a `CentsySegmented` (§22).
- **`CategoryTile` / `CategoryGrid`:** about 84 px columns (3–6). Selected = `primaryContainer` fill plus a 1.5 px `primary` outline. Names wrap at spaces only; long single words shrink (min 10 px).
- **Add screen:** two rows of most-used categories with "All categories" last (opens a glass sheet). The save button lives in a full-width `GlassToolbar` floating above the keyboard, laid out by `SaveBarScaffold` (account, debt and recurring forms too): the form scrolls under the bar and its end clears it, and while the keyboard is up the form stops at the bar, so the field being typed in is never behind it (M7.5).

## 16. Wallets and budgets (redesign R5, 2026-11-21)

- **`WalletCard`:** filled with the account's card colour since N3 (§29); before, `tintContainer` of the type's tint. Radius lg, no border. Name top, balance (`title`) and type bottom; credit cards add a 4 px used bar. Two per row on phones (min 160 px).
- **Account detail:** the same tint behind the balance header; buttons sit outside the tint.
- **`BudgetRing`:** 128 px, 12 px stroke, `surfaceMuted` track, band colour (`budgetStatusColor`). The percentage is written inside (band colour once near or over) and spoken ("Spent 76 percent of budget").
- **Status pills:** icon + count + words on the band's tint container.
- **Desktop:** Accounts, account detail and Budgets switch to two columns at 900 px.
- **`CashFlowChart`** (M3.7): money in (`success`) and spent (`chart[1]`, sand: expenses are not red) as paired 12 px bars per month, scaled to the largest amount; the selected month sits on a `surfaceMuted` pill with a bold label. Each month is one screen-reader button ("October 2026: money in plus 36,500.00 Philippine Peso, spent 18,240.00 Philippine Peso"); the legend is decorative. Tapping a month opens it.
- **`ComparisonChart`** (M4.5b): one measure per piece of a period, with last year as a neutral `textSecondary` bar to its left. That colour is a text token (AA), so it clears 3:1 for graphics in both themes.
  - Colours: this period in `chart[1]` (spent) or `success` (money in).
  - Bars narrow with the number of pieces, down to 1.5 px for a month by day.
  - Labels thin out to what fits (every 4th day on a phone). Every piece keeps its screen-reader label: "October 2026: 18,240.00 Philippine Peso, last year 16,400.00 Philippine Peso".
  - Tapping a piece opens it where that means something (a month, a year).
- **`MonthSwitcher`** (shared): "‹ November 2026 ›", used by Budgets and Analytics. `YearSwitcher` (Analytics) does the same for years.

## 17. Motion and accessibility (redesign R6, 2026-11-21)

- **Durations:** state 150 ms, enter 220 ms, exit 160 ms, page 260 ms; nothing over 300 ms (tested). The skeleton pulse (1.2 s loop) is ambient, not a transition.
- **`CentsyPageTransitionsBuilder`:** fade + 2 % rise, all platforms.
- **`Entrance`:** fade + 3 % rise, once, 40 ms stagger for at most two steps.
- **`MoneyText(animate: true)`:** crossfade + small rise for figures that change while visible. Use on headline figures only, not in lists.
- **Reduced motion:** every component above is instant when `MediaQuery.disableAnimations` is set.
- **Large text:** widen layout thresholds with `textGrowth(context)` (body-size growth), never `textScaler.scale(width)`. Large amounts shrink to fit; no amount may be cut off at 200 % (tested on every screen, linear and non-linear scaling).

## 18. Redesign v2 foundations (D1, 2026-11-29)

Direction A "Petrol & Brass" (palette and type: BRAND_IDENTITY §4, §5; decision: ADR-058; plan: REDESIGN_V2_AUDIT.md).

| Piece | Rule |
|---|---|
| **Canvas, not boxes** | `SectionCard` keeps its API. Its title now sits on the canvas as a `SectionHeader` (titleMedium 700, optional action at the end, capped at half the row), and its content rests on an `ObjectSurface` |
| `ObjectSurface` / `objectDecoration(c)` | The one look for objects: `surface`, radius lg 20, no border. Light: `Shadows.object` (1 px contact + soft 14 px lift). Dark: no shadow, a faint `glassBorder` edge. Ripples clip to the shape |
| `MoneyText` hero and display | The symbol and decimals are 58 % size and w600: `textSecondary` for balances and expenses, the role colour otherwise. The text, the spoken label and `find.text` are unchanged (`Text.rich`). `MoneyText.splitParts` does the split; joined, the parts always equal the text |
| `SplitBar` | The signature two-sided bar: first side `success`, second `borderStrong` by default, with the brass cent on the seam. Shares are integer per mille (`splitPerMille`, BigInt, negatives as zero); a non-zero side keeps at least 3 %. One spoken node: "Money in 36,500.00 Philippine Peso, spent 7,314.75 Philippine Peso". The seam slides in once (instant under reduced motion) |
| `CentsySegmented` / `CentsySegment` | The only segmented control (replaces `SegmentedButton` in Add, Analytics, Settings, Recurring form, Debt form and the goal sheet). A pill track (`surfaceMuted`) whose thumb (`surface`; `primaryContainer` in dark) slides in `Motion.state`. The chosen label is w700, never colour alone. Segments are equal width, sized to the widest label, and each takes the full 48 px height (the thumb alone is inset). Its API mirrors `SegmentedButton`'s single choice |
| Type | Manrope; headings and figures 700 |

**Later steps:**
- `FilterPills` was removed and the glass collapsing header built in D5 (§22).
- Per-screen composition comes in D2–D9.

## 19. Navigation (redesign v2 D2, 2026-11-29)

| Piece | Rule |
|---|---|
| Names | One name per place everywhere: **Activity** (was Transactions) and **Reports** (was Analytics) in the bar, the sidebar and the screen title. Only Home is shorter on the phone bar |
| Phone bar, fifth slot | Always **More** with the menu icon. It is selected (filled pill) while a More place is open, but never takes that place's label or icon, so all five labels stay on one line at 360 dp (`nav_bar_golden_test.dart`, one golden per section). Its tooltip names the open place |
| More sheet | Glass, as navigation. Each place shows an icon tile, its name (700) and a one-line live summary (`more_summaries.dart`, built from the screens' own view models). The open place has a `primaryContainer` tile, the word **Open** (never colour alone) and `selected` semantics. Settings sits below a divider |
| Summaries | Counts and shares only, never amounts: the sheet is glass (amounts stay on opaque surfaces, §13), and opening navigation should not put balances on screen. Accounts: open accounts and payments due within 7 days. Budgets: % of this month's limits used, and categories over. Goals: active · done. Recurring: due now · coming up (or paused). Loading shows a blank line, so rows never change height |
| Wide sidebar | The logo sits at the top, above **New transaction**. The dashboard's app bar then shows "Dashboard" instead of the logo. The phone and the medium rail are unchanged |

## 20. Canvas composition and the dashboard (redesign v2 D3, 2026-11-29)

| Piece | Rule |
|---|---|
| `HeroStage` | A screen's one dominant figure on an object surface: label (`labelLarge` 600, secondary), the amount at `MoneySize.hero`, a caption saying what it counts, then a hairline and an optional footer of supporting figures. No glass, no gradient, no icon competing with the amount. Screen readers hear the label, then the amount |
| `SplitSummary` | The split with its figures: the first side's label and amount at the start, the second's at the end, each marked with an 8 px dot in its side's colour, and the `SplitBar` below. Each figure is one spoken unit; the bar is left out of semantics because it would repeat them. When a half is narrower than 140 px × text growth, each label sits above its amount instead (at 200 % text a label beside a long amount wrapped a letter per line). Amounts shrink to fit; they are never cut off |
| `ListGroup` | One continuous list: an optional `SectionHeader`, one object surface, rows separated by 1 px `border` hairlines. Dividers start under the rows' text (`ListGroup.iconRowIndent` for rows that start with a 40 px icon). Each row is its own semantics node, so a lone row never takes in the header (M7.5). Replaces a `SectionCard` around a list |
| Dashboard hero | Available to spend, then Owed on cards & loans and Net worth in the order of the equation. **What you have** joins them only when it differs from Available to spend; when every asset is spendable it repeated the hero |
| This month | A `SplitSummary` of money in (`success`) against spent (neutral `borderStrong`; expenses are not red), then the result: **Cash flow** with "Kept N% of money in" (nearest percent, never 100 while anything was spent nor 0 while anything was kept), or **Spent more than came in** in `error` with a trending-down icon. Then a hairline and Where it went |
| Accounts (phones) | Since N4, a deck of wallet cards (`CardStack`, §30) in line with the content. Before N4: a strip to the window's edges with the third card peeking |
| Lists | Recent, Budgets, Coming up and the wide-window Accounts are list groups. Rows with an icon use the transaction row's insets (8 px) and gap (12 px), so every list lines up |
| Quick actions | Object surfaces like the hero, instead of flat tiles |

## 21. Forms: the Add screen (redesign v2 D4, 2026-11-29)

| Piece | Rule |
|---|---|
| `AmountInput(plain: true)` | A screen's main amount: `moneyHero` figures on the canvas, no box, end-aligned after the currency sign (`moneyDisplay`, secondary). The label always floats above it at label size. A 1 px `borderStrong` line underneath becomes 2 px `primary` while focused, or `error`. The "0.00" hint is in `borderStrong` (3:1 on the canvas, enough for large text), lighter than typed figures. `color` tints the figure: Add uses `success` for income and refunds, and leaves expenses neutral. The boxed default stays for sheets until their own step (D6–D7) |
| `nearLimitCounter` | `TextField.buildCounter` for fields with a `maxLength`: nothing until the text is in the last fifth of the limit (at least 10 characters), then "38 characters left" in secondary ink. The limit itself is unchanged. Use it instead of the default "0/200" counter, and instead of hiding the counter with `counterText: ''` |
| Option rows | Settings of a form that are not typed (date, split) are full-width rows in a `ListGroup`: a 24 px secondary icon, what it is, an optional one-line explanation, the current value at the end (`bodyLarge` 600) and a chevron. Each row is one spoken button ("Date, Today"). They replace chips |
| Add order | Type, amount, category (or From and To), account, payee, date and split, note, files. What a transaction was for comes before who it was with: the category is required and drives budgets, the payee is optional. The glass save bar floats at the bottom as before; no amount on the glass |

## 22. Activity: the glass header and day groups (redesign v2 D5, 2026-11-29)

| Piece | Rule |
|---|---|
| `GlassHeader` | A long screen's header, the first sliver of its `CustomScrollView` (it is a `SliverAppBar`). A large `headlineLarge` title on the canvas collapses into the 18 px toolbar title as the page scrolls; an optional `bottom` (Activity's search) stays pinned. Clear while nothing is beneath; once content scrolls under it: blur σ 18, `glassFill` and a `border` hairline. The large title is excluded from semantics; the toolbar title is always in the tree (drawn transparent until collapsed), so the page is named once. `titleSpacing` is the page's side padding, so both titles line up with the content |
| One blur on screen | `BlurBudget(spent: true)` wraps the phone shell's pages, because the floating glass nav bar always blurs. A header under a spent budget, or under Reduce transparency or high contrast, is the **opaque canvas** with the hairline, never a tint without blur: the 86 % tint alone shows rows as ghost text behind the title (seen in the D5 goldens). So on phones the nav bar is the glass; on wide windows (no bottom bar) the header is |
| Search in the header | The pinned search field's height grows with the text size (`_SearchBar.heightFor`: the 24 px line, 12 px padding, at least 48 px). A clear button ("Clear search") appears once something is typed |
| Filters | One `CentsySegmented(dense: true)` (8 px beside each label instead of 12). On phones it stretches across the content; when the labels need more (360 px, large text) the row scrolls sideways inside a full-width scroller whose padding is the page's side padding, so a few pixels of overflow use up the gutter before any segment is cut off. Its own width on wider windows |
| Day groups | Each day is a `ListGroup`: the day as its `SectionHeader` title and what was spent that day (per currency, secondary, "Spent that day") at the end, then that day's rows between hairlines indented under the text (`iconRowIndent`; table rows: `sm + sm + 32 + md`). Days are built one at a time as they scroll into view. Wide windows keep the table, with column headings over the rows inside the groups |
| Details (pane and sheet) | Category icon and title, then the amount in `MoneySize.display`, then the facts as label and value rows between hairlines (value at the end; a note goes under its label). Each row is one spoken unit ("Date, Today"). Then files, Edit and Delete, and Record a refund. The phone sheet scrolls when it is taller than the screen |
| Tests near a pinned header | `ensureVisible` leaves its target at the list's top edge, under a pinned header, so a tap hits the header. Test helpers use `reveal(tester, finder)` (`app_harness.dart`), which centres the target. `titledAppBar(title)` finds a header's `AppBar` once, although it holds the title twice |

## 23. Accounts, debts and reconcile (redesign v2 D6, 2026-11-29)

| Piece | Rule |
|---|---|
| Wallets | `WalletCard` is an `ObjectSurface` in its card colour (§29; was the type's soft tint before N3) with the object shadow (none in dark), one spoken unit (`MergeSemantics`) with a tap action. The same card on Accounts and in the dashboard's deck (§30; a horizontal strip before N4) |
| Section captions | `SectionHeader` takes an optional `caption`: one line under the whole row, so a figure in `trailing` (a group's total) stays on the title's line. Accounts uses it for "What you have", "What you owe" and "Debts"; the debts' "Owed to you" / "You owe" rows line up with it |
| A page's figure | Account, debt and reconcile pages lead with the type's tinted icon (32 px `CategoryIcon`) and its name on the canvas, then one `HeroStage`: the balance or amount owed; what is still owed (muted once paid back); the reconciliation's difference (problem colour until it is zero). Actions stay on the canvas below it |
| The split | A card's credit is a `SplitBar`, used against available (warning colour from 80 % used); a debt is paid back against still owed (red while overdue), on its card and its page. Both keep their spoken summary ("Credit used: 17 percent of limit", "Paid back: 40 percent"); the bar inside is excluded. Figures are not repeated in a `SplitSummary`: the hero already holds one side |
| Registers and facts | An account's history is one `ListGroup` (`iconRowIndent`, running balance at the end of each row). A debt's Details are label and value rows between hairlines, each one spoken unit; its History is one group, payments open for editing. Reconcile's transactions are one group with dividers under the titles, past the checkbox |
| Amounts in sheets | The main amount of the debt payment and "lend / borrow more" sheets, and of the statement form, is the `AmountInput(plain: true)` figure from Add. Secondary amounts (interest) stay `compact`. The statement's edit sheet is now opaque: it holds an amount, and glass never sits behind figures (§13) |

## 24. Budgets, goals and recurring (redesign v2 D7, 2026-11-29)

| Piece | Rule |
|---|---|
| Budgets | The month's `HeroStage` is what is left ("Left to spend"), or "Over budget" in the problem colour. Its caption names the month and how many categories have limits. Below the hairline: the `BudgetRing` (96 px) beside Budgeted and Spent (label above amount, so both fit beside the ring at 360 px; stacked under the ring when the text is large), then the status counts. The limits are one `ListGroup` (`iconRowIndent`), each row a category icon and its bar, tap to change |
| Goals | An active goal is an `ObjectSurface`: name and percentage, a `SplitSummary` of Saved against To go in the savings colour, then its status (with a check or warning icon when reached or overdue, never colour alone) and how it is saved. The card no longer has a ring. Done and archived goals are one `ListGroup` of two-line rows with a 40 px `GoalRing` |
| Goal page | `HeroStage` "Saved" with "Target ₱…" as caption; footer: the `SplitBar` (Saved / Still to save), the percentage and the status. Details are label and value rows (the label takes up to three fifths and wraps; values end-aligned, amounts scaled down at large text); History is one group. "You reached your target" is an object in the savings tint; a linked goal's note sits on the canvas |
| Recurring rows | Two lines: name and amount, then the status (coloured and bold when it waits for you, red when it needs a fix) with the account under the amount (at most 40 % of the width, cut first). The schedule moved to the details. Due rows keep Record and Skip under the text. Sections (Due, Coming up, Paused, Ended) are `ListGroup`s |
| Recurring page | The type and category (or the accounts of a transfer) on the canvas with a 32 px icon, then `HeroStage` "Each time" with the schedule as caption and when it is next due as footer. Details, Next dates and Recorded are list groups; a template that needs a fix shows an object in the error tint |
| Rings | `GoalRing` and `BudgetRing` fit their label inside the stroke and scale it down rather than overflow at large text. Below 56 px a goal ring uses a 4 px stroke and a small figure |
| Sheets | The budget limit, goal (new or edit), set aside / take back and record sheets are opaque: they hold amounts (§13). Their main amount is `AmountInput(plain: true)`. Name, note and payee fields in goals and recurring use `nearLimitCounter` instead of hiding the counter |

## 25. Reports (redesign v2 D8, 2026-11-29)

| Piece | Rule |
|---|---|
| Summary | The period's result is the `HeroStage`: "Cash flow", or "Spent more than came in" in the problem colour (said in words as well as colour). Caption "Money in minus spending", with ", so far" while the month or period is under way. Below the hairline: the `SplitSummary` of Money in against Spent, as on the dashboard. Month, Year and Custom share it |
| Insights | The sentences (what was kept, the daily average, comparisons, other currencies, an empty or future period) are one `ListGroup` titled "Insights": an icon (20 px, secondary) and the sentence per row, dividers under the text |
| Charts | Each chart sits under a `SectionHeader` on one `ObjectSurface`. One emphasis colour, the rest muted: in the cash flow chart money in is the success colour and spent is `borderStrong`, the split's colours; in the comparison chart this period is the emphasis (primary for spent, success for money in) and last year is `borderStrong` (at least 3:1 against the surface in both themes). The brass chart colour is no longer the spending series |
| Categories | "Where it went" and "Where it came from" are `ListGroup`s (`iconRowIndent`): icon, name and amount, the share bar (primary for spending, success for income, the same as the chart above) and the caption. An empty list is one sentence inside the group |
| Wide windows | Summary and chart on the left (2 parts), categories on the right (3 parts), as before |
| Empty and locked | The first-run empty state sits on the canvas (D10, like every empty state); the Pro card stays a `SectionCard` with its badge |

## 26. Settings and the remaining screens (redesign v2 D9, 2026-11-29)

| Piece | Rule |
|---|---|
| Settings | Each section is a `ListGroup` (Account, Appearance, Money and dates, Notifications, Your data, Privacy), 24 px apart. Every row starts with an icon, switch rows included, so every divider starts at `settingsRowIndent`, under the text. The theme row is its icon and "Theme" with the segmented control under it. What Centsy does with your data is a note under the Privacy group, not a row inside it |
| Exchange rates, Data check | Lists of rows are `ListGroup`s: one group per currency pair, and "What was found" with a count per kind |
| Explanations with an action | Your data (Back up, Restore, Export), Account, Plan, Sync, Cloud backup and Delete account keep `SectionCard`: a sentence or two and a button, under a header, on one object surface. `SectionCard` is that header and surface, so these already follow the canvas |
| Amount fields | The recurring form's amount and a new debt's amount are `AmountInput(plain: true)`, the form's hero figure, as on Add. The account form keeps boxed fields: its opening balance and credit limit are optional, and a hero-size figure would make them look required |
| Character limits | Names, notes and email fields use `nearLimitCounter`. The one-time sign-in code (14 characters) keeps its counter hidden: a near-limit counter would show from the first digit |

## 27. QA fixes and the second audit (redesign v2 D10, 2026-11-29)

| Piece | Rule |
|---|---|
| Empty, error and not-found states | Always `EmptyState` / `ErrorState` on the canvas, never inside a `SectionCard`. A box around one sentence is the "stack of boxes" the audit removed (A1). Applies to Budgets, Goals, Recurring, Reports, Sync review ("Nothing is waiting for you", and its read error with Try again) and Account in a build without a backend |
| Brand mark in empty states | `EmptyState(brand: true)` draws the two-tone C (48 px) in the disc instead of an icon. Only for the first-run "nothing yet" welcome (the dashboard's "No transactions yet"); a feature's empty state keeps its icon, which says what goes there. The mark is decorative (excluded from semantics); the title is read |
| Amounts | Every screen's or sheet's main amount is `AmountInput(plain: true)`, including a cross-currency transfer's "Amount received", the other side of the same money. Boxed fields remain only where the amount is optional (account form, onboarding's opening balance); `compact` only inside rows (split lines, a debt payment's interest) |
| Sidebar on short windows | The rail scrolls when the window is shorter than its destinations (Windows allows 530 px of content; the labelled rail needs about 640 px, more at large text) instead of overflowing. Its height is measured at its real width, so "New transaction" wraps in the measurement as it does on screen. The safe area sits outside the scroller, so scrolled items stop below the status bar (M7.5) |
| Lists under a pinned header | A list's rows are one `FocusTraversalGroup`. Reading order otherwise puts a row half under the pinned header in the search field's band, and Shift+Tab from the top visible row jumps to the search. The pinned header itself is a scroll obstruction, so each focused row is revealed below it |
| Category grids | Columns are chosen from the labels shown: as many as the width allows (tiles of about 84 px, 3 to 6), less one while the longest single word would not fit at full size, down to 3. Add chooses its quick picks and columns together (two rows, the last slot "All categories") and passes the count to the grid. Labels shrink only as a last resort at 3 columns (very narrow screens, large text), never below 10 px before text scaling, because a word broken mid-way reads worse. With the default categories, "Transportation" is among the first picks, so phones show 3 columns and 5 picks |

## 28. The navigation dock (redesign N1; raised Add F1, refined F3–F7, 2026-11-29)

| Piece | Rule |
|---|---|
| `GlassDock` | The phone's navigation: Home, Activity, ＋ Add, Reports, More, in equal 62 px slots on a floating `FloatingGlassBar` that hugs them (F6: as wide as its places need at the text size, centred; the screen less its margins at most, where the slots shrink, never below 48 px) (blur σ 18, 86 % tint, hairline edge, outset shadow, 12 px from the screen edges, above the gesture area). Replaces Material's `NavigationBar`, whose indicator covers only the icon. Same destinations, routes and More sheet |
| Active place (F7) | No indicator shape: the active place's outlined icon and its label are in `GlassDock.activeColor` (`primary`; in dark mode lifted 20 % toward white so the 12 px label keeps 4.5:1 on sheened glass over any page, tested), the label at 500 against 400 for the others; screen readers announce the selected state. The colour crossfades in `Motion.enter` (instant under reduced motion). History: N1's capsule filled the whole slot; F3's 56 × 32 pill behind the icon was still the one solid shape beside the raised Add and weighed down its side, so the product owner had it removed (2026-11-29). The press ripple keeps the slot's concentric corners |
| Size (F3) | The glass is 68 px tall at the default text size (`GlassDock.height`: 8 px above and below, a 32 px icon box (`GlassDock.iconBox`), 4 px, one 16 px label line; 6 px at the ends); each place is a 52 px target. The product owner found a 60 px first pass too thin (2026-11-29). Labels are `labelSmall` (12/16; 400, the active one 500 (F6, product owner: lighter)) |
| Icons (F3) | One family of outlined Material Symbols Rounded glyphs of about the same size and stroke, so no slot looks heavier: Home `home_rounded`, Activity `receipt_long_rounded`, Reports `analytics_rounded`, More `grid_view_rounded`; 24 px, weight 300 (`GlassDock.iconWeight`, F6: a lighter stroke than the default 400), outlined (fill 0) in every state, the active one included (F5, product owner: "Material 3 outlined rounded"; the brand colour and the 500 label mark the active place, F7). The tablet and desktop sidebars keep Material's filled selected icon. They replaced `space_dashboard` (a solid block when filled, and not a "home"), `insights` (a spiky line with sparkles) and `menu` (three thin bars). Home and Reports are the destinations' own icons, so the tablet and desktop sidebars use them too; Reports' empty state uses `analytics_rounded` as well. Product-owner choice (2026-11-29) from rendered alternatives |
| Other places | Outline icon and 500 label in `onGlassSecondary` |
| Add (F1) | The raised round button: 56 px, its centre 6 px above the dock's top edge (`GlassDock.actionLift`, F4; it rises 34 px), in a notch cut into the glass (`NotchedPillBorder`: 6 px gap, the smooth shoulders of Material's `CircularNotchedRectangle`, the pill's corners). Fill `GlassDock.actionGradient`: `primary` deepening by 16 % away from its ink, so `onPrimary` only gains contrast (tested at both ends, both themes); one close shadow (12 px blur, 4 px down; 6 and 2 while pressed) that hugs the button instead of falling onto the glass and the "Add" label (F4). A 28 px rounded `add` icon, no text on it; "Add" is written under the notch on the other labels' line and is part of the same target. Pressing scales it to 0.94 in `Motion.state` (none under reduced motion). No haptics (none in the app). Product-owner decisions (2026-11-29): Manrope stays (the brief asked for Montserrat), a notch rather than an overlap, no haptics |
| Notch and glass | The clip, blur, tint, edge and sheen follow the notched outline (`GlassSurface.shape`); the outside-only shadow is cast from the outline without its notch (`NotchedPillBorder.hull`), so the notch shows only the page: a shadow cast into it pooled as a dark bowl under the button, worst in dark mode (F4). The notch follows the button (its centre 6 px above the edge), so it is 28 px deep and "Add" has 16 px of clear glass above it; with Reduce transparency the dock is solid and still notched. Taps in the notch's gap and in the band beside the raised button reach the page. Pages pad for the rise (the Scaffold reports the taller bar) |
| Places beside it | Home and Activity on the left, Reports and More on the right, equal slots; the middle keeps 76 px free under the notch (84 before F6). Every place keeps a 48 px target from 320 to 430 px wide |
| Keyboard (F3) | The dock stays at the screen's bottom, behind the keyboard; it never rides up over the page, and the focused field stays in view (adaptive_shell_test). Safe area: the glass sits `max(gesture inset, 12 px)` above the bottom edge and at least 12 px in from each side, centred at any width; taps beside a narrower dock reach the page |
| Sheen | `GlassSurface(sheen: true)`, floating bars only: white fading out by mid-height (`Glass.sheenLight` 45 %, `Glass.sheenDark` 6 %), painted under the content. None with Reduce transparency or high contrast. Text and icons on sheened glass are in `contrast_test.dart` at full sheen, over black and white, in both themes |
| Text size | Labels follow the system size up to 130 %, then the tooltip names the place; the dock keeps one line of labels at 200 % |
| Screen readers | Each slot is one button with its label (More: "More, Budgets open" while a More place is open) and a selected state; tooltips are not read twice. The raised button is one button, "New transaction"; screen readers and Tab go left to right (Home, Activity, New transaction, Reports, More) although it sits higher, by explicit sort keys and focus order |
| Cost | Same blur as before; on the Android emulator (profile, three runs each) glass and opaque raster times overlap (2.7–3.9 vs 3.3–3.6 ms average). With the notch (F2, three runs): glass 3.4–4.2 ms, opaque 2.1–4.8 ms average, still overlapping; the notched clip adds nothing measurable |
| Checked on devices (F2) | Android emulator (427 × 952): the raised button is centred on the glass's top edge, the glass ends above the gesture area, and a real tap opens New transaction (`integration_test/app_shell_test.dart`) |

## 29. Institution branding and card colours (redesign N2, 2026-11-29)

Glass is for navigation (§28). Account cards instead take the look of their institution (ADR-059).

| Piece | Rule |
|---|---|
| `InstitutionBrands` | 22 banks and e-wallets. Each has a name, aliases, a monogram and a fill colour. The colours are brand-inspired, not official, and no logos are bundled (`logoAsset` is the slot for a permitted one). The account's institution name is matched every time the account is drawn, ignoring case, spaces and punctuation |
| `BrandMonogram` | The monogram in `CardInk` on the institution's colour, in a rounded square (radius 30 % of its size), fitted to any length. Decorative: the name is always written next to it |
| `CardInk.on(fill)` | White or `#121614`, whichever contrasts more with the fill. Every registry colour and palette swatch reaches 4.5:1 (`institution_brand_test`). Fills do not change with dark mode |
| `CardPalette` | 12 swatches in hue order, from mid to deep tones: Ink, Navy, Blue, Teal, Green, Olive, Amber, Orange, Red, Berry, Purple, Stone |
| `accountCardColor` | The chosen colour, else the institution's, else the account type's card colour (`accountKindCardColor`: Cash Green, Bank Navy, Savings Teal, E-wallet Blue, Investment Purple, Owed to you Olive, Other asset Stone, Credit card Ink, Loan Berry, Other liability Red) |
| `WalletCard` (N3) | Filled with `accountCardColor` in both themes; name, balance, type and icons in `CardInk`. The institution's monogram, outlined in the ink (28 px), else the type's icon. Credit cards: a 4 px used bar in the ink on a 28 % ink track, plus a warning mark from 80 % and an error mark from 100 % (never colour alone). Press, hover and focus overlays in the ink (16 % pressed, 10 % hover and focus). Still one spoken unit with a tap action; the monogram is not read |
| Bank or provider field | Free text that suggests registry entries as you type, the ones that fit the account type first (e-wallets for an e-wallet). Each suggestion shows its monogram, name and type. A known name shows its monogram in the field. Arrow keys move through the list and Enter picks |
| Card colour | Automatic, then the palette, as 36 px swatches in 48 px targets. The chosen swatch has a 3 px `primary` ring and a check (never colour alone). A hairline keeps light swatches visible. The line underneath says what Automatic gives ("Automatic: BPI's colour.") or names the chosen colour. Screen readers hear each swatch's name, that it is a button, and whether it is chosen, in one group |

## 30. The account deck (redesign N4, 2026-11-29)

On phones the dashboard shows the accounts as a deck of cards: one in front, the next two peeking below it. Wider windows keep the list group. Product-owner decision: the deck owns vertical drags inside its own area.

| Piece | Rule |
|---|---|
| `CardStack` | One card in front at full width. The next two show 12 px each below it (`peek`), each 5 % narrower, scaled about the bottom edge so the peeks are even. Cards further back are laid out but not painted, so the deck is as tall as its tallest card and every card takes that height: nothing jumps as cards come forward, and 200 % text grows the deck instead of clipping it |
| Dragging | Up for the next card, down for the previous one; 120 px moves one card. A fling (300 px/s or faster) moves one card; otherwise the nearest card wins and a short drag springs back. Past either end the deck gives 15 % of a card and springs back. The deck wins vertical drags that start on it; the page scrolls from anywhere else |
| Motion | The front card leaves upward and fades as the next comes forward (220 ms `Motion.enter`, `Motion.curve`). Under reduced motion the card changes at once |
| Buttons | Under the deck: "2 of 5" (secondary text), then "Previous card" and "Next card" icon buttons (48 px), each disabled at its end. Hidden for a single card |
| Keyboard | The deck is one Tab stop; the cards are not. The arrow keys move it (up for previous, down for next), Enter or Space opens the front card. At either end the arrow keys are left for the page. A 2 px `primary` ring around the front card shows keyboard focus (not shown for touch) |
| Screen readers | The deck is adjustable: its label is "Accounts" and its value names the front card ("GCash, 2 of 5"), with the next and previous values for increase and decrease (swipe up or down in TalkBack). Only the front card is in the semantics tree, as one unit with its tap action. The "2 of 5" text is excluded, since the value already says it |
| Taps | Only the front card takes taps; the peeks do not |
| Checked on devices (N5) | `integration_test/card_deck_test.dart` runs the deck in the real app: drag, fling, the page scrolling from outside it, the buttons, the screen-reader value and actions, the arrow keys and Enter, on the Android emulator (427 × 952) and on Windows (a 390 × 844 view). Frame times while dragging are in IMPLEMENTATION_STATUS (N5). Since M7.5 also on a physical phone (TECNO Camon 40 Pro 5G, 393 × 886), where the drag was found rebuilding every card on every frame; the cards are now built once per build and only moved and faded while dragging. A hands-on TalkBack and Narrator session is still to do |

## 31. Large text on narrow phones: words are never broken (M7.5, 2026-12-11)

At 200 % text and the largest display size (about 300 dp wide) on a phone, labels broke inside words: "Net / wor / th" beside its amount, "Expe / nse" in a segment, "Transport / ation" in a tile, "New tran / saction" in the sidebar. The rule now: **a word is never split across lines.** Two tools carry it.

| Component | Behaviour |
|---|---|
| `TrailingRow` | A label with a figure (or action) at the end of its line. The figure goes under the label when the label's widest word would not fit beside it. Measured, not guessed: the figure's width against the label's minimum intrinsic width. With `wrapsTrailing`, the label keeps its width and the value wraps beside it, going under only when one of its words cannot fit (detail rows: "Records · When you confirm") |
| `Ellipsizes` | Marks a one-line `Text` (`maxLines: 1`) inside a `TrailingRow`. Flutter reports such text's whole length as its minimum width; this reports the width of its first word instead, so the rest shortens with an ellipsis beside the figure, but with no room for even that word ("Sal…" on a 360 dp phone at 200 %) the figure goes under it |
| `WholeWordsText` | Text that shrinks until its widest word fits its slot, and wraps only between words. It answers intrinsic sizes as full-size text, so a `TrailingRow` moves its neighbour first and the text shrinks only if it must |
| One-line labels in fixed slots | Segments, dock places, sidebar destinations and "New transaction", Home's quick actions, Record / Skip and Set aside / Take back: a `FittedBox` (scale down), so the label stays whole and gets smaller |
| Category tiles | The 10 px floor on a shrunk tile name is on the drawn size, so enlarged text can shrink as far as its longest word needs |
| Shrinking | Text is shrunk by its **drawn** size (`ShrunkTextScaler`), never by lowering its font size: Android 14+ scales text non-linearly (at 200 %, 12 sp draws at 24 dp but 14 sp at 26 dp), so a smaller font size is enlarged more and the word still broke ("Shoppin / g" on a 360 dp emulator) |

Where it is used: `StatGroup` rows, `SectionHeader` with a trailing action or total, `TransactionTile`, `BudgetProgressBar`, the breakdown legend, Home's cash flow line and Coming up rows, recurring rows, details and date rows, a goal's name and history. The recurring "Every" stepper and an account page's running balance caption wrap instead of overflowing. At normal text sizes nothing moves (two goldens shift by a pixel). `test/app/accessibility_test.dart` checks every route at 200 % for words split across lines, at 360 px, 488 px, desktop and now 300 px, with Android's own 200 % table for non-linear scaling; it also fails on a category name cut off with "…". Settings rows (titles and explanations) use `WholeWordsText`.
