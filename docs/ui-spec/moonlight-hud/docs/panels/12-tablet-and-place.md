# 12 | Table tablet and place labels

| | |
|---|---|
| Brief | TILE 12, TABLE TABLET AND PLACE LABELS |
| Tile size | 1432 × 716 px |
| Screenshot | [`screenshots/12-tablet-and-place.png`](../../screenshots/12-tablet-and-place.png) |
| Standalone HTML | [`panels/12-tablet-and-place.html`](../../panels/12-tablet-and-place.html) |
| Canvas source | [`source/artboards/Tablet.dc.html`](../../source/artboards/Tablet.dc.html) |
| Inventory | [`data/inventory/12-tablet-and-place.json`](../../data/inventory/12-tablet-and-place.json) |

![Table tablet and place labels](../../screenshots/12-tablet-and-place.png)

## Wall tablet (left)
Three screens. Each tablet is 260 × 360 with a 2 px brass bezel (22 px radius, 10 px inset) around a glass screen. The header row reads 달빛 MOONLIGHT at left and TABLE 12 at right (12 px, 50%).

| Screen | Contents |
|---|---|
| Menu prompt | Meat glyph (34 px), MENU (lit 120 px button), TAP TO ORDER |
| On its way | Cloche glyph, ORDER ON ITS WAY (18 px), 2 X SAMGYEOPSAL |
| Thank you | THANK YOU (18 px) over 0 WON (48 px) |

## In-world labels (right, 520 px)
A floor area holding:

- The seat mat: a 200 × 92 rounded rectangle with a thin cool-white outline and soft glow.
- Above the mat, the floating place label "TABLE 12 | SEAT 3": black glass with a brass hairline frame, joined to the mat by a brass hairline.
- A note pill "YOUR PLACE IS TABLE 12, SEAT 3" (28 px) at top left.
- A 48 px way-back disc with a brass rim and the number 3, captioned WAY BACK.

## Switch cards (bottom centre in game)
Standard panels, each a question (18 px) over two equal buttons:

- SWITCH TO SEAT 5?: SWITCH (lit), KEEP SEAT 3 (cancel style).
- JOIN TABLE 14, SEAT 2?: JOIN (lit), KEEP TABLE 12, SEAT 3 (cancel style).

## Decisions
- **Wordmark.** The tablet wordmark changed from DALBIT to MOONLIGHT (round 1).
- **Keep is a dismissal.** The keep option uses the cancel style (round 1).
- **0 WON size.** 0 WON dropped from 56 to 48 px so it clears the screen edge (round 4).

## Element inventory

Measured from the render. There are 9 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/12-tablet-and-place.json`](../../data/inventory/12-tablet-and-place.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | row-action-button | MENU | lit/selected | 93 | 257 | 120 | 36 |
| 2 | pill | YOUR PLACE IS TABLE 12, SEAT 3 | resting | 908 | 103 | 282 | 28 |
| 3 | in-world-label | TABLE 12 \| SEAT 3 | resting | 1061 | 173 | 180 | 38 |
| 4 | panel | SWITCH TO SEAT 5? / SWITCH / KEEP SEAT 3 … | resting | 891 | 431 | 520 | 118 |
| 5 | action-button | SWITCH | lit/selected | 913 | 491 | 234 | 36 |
| 6 | cancel-button | KEEP SEAT 3 | resting | 1155 | 491 | 234 | 36 |
| 7 | panel | JOIN TABLE 14, SEAT 2? / JOIN / KEEP TABLE 12, SEAT 3 … | resting | 891 | 557 | 520 | 118 |
| 8 | action-button | JOIN | lit/selected | 913 | 617 | 234 | 36 |
| 9 | cancel-button | KEEP TABLE 12, SEAT 3 | resting | 1155 | 617 | 234 | 36 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 14px | 1.12px | `rgb(222, 228, 236)` | 7 | MENU, TABLE 12 \| SEAT 3, 3, SWITCH, KEEP SEAT 3, JOIN |
| 12px | 0.96px | `rgba(222, 228, 236, 0.5)` | 6 | 달빛 MOONLIGHT, TABLE 12 |
| 18px | 1.44px | `rgb(222, 228, 236)` | 4 | ORDER ON ITS WAY, THANK YOU, SWITCH TO SEAT 5?, JOIN TABLE 14, SEAT 2? |
| 11px | 1.76px | `rgba(222, 228, 236, 0.5)` | 3 | WALL TABLET \| MENU PROMPT \| ON, IN-WORLD \| SEAT MAT, PLACE LAB, BOTTOM-CENTRE SWITCH CARDS |
| 12px | 1.92px | `rgba(222, 228, 236, 0.5)` | 2 | TAP TO ORDER, WAY BACK |
| 12px | 0.48px | `rgba(222, 228, 236, 0.5)` | 1 | 2 X SAMGYEOPSAL |
| 48px | 0.48px | `rgb(222, 228, 236)` | 1 | 0 WON |
| 12px | 0.96px | `rgb(222, 228, 236)` | 1 | YOUR PLACE IS TABLE 12, SEAT 3 |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | TABLET AND PLACE |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
