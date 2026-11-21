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

- **Inter** (SIL OFL), bundled in the app (no runtime download).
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

## 7. Iconography

Material Symbols **Rounded**, weight 400, optical size 24, outlined by default (filled = selected state only). Category icons come from the same set for consistency. No emoji in the core UI.
