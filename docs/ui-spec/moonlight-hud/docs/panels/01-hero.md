# 01 | Hero: menu open in game

| | |
|---|---|
| Brief | TILE 1, HERO |
| Tile size | 1360 × 765 (16:9) px |
| Screenshot | [`screenshots/01-hero.png`](../../screenshots/01-hero.png) |
| Standalone HTML | [`panels/01-hero.html`](../../panels/01-hero.html) |
| Canvas source | [`source/artboards/Main.dc.html`](../../source/artboards/Main.dc.html) |
| Inventory | [`data/inventory/01-hero.json`](../../data/inventory/01-hero.json) |

![Hero: menu open in game](../../screenshots/01-hero.png)

## Purpose
This tile shows how the HUD sits in play. It is an in-game screenshot of the restaurant, softly blurred, with the MENU panel open beside the right-edge disc column. It is the reference for placement and scale: everything else on the board is a close-up of a part of this screen.

## Layout
- **Scene:** the restaurant illustration ([`scene.svg`](../../source/assets/scene.svg)) fills the tile. It is blurred (`blur(7px) brightness(.85)`) and darkened by an 18% `#0B0C0D` overlay so the glass reads clearly. The scene shows pale oak tables, round brass-ringed grills, charcoal walls, warm pendants and glass walls onto a Seoul night skyline.
- **Disc column:** 16 px from the right edge and vertically centred. Six 64 px discs, 16 px apart, top to bottom: PHOTO, MOON, EMOTE, DANCE, STAFF, SETTINGS. The brief lists them bottom to top. MOON's ring breathes (3.2 s). No disc is lit, because the menu opens from the table tablet, not from a disc.
- **MENU panel:** 440 px wide, vertically centred, its right edge 96 px from the screen edge (16 edge + 64 disc + 16 gap).
- **Toast:** "+20 MOON MEAL" pill (36 px, crescent icon), top centre, 60 px from the top. It sits under the Roblox top bar.
- **Board note**, bottom left: what this screen shows.

## MENU panel, top to bottom
1. **Title row:** MENU (12 px, 100%) at left. "TABLE 12 | SEAT 3" (12 px, 50%) and a 120 px SEND row action at right, 16 px apart.
2. **Category track:** six tabs in 3 columns × 2 rows, GRILL selected (solid fill, ink text).
3. **Rule.**
4. **Item rows:** each row is a 24 px glyph, then the name (14 px) over its English line (12 px, 50%), then a 120 px stepper.
   - SAMGYEOPSAL / PORK BELLY at 2 / 10. The ring is lit and − is enabled.
   - HANWOO GALBI / KOREAN BEEF SHORT RIB at 0 / 10. − is disabled.
   - CHADOLBAEGI / THIN-SLICED BRISKET at 0 / 10.
5. **Rule.**
6. **Order bar:** YOU 4 / 24 (100%) and TABLE 9 / 144 (50%), each with a 4 px progress rail (16.7% and 6.25%).
7. **Footer:** ORDER 3 ITEMS full width and lit (primary), then CHECK and JOIN as equal halves.

## Decisions
- The brief's "ORDER 3" became "ORDER 3 ITEMS" so the count's meaning is explicit (round 2).
- The steppers replaced separate − and + chips (round 3), so every row's control lines up with SEND.
- The tabs replaced ringed category chips (round 1), so categories read as navigation above the items they own.
- The lift HUD is deliberately absent, as the brief says.

## Element inventory

Measured from the render. There are 22 components; x and y are in px from the tile's top left. The full data is in [`data/inventory/01-hero.json`](../../data/inventory/01-hero.json).

| # | Component | Label | State | x | y | w | h |
|---|---|---|---|---|---|---|---|
| 1 | pill | +20 MOON MEAL | resting | 582 | 61 | 198 | 36 |
| 2 | panel | MENU / TABLE 12 \| SEAT 3 / SEND / GRILL … | resting | 825 | 131 | 440 | 506 |
| 3 | row-action-button | SEND | resting | 1123 | 153 | 120 | 36 |
| 4 | tab-track | GRILL / SETS / PLATES / DRINKS … | resting | 847 | 205 | 396 | 72 |
| 5 | tab | GRILL | lit/selected | 853 | 211 | 125 | 28 |
| 6 | tab | SETS | resting | 982 | 211 | 125 | 28 |
| 7 | tab | PLATES | resting | 1112 | 211 | 125 | 28 |
| 8 | tab | DRINKS | resting | 853 | 243 | 125 | 28 |
| 9 | tab | DESSERTS | resting | 982 | 243 | 125 | 28 |
| 10 | tab | SIGNATURE | resting | 1112 | 243 | 125 | 28 |
| 11 | stepper | 2 / 10 | lit/selected | 1123 | 314 | 120 | 36 |
| 12 | stepper | 0 / 10 | resting | 1123 | 366 | 120 | 36 |
| 13 | stepper | 0 / 10 | resting | 1123 | 418 | 120 | 36 |
| 14 | action-button | ORDER 3 ITEMS | lit/selected | 847 | 535 | 396 | 36 |
| 15 | action-button | CHECK | resting | 847 | 579 | 194 | 36 |
| 16 | action-button | JOIN | resting | 1049 | 579 | 194 | 36 |
| 17 | disc | Photo | resting | 1281 | 152 | 64 | 64 |
| 18 | disc | Moon | breathing ring | 1281 | 232 | 64 | 64 |
| 19 | disc | Emote | resting | 1281 | 312 | 64 | 64 |
| 20 | disc | Dance | resting | 1281 | 392 | 64 | 64 |
| 21 | disc | Staff | resting | 1281 | 472 | 64 | 64 |
| 22 | disc | Settings | resting | 1281 | 552 | 64 | 64 |

## Text styles in use

| Size | Tracking | Colour | Count | Examples |
|---|---|---|---|---|
| 12px | 0.48px | `rgba(222, 228, 236, 0.5)` | 8 | SETS, PLATES, DRINKS, DESSERTS, SIGNATURE, PORK BELLY |
| 14px | 1.12px | `rgb(222, 228, 236)` | 5 | +20 MOON MEAL, SAMGYEOPSAL, HANWOO GALBI, CHADOLBAEGI, ORDER 3 ITEMS |
| 12px | 1.92px | `rgb(222, 228, 236)` | 3 | MENU, YOU, 4 / 24 |
| 12px | 1.92px | `rgba(222, 228, 236, 0.5)` | 3 | TABLE 12 \| SEAT 3, TABLE, 9 / 144 |
| 14px | 1.12px | `rgba(222, 228, 236, 0.5)` | 3 | SEND, CHECK, JOIN |
| 12px | 0.96px | `rgba(222, 228, 236, 0.5)` | 2 | 0 / 10 |
| 12px | 0.48px | `rgb(18, 18, 18)` | 1 | GRILL |
| 12px | 0.96px | `rgb(222, 228, 236)` | 1 | 2 / 10 |
| 11px | 1.76px | `rgba(222, 228, 236, 0.5)` | 1 | TABLE 12 \| SEAT 3 \| MENU OPEN  |
| 11px | 2.42px | `rgba(222, 228, 236, 0.72)` | 1 | HERO |

Tracking is the computed letter spacing in px; for example, 12 px × .16em = 1.92 px.
