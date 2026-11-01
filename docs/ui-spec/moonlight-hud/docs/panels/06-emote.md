# 06 | Emote wheel

| | |
|---|---|
| Brief | TILE 6, EMOTE WHEEL |
| Tile size | 560 × 840 px |
| Screenshot | [`screenshots/06-emote.png`](../../screenshots/06-emote.png) |
| Standalone HTML | [`panels/06-emote.html`](../../panels/06-emote.html) |
| Canvas source | [`source/artboards/Emote.dc.html`](../../source/artboards/Emote.dc.html) |
| Inventory | [`data/inventory/06-emote.json`](../../data/inventory/06-emote.json) |

![Emote wheel](../../screenshots/06-emote.png)

## Purpose
A radial picker for gestures, plus the MOON page of bought emotes.

## Gestures wheel, 400 px
- A glass disc with a 124 px hub reading GESTURES over "1 / 2".
- Eight slots at a radius of 134 px, starting at the top and going clockwise, with hairline spokes between them.
- Six slots hold 80 px round chips, each a line icon over a 12 px name:
  - TOAST (selected, lit ring)
  - BOW, WAVE, POINT, CHEER, LAUGH
- Two slots are empty: dashed rings at 18%.

## MOON page wheel, 320 px
- Hub: MOON over "2 / 2".
- 72 px chips at a radius of 116 px:
  - Owned: HEART, SHINE.
  - Locked: lock icon over price 200, 300 or 450, dimmed to 20%.
  - Three empty.
- To its right, board notes explain bought emotes, locked prices and paging with Q and E.

## Geometry
Slot positions, spoke angles and clearances are worked out in calculations §5. Neighbouring slots on the MOON wheel have 16.8 px between circles, and 8 px to the rim.

## Decisions
- The page counter uses the spaced format "1 / 2", matching "2 / 10" elsewhere.
- The MOON wheel grew from 240 to 320 px so owned emotes show their names at 12 px (round 4).

## Element inventory

Measured from the render. There are 11 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/06-emote.json`](../../data/inventory/06-emote.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | chip | TOAST | lit/selected | 243 | 93 | 80 | 80 |
| 2 | chip | BOW | resting | 338 | 132 | 80 | 80 |
| 3 | chip | WAVE | resting | 377 | 227 | 80 | 80 |
| 4 | chip | POINT | resting | 338 | 322 | 80 | 80 |
| 5 | chip | CHEER | resting | 243 | 361 | 80 | 80 |
| 6 | chip | LAUGH | resting | 148 | 322 | 80 | 80 |
| 7 | chip | HEART | resting | 143 | 499 | 72 | 72 |
| 8 | chip | SHINE | resting | 225 | 533 | 72 | 72 |
| 9 | chip | 200 | unavailable | 259 | 615 | 72 | 72 |
| 10 | chip | 300 | unavailable | 225 | 697 | 72 | 72 |
| 11 | chip | 450 | unavailable | 143 | 731 | 72 | 72 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 12px | 0.96px | `rgba(222, 228, 236, 0.5)` | 7 | BOW, WAVE, POINT, CHEER, LAUGH, HEART |
| 11px | 1.76px | `rgba(222, 228, 236, 0.5)` | 4 | BOUGHT EMOTES, LOCKED ONES, SHOW THEIR PRICE, Q E TURNS THE PAGE |
| 12px | 1.92px | `rgb(222, 228, 236)` | 3 | GESTURES, MOON, MOON PAGE |
| 12px | 0.96px | `rgba(222, 228, 236, 0.2)` | 3 | 200, 300, 450 |
| 12px | 1.92px | `rgba(222, 228, 236, 0.5)` | 2 | 1 / 2, 2 / 2 |
| 12px | 0.96px | `rgb(222, 228, 236)` | 1 | TOAST |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | EMOTE |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
