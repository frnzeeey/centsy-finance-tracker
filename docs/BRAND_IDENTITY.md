# Centsy — Brand Identity (Proposal)

**Status:** Direction for review. **No logo is final.** Final assets are produced in Phase 1 after a direction is chosen.

## 1. Name

**Centsy**: "cents" + "-sy" (easy, friendly). It suggests everyday money and small amounts done right.
- Locked as the working name. The master prompt also used "Saldora" and "Censty". All docs use **Centsy**.
- **Pending before public launch:** trademark search (IPOPHL, USPTO), Play Store/Microsoft Store name availability, and domain availability.

## 2. Positioning

> For people who want to understand their money without spreadsheets or sign-ups, Centsy is a calm, private finance companion that works offline and stays free for everyday use.

Personality: **calm, trustworthy, quietly premium, approachable, precise.**
Not: gamified, loud, "hustle", fear-based ("You overspent!!").

## 3. Voice

| Do | Don't |
|---|---|
| "You've used 82% of your Food budget." | "Warning! You're overspending!" |
| "Saved on this device. No account needed." | "Sign up to unlock your data" |
| Plain words: "money in", "money out", "owed" | Accounting jargon in the UI ("debit", "credit", "equity") |
| Specific and neutral | Judgmental or celebratory about spending |

## 4. Colour

The palette below starts from the brief's reference colours. Two adjustments were made for **accessible text contrast** (the brief's muted green `#657A68` is ≈ 4.2:1 on ivory, below the AA minimum of 4.5:1 for body text). Ratios are approximate. Phase 1 includes an automated contrast test.

### Brand core
| Token | Hex | Role |
|---|---|---|
| Sage 700 (primary) | `#4F6352` | Primary actions, links, selected nav (≈ 5.9:1 on ivory) |
| Sage 500 | `#657A68` | Brand green: large text, icons, fills behind white text (white on it ≈ 4.6:1) |
| Sage 300 | `#A8B5A1` | Tints, chart series, selected backgrounds |
| Sand | `#C9BBA7` | Secondary accent, highlights |
| Taupe | `#B7AAA0` | Borders on dark surfaces, chart neutral |
| Dusty rose | `#D7A59A` | Gentle accent (goals, illustrations). **Not** used for errors |
| Charcoal | `#343A35` | Primary text (≈ 10.6:1 on ivory) |

### Light theme
| Token | Hex |
|---|---|
| background | `#F5F4F0` warm ivory |
| surface | `#FFFFFF` |
| surfaceMuted | `#E6E8E1` soft gray |
| border | `#D9DBD3` |
| textPrimary | `#343A35` |
| textSecondary | `#5E655F` |
| primary / onPrimary | `#4F6352` / `#FFFFFF` |
| success (income, on-track) | `#3F7A4F` |
| warning (approaching limit) | `#9A6B1F` |
| error (overspent, failures) | `#A4483B` (≈ 5.3:1 on ivory) |

### Dark theme (warm, not pure black)
| Token | Hex |
|---|---|
| background | `#1B1F1C` |
| surface | `#232824` |
| surfaceMuted | `#2C322D` |
| border | `#3A413B` |
| textPrimary | `#ECEBE6` |
| textSecondary | `#B4B8B1` |
| primary / onPrimary | `#A8B5A1` / `#1B1F1C` |
| success / warning / error | `#8DBF98` / `#E0B867` / `#E8998C` |

### Money semantics
- **Expenses are not red.** They display in `textPrimary` with a "−" sign. Red is reserved for *problems* (overspent budget, overdue bill, sync error). This keeps a calm screen for people who check many times a day.
- Income is shown with "+" and `success`.
- Colour is never the only signal. Signs, icons, and labels always accompany it.

### Chart palette (categorical, both themes, tuned in Phase 1 with the dataviz validator)
`#657A68` sage · `#C9BBA7` sand · `#D7A59A` rose · `#7C8FA6` slate blue · `#B7AAA0` taupe · `#9DB48A` leaf · `#C7956B` clay · `#8E7FA1` muted violet.

## 5. Typography

- **Montserrat** 7.222 (SIL OFL), bundled in the app (no runtime download). Replaced Inter in the redesign (R1, product-owner decision). Verified before adoption: tabular figures (`tnum`), lining figures, the peso sign ₱ and the true minus −. Montserrat is wider than Inter, so paired figures stack on phones (`StatGroup`, 170 px per item).
- Money uses **tabular figures** (`FontFeature.tabularFigures()`) so amounts align in lists and tables.
- Scale (sp): Display 32/40 · Headline 24/32 · Title 18/26 · Body 15/22 · Label 13/18 · Caption 12/16. Weights: 400, 500, 600 only.

## 4b. Palette changes made by the contrast tests (M1.2)

The automated contrast test (`test/design_system/contrast_test.dart`) replaced these proposal values. The code (`CentsyColors`) is the source of truth.

| Token | Proposal | Implemented | Reason |
|---|---|---|---|
| success (light) | `#3F7A4F` | `#376F46` | 4.14:1 on muted surfaces; now ≥ 4.5 |
| warning (light) | `#9A6B1F` | `#8A5F17` | ≥ 4.5 on every light surface |
| primary container (light) | — | `#DCE5D7` | selected nav / chips; dark text ≥ 4.5 |
| strong border (light / dark) | — | `#858C83` / `#7D857C` | input outlines ≥ 3:1 (WCAG 1.4.11) |
| chart sand / rose / taupe (light) | `#C9BBA7` / `#D7A59A` / `#B7AAA0` | `#9A8566` / `#B8786B` / `#8C7E73` | chart marks ≥ 3:1 on white and ivory; the dark theme keeps the lighter brand tints |

## 6. Logo directions (pick one for Phase 1)

| Direction | Concept | Strengths | Risks |
|---|---|---|---|
| **A. "Cent seed"** | A rounded "C" whose terminal curls into a small leaf/sprout | Growth + money, calm, works at 16 px | Leaf-money is common among finance apps |
| **B. "Balanced C"** | Two interlocking arcs forming a "C" that visually balance, a nod to double-entry | Unique story (every peso balances), geometric | Abstract. Needs explanation |
| **C. "Coin-stack wordmark"** | Lowercase `centsy` wordmark with the dot of an implied "i" replaced by a coin; icon = coin glyph | Friendly, strong wordmark | Coin icons are generic |

**Recommendation: B** for distinctiveness and its honest link to the product's core (balanced ledger), with A's softness in the curve terminals.

Deliverables after selection: primary logo, app icon (Android adaptive foreground/background + monochrome themed icon, Windows `.ico` 16–256), monochrome mark, light/dark variants, clear-space and minimum-size rules.

### 6a. Decision (M1.3, 2026-11-21): concept B "Two-tone C + cent" on Sage

Three "Balanced C" concepts were rendered and compared at launcher sizes and at real 16–48 px (`docs/brand/logo_concepts.png`). The product owner chose **B**: a continuous C split into two equal halves at 9 o'clock (upper ivory / Sage 700, lower Sage 300), the two sides of every transaction, with a "cent" dot in the middle. It has the strongest silhouette at small sizes. The launcher background is **Sage 700**.

- **Geometry** (108-unit adaptive-icon grid): ring radius 21, stroke 9.5, mouth ±40° on the right, butt joint at 9 o'clock (a round-capped overlap left a visible bulge at 512 px), round ends at the mouth, cent radius 5.5 offset 3 right. All within the 66-unit safe zone (tested).
- **Colours:** icon = ivory + Sage 300 + sand cent on Sage 700. In-app light = Sage 700 + Sage 300 + dusty-rose cent. In-app dark = ivory + Sage 300 + sand cent. Monochrome = one colour (Android 13+ themed icons, `currentColor` SVG).
- **Wordmark:** "centsy" in lowercase Montserrat SemiBold (Inter until redesign R1), tracking −3 %, set to the right of the mark with its mouth facing the text.
- **Minimum sizes:** app icon 16 px (verified render). Lockup at least 24 px wordmark height. Clear space around the lockup = the cent's diameter × 2.
- **Files** (generated, never hand-edited): `docs/brand/centsy_mark.svg`, `centsy_mark_monochrome.svg`, `centsy_app_icon.svg`, `centsy_lockup_light.png` / `_dark.png`, `play_store_icon_512.png`. Android adaptive + monochrome vectors and legacy PNGs (`android/app/src/main/res`). Windows `app_icon.ico` (16–256 px). Source: `lib/design_system/brand/centsy_mark.dart`. Regenerate with `flutter test test/brand/brand_assets_test.dart --dart-define=RENDER_BRAND=true`.
- **Pending before public launch:** trademark search for name and mark (§1).

## 7. Iconography

**Decision (redesign R1):** Material Symbols **Rounded** (`material_symbols_icons`), weight 400, optical size 24, outline by default and `fill: 1` for selected states (ADR-029, superseding the M1.3 Material Icons decision). Category icons come from the same set for consistency. No emoji in the core UI.
