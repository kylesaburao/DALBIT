# 14 | Lift HUD

| | |
|---|---|
| Brief | TILE 14, LIFT HUD |
| Tile size | 600 × 765 px |
| Screenshot | [`screenshots/14-lift.png`](../../screenshots/14-lift.png) |
| Standalone HTML | [`panels/14-lift.html`](../../panels/14-lift.html) |
| Canvas source | [`source/artboards/Lift.dc.html`](../../source/artboards/Lift.dc.html) |
| Inventory | [`data/inventory/14-lift.json`](../../data/inventory/14-lift.json) |

![Lift HUD](../../screenshots/14-lift.png)

## Purpose
The lift panel on the left screen edge, over a blurred walnut-and-brass cab ([`liftcab.svg`](../../source/assets/liftcab.svg)).

## Panels (232 px each)
Both panels have the same body:

- A rule.
- Floor buttons, highest first, full width, 8 px apart:
  - 181 SKY GARDEN
  - **151 MOONLIGHT** (lit: called)
  - 150 LOWER
  - G STREET
- A rule.
- Two 64 px door discs: **door open** (centre bar with chevrons pointing out) and **door close** (chevrons pointing in).

The title differs:

| Panel | Title |
|---|---|
| IN MOTION | "151" at 56 px beside a 36 px rounded triangle arrow pointing up, with a two-step fading trail below it (30% and 12%) showing it gliding |
| TITLE VARIANT | LOADING at 24 px in the same 56 px row |

Board notes at bottom: CALLED FLOOR STAYS LIT; ARROW GLIDES UP WITH A FADED TRAIL.

## Decision
At 56 px, LOADING is 272 px wide and can't fit the real 188 px content width. The variant is shown inside a real lift panel at 24 px (round 4) rather than in an oversized frame.

## Element inventory

Measured from the render. There are 14 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/14-lift.json`](../../data/inventory/14-lift.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | panel | 151 / 181 SKY GARDEN / 151 MOONLIGHT / 150 LOWER … | resting | 17 | 86 | 232 | 398 |
| 2 | action-button | 181 SKY GARDEN | resting | 39 | 197 | 188 | 36 |
| 3 | action-button | 151 MOONLIGHT | lit/selected | 39 | 241 | 188 | 36 |
| 4 | action-button | 150 LOWER | resting | 39 | 285 | 188 | 36 |
| 5 | action-button | G STREET | resting | 39 | 329 | 188 | 36 |
| 6 | disc | Door Open | resting | 61 | 398 | 64 | 64 |
| 7 | disc | Door Close | resting | 141 | 398 | 64 | 64 |
| 8 | panel | LOADING / 181 SKY GARDEN / 151 MOONLIGHT / 150 LOWER … | resting | 273 | 86 | 232 | 398 |
| 9 | action-button | 181 SKY GARDEN | resting | 295 | 197 | 188 | 36 |
| 10 | action-button | 151 MOONLIGHT | lit/selected | 295 | 241 | 188 | 36 |
| 11 | action-button | 150 LOWER | resting | 295 | 285 | 188 | 36 |
| 12 | action-button | G STREET | resting | 295 | 329 | 188 | 36 |
| 13 | disc | Door Open | resting | 317 | 398 | 64 | 64 |
| 14 | disc | Door Close | resting | 397 | 398 | 64 | 64 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 14px | 1.12px | `rgba(222, 228, 236, 0.5)` | 6 | 181 SKY GARDEN, 150 LOWER, G STREET |
| 11px | 1.76px | `rgba(222, 228, 236, 0.5)` | 4 | IN MOTION, TITLE VARIANT, CALLED FLOOR STAYS LIT, ARROW GLIDES UP WITH A FADED T |
| 14px | 1.12px | `rgb(222, 228, 236)` | 2 | 151 MOONLIGHT |
| 56px | 0.56px | `rgb(222, 228, 236)` | 1 | 151 |
| 24px | 1.92px | `rgb(222, 228, 236)` | 1 | LOADING |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | LIFT |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
