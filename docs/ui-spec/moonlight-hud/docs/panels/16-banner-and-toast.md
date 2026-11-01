# 16 | Banner, toasts, sprint and prompts

| | |
|---|---|
| Brief | TILE 16, BANNER, TOAST, SPRINT DISC, PROMPTS |
| Tile size | 1240 × 518 px |
| Screenshot | [`screenshots/16-banner-and-toast.png`](../../screenshots/16-banner-and-toast.png) |
| Standalone HTML | [`panels/16-banner-and-toast.html`](../../panels/16-banner-and-toast.html) |
| Canvas source | [`source/artboards/Banner.dc.html`](../../source/artboards/Banner.dc.html) |
| Inventory | [`data/inventory/16-banner-and-toast.json`](../../data/inventory/16-banner-and-toast.json) |

![Banner, toasts, sprint and prompts](../../screenshots/16-banner-and-toast.png)

## Contents
- **Staff banner:** a slim LED strip at top centre, 28 px tall.
  - No ring; a 1 px full-strength bottom line and a soft glow.
  - Text: DOORS AT NINE, ECLIPSE OPENS, kept in the typed case.
- **Toasts** under the top bar: +20 MOON MEAL (crescent) and GIFT FROM MINJI (gift glyph). Both are 36 px pills, 8 px apart.
- **Proximity prompts** (bottom centre): [E] SIT; [E] JOIN over JUMPSTYLE PAIR.
- **Touch movement** (bottom right):
  - RUN: a 64 px disc, lit while sprint is on.
  - JUMP: a 96 px disc.
  - Both are icon-only, like every disc.

## Decisions
- The banner was restyled as a strip so a staff announcement never reads as a toast (round 4).
- RUN's internal label was removed for consistency with the other discs (round 4).

## Element inventory

Measured from the render. There are 6 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/16-banner-and-toast.json`](../../data/inventory/16-banner-and-toast.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | pill | +20 MOON MEAL | resting | 421 | 101 | 198 | 36 |
| 2 | pill | GIFT FROM MINJI | resting | 627 | 101 | 195 | 36 |
| 3 | key-cap | E | resting | 494 | 431 | 29 | 28 |
| 4 | key-cap | E | resting | 600 | 436 | 29 | 28 |
| 5 | disc | Run | lit/selected | 1025 | 415 | 64 | 64 |
| 6 | disc | Jump | resting | 1105 | 383 | 96 | 96 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 14px | 1.12px | `rgb(222, 228, 236)` | 4 | +20 MOON MEAL, GIFT FROM MINJI, SIT, JOIN |
| 12px | 0.96px | `rgb(222, 228, 236)` | 2 | E |
| 12px | 1.92px | `rgb(222, 228, 236)` | 1 | DOORS AT NINE, ECLIPSE OPENS |
| 11px | 1.76px | `rgba(222, 228, 236, 0.5)` | 1 | STAFF BANNER KEEPS THE TYPED C |
| 12px | 0.48px | `rgba(222, 228, 236, 0.5)` | 1 | JUMPSTYLE PAIR |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | BANNER AND TOAST |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
